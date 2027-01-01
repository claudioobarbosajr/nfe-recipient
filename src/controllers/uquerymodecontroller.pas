unit UQueryModeController;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, UQueryModeView, UQueryModeService, UFiscalUtil, ULogService;

type

  { TQueryModeController }

  TQueryModeController = class
  private
    FView: TQueryModeView;
    FService: IQueryModeService;
    FLogger: ILogger;
    FSession: TFiscalSession;
    FCurrent: TFiscalConfig;

    procedure OnModeChange(Sender: TObject);
    procedure OnSaveClick(Sender: TObject);

    function Selected: TFiscalEnvironment;
    function FindProblem: String;
    function ConfirmProduction: Boolean;

    procedure ShowProblem(const AProblem: String);

  public
    constructor Create(AView: TQueryModeView; AService: IQueryModeService; ALogger: ILogger; const ASession: TFiscalSession);

  end;

implementation

uses
  Forms, Controls, UQueryModeUtil, UMessageController, UOverlayUtil, UViewUtil;

{ TQueryModeController }

procedure TQueryModeController.OnModeChange(Sender: TObject);
begin
  FView.NoteLabel.Caption:=TQueryModeUtil.ModeNote(Selected);

  ShowProblem('');
end;

procedure TQueryModeController.OnSaveClick(Sender: TObject);
var
  Problem: String;
begin
  try
    Screen.Cursor:=crHourGlass;
    try
      Problem:=FindProblem;
    finally
      Screen.Cursor:=crDefault;
    end;

    if Problem <> '' then
    begin
      ShowProblem(Problem);

      Exit;
    end;

    if (Selected = feProduction) and not ConfirmProduction then
    begin
      Exit;
    end;

    Screen.Cursor:=crHourGlass;
    try
      FService.Save(Selected);
    finally
      Screen.Cursor:=crDefault;
    end;
  except
    on E:Exception do
    begin
      FLogger.Save(tlError, 'Consulta à SEFAZ não mudada. ' + E.Message);

      ShowProblem('Nada foi mudado na consulta. ' + E.Message);

      Exit;
    end;
  end;

  FView.PasswordEdit.Text:='';
  FView.ModalResult:=mrOK;
end;

function TQueryModeController.Selected: TFiscalEnvironment;
begin
  Result:=feDisabled;

  if FView.HomologationRadio.Checked then
  begin
    Result:=feHomologation;
  end;

  if FView.ProductionRadio.Checked then
  begin
    Result:=feProduction;
  end;
end;

function TQueryModeController.FindProblem: String;
begin
  if TQueryModeUtil.IsSameMode(FSession, FCurrent, Selected) then
  begin
    Result:='A consulta já está assim. Escolha outra opção ou cancele.';

    Exit;
  end;

  if not FService.IsLoginPassword(FView.PasswordEdit.Text) then
  begin
    Result:='A senha de entrada está incorreta.';

    Exit;
  end;

  Result:=FService.FindProblem(Selected);
end;

function TQueryModeController.ConfirmProduction: Boolean;
var
  Message: IMessageController;
begin
  with TOverlayUtil.Create(FView) do
  try
    Message:=TMessageController.Create;

    Result:=Message.UserShowMessage('Ligar a consulta em Produção?', PRODUCTION_WARNING, [tmQuestion]);
  finally
    Free;
  end;
end;

procedure TQueryModeController.ShowProblem(const AProblem: String);
begin
  FView.ProblemLabel.Caption:=AProblem;
end;

constructor TQueryModeController.Create(AView: TQueryModeView; AService: IQueryModeService; ALogger: ILogger; const ASession: TFiscalSession);
begin
  inherited Create;

  FView:=AView;
  FService:=AService;
  FLogger:=ALogger;
  FSession:=ASession;
  FCurrent:=FService.Current;

  TViewUtil.AddBorder(FView);

  FView.CurrentLabel.Caption:=TQueryModeUtil.CurrentModeText(FSession, FCurrent);
  FView.DisabledRadio.Checked:=FCurrent.Environment = feDisabled;
  FView.HomologationRadio.Checked:=FCurrent.Environment = feHomologation;
  FView.ProductionRadio.Checked:=FCurrent.Environment = feProduction;

  OnModeChange(FView);

  FView.DisabledRadio.OnChange:=@OnModeChange;
  FView.HomologationRadio.OnChange:=@OnModeChange;
  FView.ProductionRadio.OnChange:=@OnModeChange;
  FView.SaveButton.OnClick:=@OnSaveClick;
end;

end.
