unit USetupView;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ExtCtrls, StdCtrls;

type

  { TSetupView }

  TSetupView = class(TForm)
    CancelButton: TButton;
    ChooseButton: TButton;
    CloseImage: TImage;
    ClosePanel: TPanel;
    ConfirmEdit: TEdit;
    ConfirmLabel: TLabel;
    CurrentEdit: TEdit;
    CurrentLabel: TLabel;
    DatabaseEdit: TEdit;
    DatabaseLabel: TLabel;
    EmbeddedLabel: TLabel;
    HostEdit: TEdit;
    HostLabel: TLabel;
    LoginEdit: TEdit;
    LoginLabel: TLabel;
    MenuPanel: TPanel;
    OpenDialog: TOpenDialog;
    PasswordEdit: TEdit;
    PasswordLabel: TLabel;
    ProblemLabel: TLabel;
    ReasonLabel: TLabel;
    SaveButton: TButton;
    ServerCheckBox: TCheckBox;
    TestButton: TButton;
    TitleLabel: TLabel;
    UserEdit: TEdit;
    UserLabel: TLabel;
    procedure CloseImageClick(Sender: TObject);
  private

  public

  end;

implementation

{$R *.lfm}

{ TSetupView }

procedure TSetupView.CloseImageClick(Sender: TObject);
begin
  Close;
end;

end.
