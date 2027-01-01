unit ULoginController;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, ULoginView;

type

  { TLoginController }

  TLoginController = class
  private
    FLoginView: TLoginView;
    FPasswordToUse: String;

    procedure OnClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure OnLoginClick(Sender: TObject);

  public
    constructor Create(ALoginView: TLoginView);
    destructor Destroy; override;
  end;

implementation

uses
  Controls, LCLType, USecureSettingsUtil, UViewUtil;

{ TLoginController }

procedure TLoginController.OnClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if FLoginView.ModalResult <> mrYes then
  begin
    FLoginView.ModalResult:=mrNo;
  end;

  CloseAction:=caFree;
end;

procedure TLoginController.OnLoginClick(Sender: TObject);
begin
  if FLoginView.PasswordEdit.Text <> FPasswordToUse then
  begin
    FLoginView.PasswordLabel.Caption:='Senha Inválida';
    FLoginView.PasswordLabel.Font.Color:=$005352EE;

    FLoginView.PasswordEdit.SetFocus;
    FLoginView.PasswordEdit.SelectAll;

    Exit;
  end;

  FLoginView.ModalResult:=mrYes;
end;

constructor TLoginController.Create(ALoginView: TLoginView);
begin
  inherited Create;

  FPasswordToUse:=TSecureSettingsUtil.ReadSecret('login');

  FLoginView:=ALoginView;
  FLoginView.ModalResult:=mrNone;

  FLoginView.OnClose:=@OnClose;
  FLoginView.LoginButton.OnClick:=@OnLoginClick;

  TViewUtil.AddBorder(FLoginView);
end;

destructor TLoginController.Destroy;
begin
  inherited Destroy;
end;

end.

