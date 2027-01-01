unit Game.Engine;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Diagnostics,
  System.Types,
  Aptus.Collections.Core,
  Game.Maze,
  Game.Entities,
  Game.Events;

type
  /// <summary>
  ///   Represents the current state of the game.
  /// </summary>
  TGameState = (gsPlaying, gsEscaped, gsCaptured);

  /// <summary>
  ///   Coordinates the game lifecycle, entity movement and interactions,
  ///   whilst delegating behavioural decisions to the individual seekers.
  /// </summary>
  TGameEngine = class
  private
    fMaze:           TMaze;
    fPlayer:         TPlayer;
    fState:          TGameState;
    fSeekers:        TObjectList<TSeeker>;
    fClock:          TStopwatch;
    fNextHitAt:      Int64;
    fTraps:          TList<TPoint>;
    fTrapsRemaining: integer;

    function GetSeekers: TSpan<TSeeker>;
    function SeekerAt(const aPosition: TPoint): boolean;
    function GetTraps: TSpan<TPoint>;

    function TryTeleportDestination(
      const aOrigin: TPoint;
      out aDestination: TPoint;
      const aMinDistance: integer = 6;
      const aMaxDistance: integer = 10): boolean;

    function TryTriggerTrap(const aPosition: TPoint; out aDestination: TPoint): boolean;

    procedure MoveSeekers;
    procedure CreateSeekers(const aCount: integer);
    procedure SpawnPenaltySeeker;
    procedure AttackPlayer(const aSeeker: TSeeker);
  public
    property Maze: TMaze read fMaze;
    property Player: TPlayer read fPlayer;
    property State: TGameState read fState;
    property Seekers: TSpan<TSeeker> read GetSeekers;
    property Traps: TSpan<TPoint> read GetTraps;
    property TrapsRemaining: integer read fTrapsRemaining;

    function MovePlayer(const aDirection: TPoint): boolean;
    function TeleportPlayer: boolean;
    function ReturnHome: boolean;
    function PlaceTrap: boolean;

    procedure Tick;

    class function Score(const
      aSeekerCount,
      aInterval,
      aTeleportCount,
      aTeleportsRemaining,
      aMoves,
      aHitPoints,
      aOpenLoops,
      aTrapCount,
      aTrapsRemaining: integer): integer; static;

    constructor Create(const
      aWidth,
      aHeight,
      aSeekerCount,
      aTeleportCount,
      aOpenLoops,
      aTrapCount: integer);

    destructor Destroy; override;
  end;

implementation

uses
  Aptus.Core,
  Aptus.Messaging,
  System.Math;

{----------------------------------------------------------------------------------------------------------------------}
constructor TGameEngine.Create(const aWidth, aHeight, aSeekerCount, aTeleportCount, aOpenLoops, aTrapCount: integer);
begin
  inherited Create;

  fMaze           := TMaze.Create(aWidth, aHeight, aOpenLoops);
  fPlayer         := TPlayer.Create(fMaze.Entrance, aTeleportCount);
  fClock          := TStopwatch.StartNew;
  fNextHitAt      := 0;
  fSeekers        := TObjectList<TSeeker>.Create(True);
  fTraps          := TList<TPoint>.Create;
  fTrapsRemaining := aTrapCount;

  CreateSeekers(aSeekerCount);

  fState := gsPlaying;
end;

{----------------------------------------------------------------------------------------------------------------------}
destructor TGameEngine.Destroy;
begin
  fSeekers.Free;
  fPlayer.Free;
  fMaze.Free;
  fTraps.Free;

  inherited;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameEngine.GetTraps: TSpan<TPoint>;
begin
  Result := fTraps;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameEngine.Tick;
begin
  if fState <> gsPlaying then exit;

  for var seeker in fSeekers do
    seeker.ProcessHitAlert;

  MoveSeekers;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameEngine.MovePlayer(const aDirection: TPoint): boolean;
begin
  if fState <> gsPlaying then exit(false);

  var destination := Point(fPlayer.Position.X + aDirection.X, fPlayer.Position.Y + aDirection.Y);

  if SeekerAt(destination) then exit(false);

  if not fPlayer.TryMove(fMaze, aDirection) then exit(false);

  if fPlayer.Position = fMaze.ExitCell then
  begin
    fState := gsEscaped;
    exit(true);
  end;

  if TryTriggerTrap(fPlayer.Position, destination) then
  begin
    fPlayer.Relocate(destination);
    SpawnPenaltySeeker;
    exit(True);
  end;

  var sound  := TSoundEvent.Create(fPlayer.Position);
  var errors := GameBus.Publish<TSoundEvent>(sound);

  if Length(errors) > 0 then
    raise EMulticastInvokeException.Create(errors);

  for var seeker in fSeekers do
    seeker.PublishAlert;

  Result := true;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameEngine.TeleportPlayer: boolean;
var
  destination: TPoint;
begin
  Result := False;

  if fState <> gsPlaying then exit;
  if fPlayer.TeleportsRemaining = 0 then exit;

  var origin := fPlayer.Position;

  if not TryTeleportDestination(origin, destination) then exit;
  if not fPlayer.TryTeleport(fMaze, destination) then exit;

  var e := TPlayerTeleportedEvent.Create(origin);

  var errors := GameBus.Publish<TPlayerTeleportedEvent>(e);

  if Length(errors) > 0 then
    raise EMulticastInvokeException.Create(errors);

  for var seeker in fSeekers do
  begin
    if not seeker.ConsumeTeleportRequest then continue;

    var found := False;

    // Chance of materialising near the exit.
    if Random(100) < 25 then
      found := TryTeleportDestination(fMaze.ExitCell, destination, 2, 5);

    // Otherwise perform a normal teleport.
    if not found then
      found := TryTeleportDestination(seeker.Position, destination);

    if found then
      seeker.TeleportTo(destination);
  end;

  Result := True;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameEngine.TryTeleportDestination(
  const aOrigin: TPoint;
  out aDestination: TPoint;
  const aMinDistance: integer = 6;
  const aMaxDistance: integer = 10): boolean;
begin
  aDestination := aOrigin;

  var count := 0;

  for var y := 1 to fMaze.Height - 2 do
  begin
    for var x := 1 to fMaze.Width - 2 do
    begin
      var p := Point(x, y);

      if fTraps.Contains(p) then continue;

      if not fMaze.IsPassable(p) then continue;

      if SeekerAt(p) then continue;

      if p = fPlayer.Position then continue;

      var distance := Abs(p.X - aOrigin.X) + Abs(p.Y - aOrigin.Y);

      if (distance < aMinDistance) or (distance > aMaxDistance) then continue;

      Inc(count);

      if Random(count) = 0 then
        aDestination := p;
    end;
  end;

  Result := count > 0;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameEngine.TryTriggerTrap(const aPosition: TPoint; out aDestination: TPoint): boolean;
begin
  Result := False;

  var index := fTraps.IndexOf(aPosition);

  if index < 0 then exit;

  fTraps.Delete(index);

  Result := TryTeleportDestination(aPosition, aDestination, 12, 20);

  if not Result then
    Result := TryTeleportDestination(aPosition, aDestination);

  if Result then
  begin
    var e := TTrapTriggeredEvent.Create;
    var errors := GameBus.Publish<TTrapTriggeredEvent>(e);

    if Length(errors) > 0 then
      raise EMulticastInvokeException.Create(errors);
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameEngine.ReturnHome: boolean;
begin
  if fState <> gsPlaying then exit(False);

  Result := fPlayer.ReturnHome(fMaze);
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameEngine.PlaceTrap: boolean;
begin
  Result := False;

  if fState <> gsPlaying then exit;
  if fTrapsRemaining <= 0 then exit;

  var p := fPlayer.Position;

  if p = fMaze.Entrance then exit;
  if p = fMaze.ExitCell then exit;
  if fTraps.Contains(p) then exit;

  fTraps.Add(p);
  Dec(fTrapsRemaining);

  Result := True;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameEngine.GetSeekers: TSpan<TSeeker>;
begin
  Result := TList<TSeeker>(fSeekers);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameEngine.CreateSeekers(const aCount: integer);
var
  scope: TScope;
begin
  var candidates  := scope.Owns(TList<TPoint>.Create);
  var start       := fMaze.Entrance;
  var destination := fMaze.ExitCell;

  for var y := 1 to fMaze.Height - 2 do
  begin
    for var x := 1 to fMaze.Width - 2 do
    begin
      var cell := Point(x, y);

      if not fMaze.IsPassable(cell) then continue;

      if Abs(x - start.X) + Abs(y - start.Y) <= 8 then continue;

      if Abs(x - destination.X) + Abs(y - destination.Y) <= 3 then continue;

      candidates.Add(cell);
    end;
  end;

  if (aCount < 0) or (aCount > candidates.Count) then
    raise EArgumentException.Create('Invalid Seeker count');

  for var i := 1 to aCount do
  begin
    var index := Random(candidates.Count);

    fSeekers.Add(TSeeker.Create(i, candidates[index]));

    candidates.Delete(index);
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameEngine.SpawnPenaltySeeker;
begin
  var destination := fMaze.ExitCell;

  Dec(destination.Y);

  if not fMaze.IsPassable(destination) or
     SeekerAt(destination) or
     (destination = fPlayer.Position) or
     fTraps.Contains(destination) then
  begin
    if not TryTeleportDestination(fMaze.ExitCell, destination, 2, 5) then exit;
  end;

  var seeker := TSeeker.Create(fSeekers.Count + 1, destination);

  fSeekers.Add(seeker);

  seeker.Seek(fPlayer.Position);
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameEngine.SeekerAt(const aPosition: TPoint): boolean;
begin
  for var seeker in fSeekers do
    if seeker.Position = aPosition then exit(true);

  Result := false;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameEngine.MoveSeekers;
begin
  for var seeker in fSeekers do
  begin
    var destination := seeker.ChooseDestination(fMaze);

    if destination = seeker.Position then continue;

    if destination = fPlayer.Position then
    begin
      AttackPlayer(seeker);

      if fState = gsCaptured then exit;

      continue;
    end;

    seeker.MoveTo(destination);

    if TryTriggerTrap(seeker.Position, destination) then
      seeker.TeleportTo(destination);
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameEngine.AttackPlayer(const aSeeker: TSeeker);
begin
  var elapsed := fClock.ElapsedMilliseconds;

  if elapsed >= fNextHitAt then
  begin
    fPlayer.TakeDamage(10 + Random(16));

    fNextHitAt := elapsed + 500;

    aSeeker.NotifyHit(fPlayer.Position);
  end;

  // Direction away from the player
  var direction := Point(aSeeker.Position.X - fPlayer.Position.X, aSeeker.Position.Y - fPlayer.Position.Y);
  var distance  := 1 + Random(3);

  // Bounce backwards, stopping at walls
  for var i := 1 to distance do
  begin
    var destination := Point(
      aSeeker.Position.X + direction.X,
      aSeeker.Position.Y + direction.Y);

    if not fMaze.IsPassable(destination) then break;

    aSeeker.MoveTo(destination);

    // Check whether the seeker has bounced onto a trap.
    var trapDestination: TPoint;

    if TryTriggerTrap(aSeeker.Position, trapDestination) then
    begin
      aSeeker.TeleportTo(trapDestination);
      break;
    end;
  end;

  if not fPlayer.IsAlive then
    fState := gsCaptured;
end;

{----------------------------------------------------------------------------------------------------------------------}
class function TGameEngine.Score(
  const aSeekerCount,
        aInterval,
        aTeleportCount,
        aTeleportsRemaining,
        aMoves,
        aHitPoints,
        aOpenLoops,
        aTrapCount,
        aTrapsRemaining: integer): integer;
begin
  var seekers   := aSeekerCount / 2;
  var speed     := 1000 / Max(100, aInterval);
  var teleports := 1 + (5 - aTeleportCount) / 5;

  var used      := aTeleportCount - aTeleportsRemaining;
  var penalty   := Power(0.65, used);

  var moves     := Max(1, aMoves);
  var health    := 1 + (EnsureRange(aHitPoints, 0, 100) / 400);
  var loops     := 1 + (20 - EnsureRange(aOpenLoops, 0, 20)) / 80;

  var trapsUsed := aTrapCount - aTrapsRemaining;
  var trapPenalty := Power(0.85, trapsUsed);

  Result := Round(10000 * seekers * speed * teleports * penalty * health * loops * trapPenalty / moves);
end;

end.
