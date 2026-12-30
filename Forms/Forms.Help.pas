unit Forms.Help;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls;

type
  THelpForm = class(TForm)
    Label1: TLabel;
    Label2: TLabel;
    Label3: TLabel;
    Label4: TLabel;
    Label5: TLabel;
    Label6: TLabel;
    Label7: TLabel;
    Label8: TLabel;
    Label9: TLabel;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    { Private declarations }
  public
    class procedure Execute;
  end;

var
  HelpForm: THelpForm;

implementation

{$R *.dfm}

uses
  Aptus.Core;

{ THelpForm }

{----------------------------------------------------------------------------------------------------------------------}
class procedure THelpForm.Execute;
var
  scope: TScope;
begin
  var dlg := scope.Owns(THelpForm.Create(nil));

  dlg.ShowModal;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure THelpForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

end.
