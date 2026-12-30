unit Game.Settings;

interface

uses
  Aptus.Core;

type
  IGameSettings = interface
    ['{5E9E2E38-0473-4642-B5F9-F975967924EA}']
    function GetSeekerCount: integer;
    function GetSeekerInterval: integer;
    function GetTeleportCount: integer;
    function GetOpenLoops: integer;
    function GetHighScore: integer;
    function GetHighScoreName: string;
    function GetTraps: integer;

    procedure SetSeekerCount(const aValue: integer);
    procedure SetSeekerInterval(const aValue: integer);
    procedure SetTeleportCount(const aValue: integer);
    procedure SetOpenLoops(const aValue: integer);
    procedure SetHighScore(const aValue: integer);
    procedure SetHighScoreName(const aValue: string);
    procedure SetTraps(const aValue: integer);

    property SeekerCount:    integer read GetSeekerCount write SetSeekerCount;
    property SeekerInterval: integer read GetSeekerInterval write SetSeekerInterval;
    property TeleportCount:  integer read GetTeleportCount write SetTeleportCount;
    property OpenLoops:      integer read GetOpenLoops write SetOpenLoops;
    property HighScore:      integer read GetHighScore write SetHighScore;
    property HighScoreName:  string  read GetHighScoreName write SetHighScoreName;
    property Traps:          integer read GetTraps write SetTraps;

    procedure Save;
  end;

  TGameSettings = class(TTransient, IGameSettings)
  private
    fSeekerCount:    integer;
    fSeekerInterval: integer;
    fTeleportCount:  integer;
    fOpenLoops:      integer;
    fHighScore:      integer;
    fHighScoreName:  string;
    fTraps:          integer;

    class var fFilename: string;

    function GetSeekerCount: integer;
    function GetSeekerInterval: integer;
    function GetTeleportCount: integer;
    function GetOpenLoops: integer;
    function GetHighScore: integer;
    function GetHighScoreName: string;
    function GetTraps: integer;

    procedure SetSeekerCount(const aValue: integer);
    procedure SetSeekerInterval(const aValue: integer);
    procedure SetTeleportCount(const aValue: integer);
    procedure SetOpenLoops(const aValue: integer);
    procedure SetHighScore(const aValue: integer);
    procedure SetHighScoreName(const aValue: string);
    procedure SetTraps(const aValue: integer);
  public
    property SeekerCount:    integer read GetSeekerCount write SetSeekerCount;
    property SeekerInterval: integer read GetSeekerInterval write SetSeekerInterval;
    property TeleportCount:  integer read GetTeleportCount write SetTeleportCount;
    property OpenLoops:      integer read GetOpenLoops write SetOpenLoops;
    property HighScore:      integer read GetHighScore write SetHighScore;
    property HighScoreName:  string  read GetHighScoreName write SetHighScoreName;
    property Traps:          integer read GetTraps write SetTraps;

    procedure Save;
    procedure Reset;

    class function Load: IGameSettings;

    class constructor Create;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Aptus.Xml;

{ TGameSettings }

{----------------------------------------------------------------------------------------------------------------------}
class function TGameSettings.Load: IGameSettings;
begin
  var text := TFile.ReadAllText(fFilename);
  var xml  := TXml.Parse(text).Value;

  var settings := TGameSettings.Create;

  xml.MapTo(settings);

  Result := settings;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameSettings.Reset;
begin
  fSeekerCount    := 12;
  fSeekerInterval := 300;
  fTeleportCount  := 5;
  fOpenLoops      := 6;
  fHighScore      := 0;
  fHighScoreName  := '';
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameSettings.Save;
begin
  var xml := TXml.ToXml(Self, 'Settings');

  TFile.WriteAllText(fFilename, xml.AsPrettyXml);
end;

{----------------------------------------------------------------------------------------------------------------------}
class constructor TGameSettings.Create;
begin
  fFilename := ExtractFilePath(ParamStr(0)) + 'Settings.xml';

  if TPath.Exists(fFilename) then exit;

  var game := TGameSettings.Create;

  game.Reset;

  game.Save;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameSettings.GetHighScore: integer;
begin
  Result := fHighScore;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameSettings.GetHighScoreName: string;
begin
  Result := fHighScoreName;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameSettings.GetOpenLoops: integer;
begin
  Result := fOpenLoops;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameSettings.GetSeekerCount: integer;
begin
  Result := fSeekerCount;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameSettings.GetSeekerInterval: integer;
begin
  Result := fSeekerInterval;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameSettings.GetTeleportCount: integer;
begin
  Result := fTeleportCount;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TGameSettings.GetTraps: integer;
begin
  Result := fTraps;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameSettings.SetHighScore(const aValue: integer);
begin
  fHighScore := aValue;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameSettings.SetHighScoreName(const aValue: string);
begin
  fHighScoreName := aValue;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameSettings.SetOpenLoops(const aValue: integer);
begin
  fOpenLoops := aValue;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameSettings.SetSeekerCount(const aValue: integer);
begin
  fSeekerCount := aValue;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameSettings.SetSeekerInterval(const aValue: integer);
begin
  fSeekerInterval := aValue;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameSettings.SetTeleportCount(const aValue: integer);
begin
  fTeleportCount := aValue;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TGameSettings.SetTraps(const aValue: integer);
begin
  fTraps := aValue;
end;

end.
