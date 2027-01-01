unit ULoginView;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ExtCtrls, StdCtrls;

type

  { TLoginView }

  TLoginView = class(TForm)
    CloseImage: TImage;
    ClosePanel: TPanel;
    LoginButton: TButton;
    PasswordLabel: TLabel;
    PasswordEdit: TEdit;
    MenuImage: TImage;
    MenuLabel: TLabel;
    MenuPanel: TPanel;
    TitleLabel: TLabel;
    procedure CloseImageClick(Sender: TObject);
  private

  public

  end;

var
  LoginView: TLoginView;

implementation

{$R *.lfm}

{ TLoginView }

procedure TLoginView.CloseImageClick(Sender: TObject);
begin
  ModalResult:=mrNo;
end;

end.

