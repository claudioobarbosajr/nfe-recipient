unit USetupController;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, USetupView, USetupUtil, USetupService, ULogService;

type

  { TSetupController }

  TSetupController = class
  private
    FView: TSetupView;
    FService: ISetupService;
    FLogger: ILogger;
    FState: TSetupState;
    FHasEngine: Boolean;

    procedure OnChooseClick(Sender: TObject);
    procedure OnTestClick(Sender: TObject);
    procedure OnSaveClick(Sender: TObject);
    procedure OnServerChange(Sender: TObject);

    function IsEmbedded: Boolean;
    procedure ShowState;
    procedure ShowFields;
    procedure ShowProblem(const AProblem: String);

    function TypedAccess: TDatabaseAccess;
    function LoginProblem: String;
    function EmbeddedAccessProblem(const AReport: TDatabaseReport): String;
    function ConfirmNewDatabase: Boolean;
    function TrySave: Boolean;

  public
    constructor Create(AView: TSetupView; AService: ISetupService; ALogger: ILogger);

    function Run: Boolean;

  end;

implementation

uses
  Forms, Controls, UDirectoryUtil, UMessageController, UOverlayUtil, UViewUtil;

const
  DEFAULT_HOST = 'localhost';

{ TSetupController }

procedure TSetupController.OnChooseClick(Sender: TObject);
begin
  if FView.OpenDialog.Execute then
  begin
    FView.DatabaseEdit.Text:=FView.OpenDialog.FileName;
  end;
end;

procedure TSetupController.OnTestClick(Sender: TObject);
var
  Access: TDatabaseAccess;
  Problem: String;
begin
  Access:=TypedAccess;
  Problem:=TSetupUtil.AccessProblem(Access);

  if Problem = '' then
  begin
    Screen.Cursor:=crHourGlass;
    try
      Problem:=TSetupUtil.ReportText(FService.CheckDatabase(Access));
    finally
      Screen.Cursor:=crDefault;
    end;
  end;

  ShowProblem(Problem);
end;

procedure TSetupController.OnSaveClick(Sender: TObject);
var
  State: TSetupState;
begin
  try
    if not TrySave then
    begin
      Exit;
    end;

    State:=FService.Inspect;
  except
    on E:Exception do
    begin
      FLogger.Save(tlError, 'Configuração não gravada. ' + E.Message);

      ShowProblem('A configuração não foi gravada. ' + E.Message);

      Exit;
    end;
  end;

  if not TSetupUtil.CanStart(State) then
  begin
    ShowProblem(TSetupUtil.SetupReason(State));

    Exit;
  end;

  FLogger.Save(tlInformation, 'Configuração gravada.');

  FView.CurrentEdit.Text:='';
  FView.LoginEdit.Text:='';
  FView.ConfirmEdit.Text:='';
  FView.PasswordEdit.Text:='';
  FView.ModalResult:=mrOK;
end;

procedure TSetupController.OnServerChange(Sender: TObject);
begin
  ShowProblem('');
  ShowFields;
end;

function TSetupController.IsEmbedded: Boolean;
begin
  Result:=FHasEngine and not FView.ServerCheckBox.Checked;
end;

procedure TSetupController.ShowState;
var
  Access: TDatabaseAccess;
begin
  Access:=FService.CurrentAccess;

  FView.ServerCheckBox.Visible:=FHasEngine;
  FView.ServerCheckBox.Checked:=not Access.Embedded;

  if Access.HostName = '' then
  begin
    Access.HostName:=DEFAULT_HOST;
  end;

  if Access.DatabaseName = '' then
  begin
    Access.DatabaseName:=DEFAULT_DATABASE;
  end;

  FView.HostEdit.Text:=Access.HostName;
  FView.DatabaseEdit.Text:=Access.DatabaseName;
  FView.ReasonLabel.Caption:=TSetupUtil.SetupReason(FState);
  FView.EmbeddedLabel.Caption:='Os dados ficam neste computador, em ' + TDirectoryUtil.GetDataPath;

  ShowFields;
end;

procedure TSetupController.ShowFields;
var
  NeedsCurrent, Server: Boolean;
begin
  NeedsCurrent:=TSetupUtil.NeedsCurrentPassword(FState, IsEmbedded);
  Server:=not IsEmbedded;

  FView.EmbeddedLabel.Visible:=not Server;
  FView.HostLabel.Visible:=Server;
  FView.HostEdit.Visible:=Server;
  FView.DatabaseLabel.Visible:=Server;
  FView.DatabaseEdit.Visible:=Server;
  FView.ChooseButton.Visible:=Server;
  FView.UserLabel.Visible:=Server;
  FView.UserEdit.Visible:=Server;
  FView.PasswordLabel.Visible:=Server;
  FView.PasswordEdit.Visible:=Server;
  FView.TestButton.Visible:=Server;

  FView.CurrentLabel.Visible:=NeedsCurrent;
  FView.CurrentEdit.Visible:=NeedsCurrent;
  FView.LoginLabel.Visible:=not NeedsCurrent;
  FView.LoginEdit.Visible:=not NeedsCurrent;
  FView.ConfirmLabel.Visible:=not NeedsCurrent;
  FView.ConfirmEdit.Visible:=not NeedsCurrent;
end;

procedure TSetupController.ShowProblem(const AProblem: String);
begin
  FView.ProblemLabel.Caption:=AProblem;
end;

function TSetupController.TypedAccess: TDatabaseAccess;
begin
  Result:=Default(TDatabaseAccess);

  if IsEmbedded then
  begin
    Result.Embedded:=True;
    Result.DatabaseName:=DEFAULT_DATABASE;

    if FState.Embedded then
    begin
      Result.DatabaseName:=FService.CurrentAccess.DatabaseName;
    end;

    Exit;
  end;

  Result.HostName:=Trim(FView.HostEdit.Text);
  Result.DatabaseName:=Trim(FView.DatabaseEdit.Text);
  Result.UserName:=Trim(FView.UserEdit.Text);
  Result.Password:=FView.PasswordEdit.Text;
end;

function TSetupController.LoginProblem: String;
begin
  Result:='';

  if TSetupUtil.NeedsCurrentPassword(FState, IsEmbedded) then
  begin
    if not FService.IsLoginPassword(FView.CurrentEdit.Text) then
    begin
      Result:='A senha de entrada atual está incorreta.';
    end;

    Exit;
  end;

  Result:=TSetupUtil.NewPasswordProblem(FView.LoginEdit.Text, FView.ConfirmEdit.Text);
end;

function TSetupController.EmbeddedAccessProblem(const AReport: TDatabaseReport): String;
var
  State: TSetupState;
begin
  State:=FState;
  State.HasAccessKey:=AReport.HasAccessKey;
  State.HasData:=(AReport.Enterprises > 0) or (AReport.Notes > 0);

  Result:=TSetupUtil.EmbeddedProblem(State);

  if (Result = '') and AReport.HasAccessKey and not FState.HasAccessKey then
  begin
    Result:='Já existe um banco com senha de entrada nesta pasta. Fale com o suporte.';
  end;
end;

function TSetupController.ConfirmNewDatabase: Boolean;
var
  Message: IMessageController;
begin
  with TOverlayUtil.Create(FView) do
  try
    Message:=TMessageController.Create;

    Result:=Message.UserShowMessage('Criar um banco vazio?', '', [tmQuestion]);
  finally
    Free;
  end;
end;

function TSetupController.TrySave: Boolean;
var
  Access: TDatabaseAccess;
  Report: TDatabaseReport;
  Problem: String;
begin
  Result:=False;

  Access:=TypedAccess;
  Problem:=LoginProblem;

  if Problem = '' then
  begin
    Problem:=TSetupUtil.AccessProblem(Access);
  end;

  if Problem = '' then
  begin
    Report:=FService.CheckDatabase(Access);
    Problem:=TSetupUtil.ReportProblem(Report);

    if (Problem = '') and Access.Embedded then
    begin
      Problem:=EmbeddedAccessProblem(Report);
    end;
  end;

  if Problem <> '' then
  begin
    ShowProblem(Problem);

    Exit;
  end;

  if Report.Status = dsMissing then
  begin
    if not ConfirmNewDatabase then
    begin
      Exit;
    end;

    FService.CreateDatabase(Access);

    FLogger.Save(tlInformation, 'Banco de dados criado.');

    Problem:=TSetupUtil.ReportProblem(FService.CheckDatabase(Access));

    if Problem <> '' then
    begin
      ShowProblem(Problem);

      Exit;
    end;
  end;

  if TSetupUtil.NeedsCurrentPassword(FState, IsEmbedded) then
  begin
    FService.Save(Access, FView.CurrentEdit.Text);
  end
  else
  begin
    FService.Save(Access, FView.LoginEdit.Text);
  end;

  Result:=True;
end;

constructor TSetupController.Create(AView: TSetupView; AService: ISetupService; ALogger: ILogger);
begin
  inherited Create;

  FView:=AView;
  FService:=AService;
  FLogger:=ALogger;
  FHasEngine:=TDirectoryUtil.HasEmbeddedFirebird;

  TViewUtil.AddBorder(FView);

  FView.ChooseButton.OnClick:=@OnChooseClick;
  FView.TestButton.OnClick:=@OnTestClick;
  FView.SaveButton.OnClick:=@OnSaveClick;
end;

function TSetupController.Run: Boolean;
var
  Backup: String;
begin
  FState:=FService.Inspect;

  Result:=TSetupUtil.CanStart(FState);

  if not Result then
  begin
    ShowState;

    FView.ServerCheckBox.OnChange:=@OnServerChange;

    Result:=FView.ShowModal = mrOK;
  end;

  if not Result then
  begin
    Exit;
  end;

  Backup:=FService.UpdateDatabase(FService.SessionAccess);

  if Backup <> '' then
  begin
    FLogger.Save(tlInformation, 'Banco atualizado. Cópia de antes: ' + Backup);
  end;
end;

end.
