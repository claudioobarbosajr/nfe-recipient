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
    procedure OnChangePasswordEdit(Sender: TObject);

  public
    constructor Create(ALoginView: TLoginView);
    destructor Destroy; override;
  end;

implementation

uses
  Controls, LCLType, USecureSettings, UViewUtil;

{ TLoginController }

procedure TLoginController.OnClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if FLoginView.ModalResult <> mrYes then
  begin
    FLoginView.ModalResult:=mrNo;
  end;

  CloseAction:=caFree;
end;

procedure TLoginController.OnChangePasswordEdit(Sender: TObject);
begin
  if FLoginView.PasswordEdit.Text <> FPasswordToUse then
  begin
    if Length(FLoginView.PasswordEdit.Text) = Length(FPasswordToUse) then
    begin
      FLoginView.PasswordLabel.Caption:='Senha Inválida';
      FLoginView.PasswordLabel.Font.Color:=$005352EE;
    end;

    Exit;
  end;

  FLoginView.ModalResult := mrYes;
end;

constructor TLoginController.Create(ALoginView: TLoginView);
begin
  inherited Create;

  FPasswordToUse:=ReadSecret('login');

  FLoginView:=ALoginView;
  FLoginView.ModalResult:=mrNone;

  FLoginView.OnClose:=@OnClose;
  FLoginView.PasswordEdit.OnChange:=@OnChangePasswordEdit;

  TViewUtil.AddBorder(FLoginView);
end;

destructor TLoginController.Destroy;
begin
  inherited Destroy;
end;

end.

