unit Forms.HighScore;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.ExtCtrls, Vcl.Imaging.pngimage, Vcl.StdCtrls;

type
  THighScoreForm = class(TForm)
    Image1: TImage;
    Image2: TImage;
    Label1: TLabel;
    edtName: TEdit;
    btnOk: TButton;
    procedure btnOkClick(Sender: TObject);
  private
    fName: string;
  public
    class function Execute(const aScore: integer): string;
  end;

implementation

{$R *.dfm}

uses
  Aptus.Core;

{ THighScoreForm }

{----------------------------------------------------------------------------------------------------------------------}
procedure THighScoreForm.btnOkClick(Sender: TObject);
begin
  fName := Trim(edtName.Text);

  if Length(fName) = 0 then exit;

  ModalResult := mrOk;
end;

{----------------------------------------------------------------------------------------------------------------------}
class function THighScoreForm.Execute(const aScore: integer): string;
var
  scope: TScope;
begin
  var dlg := scope.Owns(THighScoreForm.Create(nil));

  dlg.Text := 'Congratulations! You have set a new high score: ' + IntToStr(aScore);

  dlg.ShowModal;

  Result := dlg.fName;
end;

end.
