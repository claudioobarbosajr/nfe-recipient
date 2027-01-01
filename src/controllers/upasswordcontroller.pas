unit UPasswordController;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, UPasswordView, USetupService, ULogService;

type

  { TPasswordController }

  TPasswordController = class
  private
    FView: TPasswordView;
    FService: ISetupService;
    FLogger: ILogger;

    procedure OnSaveClick(Sender: TObject);

    function FindProblem: String;

  public
    constructor Create(AView: TPasswordView; AService: ISetupService; ALogger: ILogger);

  end;

implementation

uses
  Controls, USetupUtil, UViewUtil;

{ TPasswordController }

procedure TPasswordController.OnSaveClick(Sender: TObject);
var
  Problem: String;
begin
  try
    Problem:=FindProblem;

    if Problem <> '' then
    begin
      FView.ProblemLabel.Caption:=Problem;

      Exit;
    end;

    FService.ChangeLoginPassword(FView.LoginEdit.Text);
  except
    on E:Exception do
    begin
      FLogger.Save(tlError, 'Senha de entrada não trocada. ' + E.Message);

      FView.ProblemLabel.Caption:='Não foi possível trocar a senha. ' + E.Message;

      Exit;
    end;
  end;

  FLogger.Save(tlInformation, 'Senha de entrada trocada.');

  FView.CurrentEdit.Text:='';
  FView.LoginEdit.Text:='';
  FView.ConfirmEdit.Text:='';
  FView.ModalResult:=mrOK;
end;

function TPasswordController.FindProblem: String;
begin
  if not FService.IsLoginPassword(FView.CurrentEdit.Text) then
  begin
    Result:='A senha atual está incorreta.';

    Exit;
  end;

  Result:=TSetupUtil.NewPasswordProblem(FView.LoginEdit.Text, FView.ConfirmEdit.Text);

  if (Result = '') and (FView.LoginEdit.Text = FView.CurrentEdit.Text) then
  begin
    Result:='A nova senha é igual à atual.';
  end;
end;

constructor TPasswordController.Create(AView: TPasswordView; AService: ISetupService; ALogger: ILogger);
begin
  inherited Create;

  FView:=AView;
  FService:=AService;
  FLogger:=ALogger;

  TViewUtil.AddBorder(FView);

  FView.SaveButton.OnClick:=@OnSaveClick;
end;

end.
