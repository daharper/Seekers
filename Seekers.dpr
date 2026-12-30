program Seekers;

uses
  Vcl.Forms,
  Forms.Main in 'Forms\Forms.Main.pas' {MainForm},
  Game.Events in 'Game\Game.Events.pas',
  Aptus.Collections.Core in 'Aptus\Aptus.Collections.Core.pas',
  Aptus.Core in 'Aptus\Aptus.Core.pas',
  Aptus.Messaging in 'Aptus\Aptus.Messaging.pas',
  Game.Maze in 'Game\Game.Maze.pas',
  Vcl.Themes,
  Vcl.Styles,
  Game.Entities in 'Game\Game.Entities.pas',
  Game.Engine in 'Game\Game.Engine.pas',
  Aptus.Conversions in 'Aptus\Aptus.Conversions.pas',
  Aptus.Dynamic in 'Aptus\Aptus.Dynamic.pas',
  Aptus.Reflection in 'Aptus\Aptus.Reflection.pas',
  Aptus.Text in 'Aptus\Aptus.Text.pas',
  Aptus.Xml in 'Aptus\Aptus.Xml.pas',
  Game.Settings in 'Game\Game.Settings.pas',
  Forms.HighScore in 'Forms\Forms.HighScore.pas' {HighScoreForm},
  Forms.Help in 'Forms\Forms.Help.pas' {HelpForm};

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'Seekers (Aptus 0.1)';
  TStyleManager.TrySetStyle('Windows10 BlackPearl');
  Application.CreateForm(TMainForm, MainForm);
  Application.CreateForm(THelpForm, HelpForm);
  Application.Run;
end.
