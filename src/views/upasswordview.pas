unit UPasswordView;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ExtCtrls, StdCtrls;

type

  { TPasswordView }

  TPasswordView = class(TForm)
    CancelButton: TButton;
    CloseImage: TImage;
    ClosePanel: TPanel;
    ConfirmEdit: TEdit;
    ConfirmLabel: TLabel;
    CurrentEdit: TEdit;
    CurrentLabel: TLabel;
    LoginEdit: TEdit;
    LoginLabel: TLabel;
    MenuPanel: TPanel;
    ProblemLabel: TLabel;
    SaveButton: TButton;
    TitleLabel: TLabel;
    procedure CloseImageClick(Sender: TObject);
  private

  public

  end;

implementation

{$R *.lfm}

{ TPasswordView }

procedure TPasswordView.CloseImageClick(Sender: TObject);
begin
  Close;
end;

end.
