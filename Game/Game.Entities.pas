unit Game.Entities;

interface

uses
  System.Generics.Collections,
  System.Types,
  System.Math,
  Aptus.Messaging,
  Game.Maze,
  Game.Events;

type
  /// <summary>
  ///   Represents the current behavioural state of a seeker.
  /// </summary>
  TSeekerState = (
    ssWandering,
    ssInvestigating,
    ssSeeking
  );

  /// <summary>
  ///   Represents the player, managing position, health,
  ///   movement history and teleport allowance.
  /// </summary>
  TPlayer = class
  private
    fPosition:           TPoint;
    fHitPoints:          integer;
    fMoves:              integer;
    fTeleportsRemaining: integer;
  public
    property Position: TPoint read fPosition;
    property HitPoints: integer read fHitPoints;
    property Moves: integer read fMoves;
    property TeleportsRemaining: integer read fTeleportsRemaining;

    function IsAlive: boolean;
    function TryMove(const aMaze: TMaze; const aDirection: TPoint): boolean;
    function TryTeleport(const aMaze: TMaze; const aDestination: TPoint): boolean;
    function ReturnHome(const aMaze: TMaze): boolean;

    procedure Relocate(const aPosition: TPoint);
    procedure TakeDamage(const aDamage: integer);

    constructor Create(const aPosition: TPoint; const aTeleportCount: integer);
  end;

  /// <summary>
  ///   Represents an autonomous seeker that reacts to game events,
  ///   makes independent decisions and communicates with other seekers.
  /// </summary>
  TSeeker = class
  private
    fId:                 integer;
    fPosition:           TPoint;
    fPrevious:           TPoint;
    fState:              TSeekerState;
    fTarget:             TPoint;
    fDirection:          TPoint;
    fInvestigationTicks: integer;
    fHasTarget:          boolean;
    fDirectDetection:    TSignalDetection;
    fPendingAlert:       TSignalDetection;
    fLastAlert:          TSignalDetection;
    fAlertOrigin:        TPoint;
    fAlertCooldown:      integer;
    fHitAlertTicks:      integer;
    fHitLocation:        TPoint;
    fTeleportPending:    boolean;

    function Investigate(const aMaze: TMaze): TPoint;

    procedure OnPlayerTeleported(const aEvent: TPlayerTeleportedEvent);
    procedure OnSound(const aEvent: TSoundEvent);
    procedure OnScreech(const aEvent: TScreechEvent);
    procedure OnPlayerSpotted(const aEvent: TPlayerSpottedEvent);
    procedure OnHitScreech(const aEvent: THitScreechEvent);
  public
    property Id: integer read fId;
    property Position: TPoint read fPosition;
    property State: TSeekerState read fState;

    function ChooseDestination(const aMaze: TMaze): TPoint;
    function Wander(const aMaze: TMaze): TPoint;
    function ConsumeTeleportRequest: boolean;

    procedure TeleportTo(const aPosition: TPoint);
    procedure MoveTo(const aPosition: TPoint);
    procedure PublishAlert;
    procedure NotifyHit(const aLocation: TPoint);
    procedure ProcessHitAlert;
    procedure Seek(const aLocation: TPoint);

    constructor Create(const aId: integer; const aPosition: TPoint);
    destructor Destroy; override;
  end;

implementation

{----------------------------------------------------------------------------------------------------------------------}
function DetectSignal(const aListener, aOrigin: TPoint): TSignalDetection;
begin
  var distance := Abs(aOrigin.X - aListener.X) + Abs(aOrigin.Y - aListener.Y);

  if distance <= 3 then exit(sdLocation);
  if distance <= 8 then exit(sdDirection);

  Result := sdNone;
end;

{----------------------------------------------------------------------------------------------------------------------}
constructor TPlayer.Create(const aPosition: TPoint; const aTeleportCount: integer);
begin
  inherited Create;

  fPosition  := aPosition;
  fHitPoints := 100;
  fMoves     := 0;

  fTeleportsRemaining := aTeleportCount;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TPlayer.TryMove(const aMaze: TMaze; const aDirection: TPoint): boolean;
begin
  if not IsAlive then exit(false);

  // Only allow cardinal movement
  if Abs(aDirection.X) + Abs(aDirection.Y) <> 1 then exit(false);

  var destination := Point(fPosition.X + aDirection.X, fPosition.Y + aDirection.Y);

  if not aMaze.IsPassable(destination) then exit(false);

  fPosition := destination;

  Inc(fMoves);

  Result := true;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TPlayer.TryTeleport(const aMaze: TMaze; const aDestination: TPoint): boolean;
begin
  Result := false;

  if not IsAlive then exit;

  if fTeleportsRemaining <= 0 then exit;

  if not aMaze.IsPassable(aDestination) then exit;

  if aDestination = fPosition then exit;

  fPosition := aDestination;

  Dec(fTeleportsRemaining);

  Inc(fMoves);

  Result := True;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TPlayer.Relocate(const aPosition: TPoint);
begin
  fPosition := aPosition;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TPlayer.ReturnHome(const aMaze: TMaze): boolean;
begin
  Result := False;

  if not IsAlive then exit;
  if fPosition = aMaze.Entrance then exit;

  fPosition := aMaze.Entrance;
  Inc(fMoves);

  Result := True;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TPlayer.TakeDamage(const aDamage: integer);
begin
  if aDamage > 0 then
    fHitPoints := Max(0, fHitPoints - aDamage);
end;

{----------------------------------------------------------------------------------------------------------------------}
function TPlayer.IsAlive: boolean;
begin
  Result := fHitPoints > 0;
end;

{----------------------------------------------------------------------------------------------------------------------}
constructor TSeeker.Create(const aId: integer; const aPosition: TPoint);
begin
  inherited Create;

  fId := aId;

  fPosition := aPosition;
  fPrevious := aPosition;
  fState    := ssWandering;

  GameBus.Subscribe<TSoundEvent>(OnSound);
  GameBus.Subscribe<TScreechEvent>(OnScreech);
  GameBus.Subscribe<TPlayerSpottedEvent>(OnPlayerSpotted);
  GameBus.Subscribe<THitScreechEvent>(OnHitScreech);
  GameBus.Subscribe<TPlayerTeleportedEvent>(OnPlayerTeleported);
end;

{----------------------------------------------------------------------------------------------------------------------}
destructor TSeeker.Destroy;
begin
  GameBus.Unsubscribe<TPlayerSpottedEvent>(OnPlayerSpotted);
  GameBus.Unsubscribe<TScreechEvent>(OnScreech);
  GameBus.Unsubscribe<TSoundEvent>(OnSound);
  GameBus.Unsubscribe<THitScreechEvent>(OnHitScreech);
  GameBus.Unsubscribe<TPlayerTeleportedEvent>(OnPlayerTeleported);

  inherited;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TSeeker.Wander(const aMaze: TMaze): TPoint;
const
  DX: array[0..3] of integer = (0, 1, 0, -1);
  DY: array[0..3] of integer = (-1, 0, 1, 0);
var
  candidates: array[0..3] of TPoint;
begin
  var count     := 0;
  var backtrack := fPosition;

  for var i := 0 to 3 do
  begin
    var cell := Point(fPosition.X + DX[i], fPosition.Y + DY[i]);

    if not aMaze.IsPassable(cell) then continue;

    if cell = fPrevious then
    begin
      backtrack := cell;
      continue;
    end;

    candidates[count] := cell;

    Inc(count);
  end;

  if count > 0 then
    exit(candidates[Random(count)]);

  Result := backtrack;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TSeeker.MoveTo(const aPosition: TPoint);
begin
  fPrevious := fPosition;
  fPosition := aPosition;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TSeeker.OnSound(const aEvent: TSoundEvent);
begin
  fDirectDetection := DetectSignal(fPosition, aEvent.Origin);

  case fDirectDetection of
    sdLocation:
      begin
        fTarget := aEvent.Origin;
        fHasTarget := True;
        fState := ssSeeking;
      end;

    sdDirection:
      begin
        fDirection := Point(
          EnsureRange(aEvent.Origin.X - fPosition.X, -1, 1),
          EnsureRange(aEvent.Origin.Y - fPosition.Y, -1, 1));

        fHasTarget := False;
        fInvestigationTicks := 5;
        fState := ssInvestigating;
      end;

    sdNone:
      exit;
  end;

  // Allow immediate escalation from direction to location.
  if (fAlertCooldown = 0) or ((fDirectDetection = sdLocation) and (fLastAlert <> sdLocation)) then
  begin
    fPendingAlert := fDirectDetection;

    if fDirectDetection = sdLocation then
      fAlertOrigin := aEvent.Origin
    else
      fAlertOrigin := fPosition;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TSeeker.OnScreech(const aEvent: TScreechEvent);
begin
  if aEvent.SeekerId = fId then exit;

  // Prefer confirmed locations.
  if fState = ssSeeking then exit;

  // Prefer our own observations of the current sound.
  if fDirectDetection <> sdNone then exit;

  fTarget := aEvent.Location;
  fHasTarget := True;
  fState := ssInvestigating;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TSeeker.OnPlayerSpotted(const aEvent: TPlayerSpottedEvent);
begin
  if aEvent.SeekerId = fId then exit;

  Seek(aEvent.Location);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TSeeker.PublishAlert;
begin
  var alert := fPendingAlert;

  if alert = sdNone then exit;

  fPendingAlert  := sdNone;
  fLastAlert     := alert;
  fAlertCooldown := 4;

  var errors: TArray<TSubscriberError>;

  case alert of
    sdDirection:
      begin
        var e := TScreechEvent.Create(fId, fAlertOrigin);
        errors := GameBus.Publish<TScreechEvent>(e);
      end;

    sdLocation:
      begin
        var e := TPlayerSpottedEvent.Create(fId, fAlertOrigin);
        errors := GameBus.Publish<TPlayerSpottedEvent>(e);
      end;
  end;

  if Length(errors) > 0 then
    raise EMulticastInvokeException.Create(errors);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TSeeker.Seek(const aLocation: TPoint);
begin
  fTarget := aLocation;
  fHasTarget := True;
  fState := ssSeeking;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TSeeker.Investigate(const aMaze: TMaze): TPoint;
begin
  var horizontal := Point(fPosition.X + fDirection.X, fPosition.Y);

  var vertical := Point(fPosition.X, fPosition.Y + fDirection.Y);

  // Randomise axis preference
  if Random(2) = 0 then
  begin
    var temp := horizontal;
    horizontal := vertical;
    vertical := temp;
  end;

  if (horizontal <> fPosition) and aMaze.IsPassable(horizontal) then exit(horizontal);

  if (vertical <> fPosition) and aMaze.IsPassable(vertical) then exit(vertical);

  Result := Wander(aMaze);
end;

{----------------------------------------------------------------------------------------------------------------------}
function TSeeker.ChooseDestination(const aMaze: TMaze): TPoint;
begin
  if fAlertCooldown > 0 then
    Dec(fAlertCooldown);

  case fState of
    ssSeeking:
      begin
        if aMaze.TryNextStep(fPosition, fTarget, Result) then exit;
      end;

    ssInvestigating:
      begin
        if fHasTarget then
        begin
          if aMaze.TryNextStep(fPosition, fTarget, Result) then exit;
        end
        else if fInvestigationTicks > 0 then
        begin
          Dec(fInvestigationTicks);
          exit(Investigate(aMaze));
        end;
      end;
  end;

  fHasTarget := false;
  fState     := ssWandering;
  Result     := Wander(aMaze);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TSeeker.NotifyHit(const aLocation: TPoint);
begin
  fHitLocation := aLocation;

  if fHitAlertTicks = 0 then
    fHitAlertTicks := 2;

  // Abandon the pursuit following an attack.
  fState              := ssWandering;
  fHasTarget          := False;
  fInvestigationTicks := 0;
  fPendingAlert       := sdNone;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TSeeker.ProcessHitAlert;
begin
  if fHitAlertTicks = 0 then exit;

  Dec(fHitAlertTicks);

  if fHitAlertTicks > 0 then exit;

  var e := THitScreechEvent.Create(fId, fHitLocation);

  var errors := GameBus.Publish<THitScreechEvent>(e);

  if Length(errors) > 0 then
    raise EMulticastInvokeException.Create(errors);
end;

{----------------------------------------------------------------------------------------------------------------------}
function TSeeker.ConsumeTeleportRequest: boolean;
begin
  Result := fTeleportPending;

  fTeleportPending := False;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TSeeker.TeleportTo(const aPosition: TPoint);
begin
  fPosition  := aPosition;
  fPrevious  := aPosition;
  fState     := ssWandering;
  fHasTarget := false;

  fInvestigationTicks := 0;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TSeeker.OnHitScreech(const aEvent: THitScreechEvent);
begin
  if aEvent.SeekerId = fId then exit;

  if DetectSignal(fPosition, aEvent.Location) = sdLocation then
  begin
    fTarget    := aEvent.Location;
    fHasTarget := true;
    fState     := ssSeeking;
  end
  else
  begin
    if fState = ssSeeking then exit;

    fDirection := Point(
      EnsureRange(aEvent.Location.X - fPosition.X, -1, 1),
      EnsureRange(aEvent.Location.Y - fPosition.Y, -1, 1));

    fHasTarget := false;
    fState     := ssInvestigating;

    fInvestigationTicks := 5;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TSeeker.OnPlayerTeleported(const aEvent: TPlayerTeleportedEvent);
begin
  var chance := if DetectSignal(fPosition, aEvent.Origin) = sdNone then 30 else 70;

  fTeleportPending := Random(100) < chance;
end;

end.
