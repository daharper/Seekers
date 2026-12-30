unit Forms.Main;

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.MMSystem, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Samples.Spin, Vcl.ComCtrls, Vcl.AppEvnts,
  Game.Maze, Game.Entities, Game.Engine, Game.Events, Game.Settings, Forms.HighScore, Forms.Help;

type
  TMainForm = class(TForm)
    MazePaintBox: TPaintBox;
    TopPanel: TPanel;
    btnNew: TButton;
    GameTimer: TTimer;
    Label1: TLabel;
    seCount: TSpinEdit;
    Label2: TLabel;
    seInterval: TSpinEdit;
    StatusBar: TStatusBar;
    Label3: TLabel;
    seTeleport: TSpinEdit;
    ApplicationEvents: TApplicationEvents;
    Label4: TLabel;
    seOpenLoops: TSpinEdit;
    lblHighScore: TLabel;
    Label5: TLabel;
    seTraps: TSpinEdit;
    btnHelp: TButton;

    procedure ApplicationEventsMessage(var Msg: TMsg; var Handled: Boolean);
    procedure btnHelpClick(Sender: TObject);
    procedure btnNewClick(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormShow(Sender: TObject);
    procedure GameTimerTimer(Sender: TObject);
    procedure MazePaintBoxPaint(Sender: TObject);
  private
    fBuffer: TBitmap;
    fGame: TGameEngine;
    fHitScreechPending: boolean;
    fSettings: IGameSettings;

    function GetStatus: string;
    function PlayEffect(const aFilename: string; const aInterrupt: boolean): boolean;

    procedure InvalidateMaze;
    procedure CMDialogKey(var aMessage: TCMDialogKey); message CM_DIALOGKEY;
    procedure RenderMaze(const aCanvas: TCanvas; const aWidth, aHeight: integer);
    procedure SetStatus(const aValue: string);
    procedure UpdateStatus;
    procedure OnScreech(const aEvent: TScreechEvent);
    procedure OnPlayerSpotted(const aEvent: TPlayerSpottedEvent);
    procedure OnHitScreech(const aEvent: THitScreechEvent);
    procedure OnPlayerTeleported(const aEvent: TPlayerTeleportedEvent);
    procedure OnTrapTriggered(const aEvent: TTrapTriggeredEvent);
    procedure StartMusic;
    procedure StopMusic;
    procedure ShowHighScore;
    procedure LoadSettings;
    procedure SaveSettings;
    procedure ShowHelp;

    property Status: string read GetStatus write SetStatus;
  end;

var
  MainForm: TMainForm;

implementation

uses
  System.Math,
  System.Types,
  Aptus.Core;

{$R *.dfm}

const
  SeekerCols: array[TSeekerState] of Cardinal = ($AFA096, $37AFF0, $4141EB);

  PathCol = $524134;
  BackCol = $19130F;
  ExitCol = $78B432;
  TrapCol = $3C2D87;

  HealthNormalCol = $EBEBEB;
  HealthWarnCol   = $3CB4F5;
  HealthDangerCol = $5046F0;

  PlayerCol = $FFDC32;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.ApplicationEventsMessage(var Msg: TMsg; var Handled: Boolean);
begin
  if Screen.ActiveForm <> Self then exit;
  if not Assigned(fGame) then exit;
  if fGame.State <> gsPlaying then exit;
  if Msg.wParam <> VK_SPACE then exit;

  case Msg.message of
    WM_KEYDOWN:
      begin
        Handled := True;

        // Ignore keyboard auto-repeat.
        if (Msg.lParam and $40000000) <> 0 then exit;

        var key: Word := VK_SPACE;
        FormKeyDown(Self, key, []);
      end;

    WM_KEYUP:
      Handled := True;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.LoadSettings;
begin
  fSettings := TGameSettings.Load;

  seCount.Value     := fSettings.SeekerCount;
  seInterval.Value  := fSettings.SeekerInterval;
  seOpenLoops.Value := fSettings.OpenLoops;
  seTeleport.Value  := fSettings.TeleportCount;
  seTraps.Value     := fSettings.Traps;

  ShowHighScore;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.SaveSettings;
begin
  fSettings.SeekerCount    := seCount.Value;
  fSettings.SeekerInterval := seInterval.Value;
  fSettings.OpenLoops      := seOpenLoops.Value;
  fSettings.TeleportCount  := seTeleport.Value;
  fSettings.Traps          := seTraps.Value;

  fSettings.Save;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.FormShow(Sender: TObject);
begin
  LoadSettings;

  fBuffer := TBitmap.Create;
  fBuffer.PixelFormat := pf32bit;

  GameBus.Subscribe<TScreechEvent>(OnScreech);
  GameBus.Subscribe<TPlayerSpottedEvent>(OnPlayerSpotted);
  GameBus.Subscribe<THitScreechEvent>(OnHitScreech);
  GameBus.Subscribe<TPlayerTeleportedEvent>(OnPlayerTeleported);
  GameBus.Subscribe<TTrapTriggeredEvent>(OnTrapTriggered);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  StopMusic;

  GameBus.Unsubscribe<TScreechEvent>(OnScreech);
  GameBus.Unsubscribe<TPlayerSpottedEvent>(OnPlayerSpotted);
  GameBus.Unsubscribe<THitScreechEvent>(OnHitScreech);
  GameBus.Unsubscribe<TPlayerTeleportedEvent>(OnPlayerTeleported);
  GameBus.Unsubscribe<TTrapTriggeredEvent>(OnTrapTriggered);

  SaveSettings;

  FreeAndNil(fGame);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.ShowHelp;
begin
  var wasRunning := GameTimer.Enabled;

  GameTimer.Enabled := False;

  try
    THelpForm.Execute;
  finally
    GameTimer.Enabled := wasRunning;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.btnHelpClick(Sender: TObject);
begin
  ShowHelp;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.btnNewClick(Sender: TObject);
begin
  fHitScreechPending := false;
  GameTimer.Enabled  := false;
  GameTImer.Interval := seInterval.Value;

  FreeAndNil(fGame);

  fGame := TGameEngine.Create(31, 21, seCount.Value, seTeleport.Value, seOpenLoops.Value, seTraps.Value);

  InvalidateMaze;

  StartMusic;

  GameTimer.Enabled := true;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.CMDialogKey(var aMessage: TCMDialogKey);
begin
  if Assigned(fGame) and (aMessage.CharCode in [VK_UP, VK_DOWN, VK_LEFT, VK_RIGHT, VK_ESCAPE, VK_F1]) then
  begin
    var key: Word := aMessage.CharCode;

    FormKeyDown(Self, key, []);

    aMessage.Result := 1;
    exit;
  end;

  inherited;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if not Assigned(fGame) then exit;

  if Key = VK_F1 then
  begin
    Key := 0;

    ShowHelp;

    InvalidateMaze;
    UpdateStatus;

    exit;
  end;

  if Key = VK_SPACE then
  begin
    Key := 0;

    if fGame.TeleportPlayer then
    begin
      InvalidateMaze;
      UpdateStatus;
    end;

    exit;
  end;

  if Key = VK_ESCAPE then
  begin
    Key := 0;

    if fGame.ReturnHome then
    begin
      PlayEffect('gong.wav', true);
      InvalidateMaze;
      UpdateStatus;
    end;

    exit;
  end;

  if Key = Ord('T') then
  begin
    Key := 0;

    if fGame.PlaceTrap then
    begin
      InvalidateMaze;
      UpdateStatus;
    end;

    exit;
  end;

  var direction: TPoint;

  case Key of
    VK_UP:    direction := Point(0, -1);
    VK_DOWN:  direction := Point(0, 1);
    VK_LEFT:  direction := Point(-1, 0);
    VK_RIGHT: direction := Point(1, 0);
  else
    exit;
  end;

  Key := 0;

  if fGame.MovePlayer(direction) then
  begin
    InvalidateMaze;

    if fGame.State = gsEscaped then
    begin
      GameTimer.Enabled := false;

      StopMusic;

      PlayEffect('escape.wav', true);

      var score := TGameEngine.Score(
          seCount.Value,
          seInterval.Value,
          seTeleport.Value,
          fGame.Player.TeleportsRemaining,
          fGame.Player.Moves,
          fGame.Player.HitPoints,
          seOpenLoops.Value,
          seTraps.Value,
          fGame.TrapsRemaining);

      if score <= fSettings.HighScore then
        ShowMessage(Format('You escaped! Score: %d', [score]))
      else
      begin
        fSettings.HighScore := score;
        fSettings.HighScoreName := THighScoreForm.Execute(score);
        SaveSettings;
        ShowHighScore;
      end;
    end;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.GameTimerTimer(Sender: TObject);
begin
  if not Assigned(fGame) then exit;

  var health := fGame.Player.HitPoints;

  fGame.Tick;

  if fGame.State = gsCaptured then
  begin
    fHitScreechPending := False;
    PlayEffect('capture.wav', True);
  end
  else if fGame.Player.HitPoints < health then
    PlayEffect('hit.wav', True)
  else if fHitScreechPending then
    fHitScreechPending := not PlayEffect('screech.wav', False)
  else
    PlayEffect('tick.wav', False);

  InvalidateMaze;
  UpdateStatus;

  if fGame.State = gsCaptured then
  begin
    GameTimer.Enabled := false;

    StopMusic;

    ShowMessage('You have been captured!');
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TMainForm.GetStatus: string;
begin
  Result := StatusBar.SimpleText;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.SetStatus(const aValue: string);
begin
  StatusBar.SimpleText := aValue;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.ShowHighScore;
begin
  if Length(fSettings.HighScoreName) > 0 then
    lblHighScore.Caption := fSettings.HighScoreName + ': ' + IntToStr(fSettings.HighScore)
  else
    lblHighScore.Caption := '';
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.UpdateStatus;
begin
  if not Assigned(fGame) then exit;

  Status := Format(
              'Moves: %d   |   Health: %d/100   |   Teleports: %d   |   Traps: %d',
              [fGame.Player.Moves, fGame.Player.HitPoints, fGame.Player.TeleportsRemaining, fGame.TrapsRemaining]);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.InvalidateMaze;
begin
  var bounds := MazePaintBox.BoundsRect;

  InvalidateRect(MazePaintBox.Parent.Handle, @bounds, False);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.MazePaintBoxPaint(Sender: TObject);
begin
  if not Assigned(fGame) then exit;

  var w := MazePaintBox.Width;
  var h := MazePaintBox.Height;

  if (w < 1) or (h < 1) then exit;

  if (fBuffer.Width <> w) or (fBuffer.Height <> h) then
    fBuffer.SetSize(w, h);

  RenderMaze(fBuffer.Canvas, w, h);

  MazePaintBox.Canvas.Draw(0, 0, fBuffer);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.RenderMaze(const aCanvas: TCanvas; const aWidth, aHeight: integer);
begin
  var maze   := fGame.Maze;
  var player := fGame.Player;
  var canvas := aCanvas;

  var w := aWidth;
  var h := aHeight;

  canvas.Brush.Color := backcol;
  canvas.FillRect(Rect(0, 0, w, h));

  if not Assigned(maze) then exit;

  var size := Min(w div maze.Width, h div maze.Height);

  if size < 1 then exit;

  var offsetX := (w - maze.Width * size) div 2;
  var offsetY := (h - maze.Height * size) div 2;

  var entrance := maze.Entrance;
  var exitCell := maze.ExitCell;

  for var y := 0 to maze.Height - 1 do
  begin
    for var x := 0 to maze.Width - 1 do
    begin
      if (x = entrance.X) and (y = entrance.Y) then
        canvas.Brush.Color := PathCol
      else if (x = exitCell.X) and (y = exitCell.Y) then
        canvas.Brush.Color := ExitCol
      else if maze[x, y] = mcWall then
        canvas.Brush.Color := BackCol
      else
        canvas.Brush.Color := PathCol;

      canvas.FillRect(Rect(
        offsetX + x * size,
        offsetY + y * size,
        offsetX + (x + 1) * size,
        offsetY + (y + 1) * size));
    end;
  end;

  // render traps
  aCanvas.Brush.Style := bsSolid;
  aCanvas.Brush.Color := TrapCol;

  for var p in fGame.Traps do
  begin
    var r := Rect(
      offsetX + p.X * size,
      offsetY + p.Y * size,
      offsetX + (p.X + 1) * size,
      offsetY + (p.Y + 1) * size);

    aCanvas.FillRect(r);
  end;

  // render stats

  var health := fGame.Player.HitPoints;
  var text := 'HP: ' +
              IntToStr(health) +
              '    TP: ' +
              IntToStr(fGame.Player.TeleportsRemaining) +
              '    TR: ' +
              IntToStr(fGame.TrapsRemaining);

  aCanvas.Brush.Style := bsClear;
  aCanvas.Font.Name := 'Segoe UI';
  aCanvas.Font.Size := 22;
  aCanvas.Font.Style := [fsBold];

  if health > 50 then
    aCanvas.Font.Color := HealthNormalCol
  else if health > 25 then
    aCanvas.Font.Color := HealthWarnCol
  else
    aCanvas.Font.Color := HealthDangerCol;

  aCanvas.TextOut(aWidth div 2 - aCanvas.TextWidth(text) div 2, 12, text);

  aCanvas.Brush.Style := bsSolid;

  // render player

  var position := player.Position;
  var inset    := size div 5;

  var x := offsetX + position.X * size;
  var y := offsetY + position.Y * size;

  canvas.Brush.Color := PlayerCol;
  canvas.Pen.Style   := psClear;

  canvas.Ellipse(x + inset, y + inset, x + size - inset, y + size - inset);

  canvas.Pen.Style := psSolid;

  // render seekers

  canvas.Pen.Style := psClear;

  for var seeker in fGame.Seekers do
  begin
    position := seeker.Position;
    inset    := size div 5;

    x := offsetX + position.X * size;
    y := offsetY + position.Y * size;

    canvas.Brush.Color := SeekerCols[seeker.State];

    canvas.Ellipse(
      x + inset,
      y + inset,
      x + size - inset,
      y + size - inset);
  end;

  canvas.Pen.Style := psSolid;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TMainForm.PlayEffect(const aFilename: string; const aInterrupt: boolean): boolean;
begin
  var flags := SND_ASYNC or SND_FILENAME or SND_NODEFAULT;

  if not aInterrupt then
    flags := flags or SND_NOSTOP;

  Result := PlaySound(PChar(aFilename), 0, flags);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.OnScreech(const aEvent: TScreechEvent);
begin
  PlayEffect('screech.wav', False);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.OnPlayerSpotted(const aEvent: TPlayerSpottedEvent);
begin
  PlayEffect('spotted.wav', True);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.OnHitScreech(const aEvent: THitScreechEvent);
begin
  fHitScreechPending := True;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.OnPlayerTeleported(const aEvent: TPlayerTeleportedEvent);
begin
  PlayEffect('teleport.wav', True);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.OnTrapTriggered(const aEvent: TTrapTriggeredEvent);
begin
  PlayEffect('boing.wav', True);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.StartMusic;
begin
  StopMusic;

  var path := ExtractFilePath(ParamStr(0)) + 'background.wav';

  if not FileExists(path) then exit;

  var cmd := Format('open "%s" type mpegvideo alias SeekersMusic', [path]);

  if mciSendString(PChar(cmd), nil, 0, 0) <> 0 then exit;

  // Background music at 25% volume.
  mciSendString('setaudio SeekersMusic volume to 250', nil, 0, 0);

  if mciSendString('play SeekersMusic repeat', nil, 0, 0) <> 0 then StopMusic;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMainForm.StopMusic;
begin
  mciSendString('close SeekersMusic', nil, 0, 0);
end;

end.
