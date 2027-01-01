unit UMainController;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, LCLIntf, DB, UMainView, UIRepositoryProvider, ULogService, UMessageController, UDirectoryUtil,
    UFiscalUtil, UEnterpriseModel;

type

  { TMainController }

  TMainController = class
  private
    FMainView: TMainView;
    FRepository: IRepositoryProvider;
    FLogger: ILogger;
    FMessage: IMessageController;
    FSession: TFiscalSession;

    FEnterprises: TEnterpriseList;
    FEnterpriseProblem: String;

    procedure OnShow(Sender: TObject);
    procedure OnClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure OnActivate(Sender: TObject);
    procedure OnMenuClick(Sender: TObject);
    procedure OnBackClick(Sender: TObject);
    procedure OnNFeManifestClick(Sender: TObject);
    procedure OnEnterpriseClick(Sender: TObject);
    procedure OnPasswordClick(Sender: TObject);
    procedure OnQueryModeClick(Sender: TObject);
    procedure OnEnterpriseChange(Sender: TObject);
    procedure OnRefreshClick(Sender: TObject);
    procedure OnDownloadClick(Sender: TObject);
    procedure OnException(Sender: TObject; E: Exception);

    procedure ShowResult(const ATitle, ADetail: String; ATypeMessage: TTypeMessage);
    procedure ShowEnvironment(const AConfig: TFiscalConfig);

    function SelectedEnterprise: TEnterpriseModel;

    procedure LoadEnterprises;
    procedure LoadNFeGrid;

  public
    constructor Create(AMainView: TMainView; ARepository: IRepositoryProvider; ALogger: ILogger; const ASession: TFiscalSession);
    destructor Destroy; override;

  end;

implementation

uses
  Controls, ACBrBase, UViewUtil, UOverlayUtil, ULoginController, ULoginView, UNFeManifestModel, UNFeManifestService,
    UNFeManifestUtil, USecureSettingsUtil, UEnterpriseView, UEnterpriseController, UEnterpriseUtil, UPasswordView, UPasswordController,
    USetupService, UQueryModeView, UQueryModeController, UQueryModeService, UQueryModeUtil, LazUTF8;

{ TMainController }

procedure TMainController.OnShow(Sender: TObject);
var
  LoginController: TLoginController;
  LoginView: TLoginView;
begin
  TViewUtil.KeepInWorkArea(FMainView);
  TViewUtil.AdjustScreen(FMainView);

  FMainView.LeftPanel.Width:=0;

  with TOverlayUtil.Create do
  try

    LoginView:=TLoginView.Create(Nil);
    LoginController:=TLoginController.Create(LoginView);
    try
      if LoginView.ShowModal <> mrYes then
      begin
        FMainView.OnClose:=Nil;

        FMainView.Close;

        Exit;
      end;
    finally
      LoginController.Free;
      LoginView.Free;
    end;

  finally
    Free;
  end;

  LoadEnterprises;

  if FEnterpriseProblem <> '' then
  begin
    ShowResult('Cadastro de empresas.', FEnterpriseProblem, tmError);
  end;
end;

procedure TMainController.OnClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  with TOverlayUtil.Create do
  try
    FMessage:=TMessageController.Create;

    if not FMessage.UserShowMessage('Deseja realmente fechar o sistema?', '', [tmQuestion]) then
    begin
      CloseAction:=caNone;
    end;
  finally
    Free;
  end;
end;

procedure TMainController.OnActivate(Sender: TObject);
begin
  TViewUtil.AdjustScreen(FMainView);
end;

procedure TMainController.OnMenuClick(Sender: TObject);
begin
  FMainView.LeftPanel.Width:=229;
end;

procedure TMainController.OnBackClick(Sender: TObject);
begin
  FMainView.LeftPanel.Width:=0;
end;

procedure TMainController.OnNFeManifestClick(Sender: TObject);
var
  Enterprise: TEnterpriseModel;
  Service: INFeManifestService;
  ManifestResult: TManifestResult;
  TypeMessage: TTypeMessage;
  Config: TFiscalConfig;
  Problem, Environment: String;
begin
  Config:=TSecureSettingsUtil.ReadFiscalConfig;

  ShowEnvironment(Config);

  Problem:=TFiscalUtil.QueryProblem(FSession, Config);

  if Problem = '' then
  begin
    Problem:=FEnterpriseProblem;
  end;

  if (Problem = '') and not Assigned(SelectedEnterprise) then
  begin
    Problem:='Escolha uma empresa.';
  end;

  if Problem <> '' then
  begin
    ShowResult('Consulta bloqueada.', Problem, tmError);

    Exit;
  end;

  Environment:='Ambiente: ' + TFiscalUtil.EnvironmentName(Config.Environment) + '. Empresa: ' + TEnterpriseUtil.FormatCNPJ(SelectedEnterprise.CNPJ) + '. ';

  Enterprise:=Nil;
  try
    try
      Enterprise:=FRepository.Enterprise.FindByID(SelectedEnterprise.ID);

      if not Assigned(Enterprise) or not TEnterpriseUtil.SameCNPJ(Enterprise.CNPJ, SelectedEnterprise.CNPJ) then
      begin
        raise Exception.Create('O cadastro da empresa mudou. Clique em Atualizar.');
      end;

      Service:=TNFeManifestService.Create(
        Enterprise,
        FRepository,
        FLogger,
        Config
      );

      ManifestResult:=Service.ManifestDistCheck;

      ManifestResult.Problem:=StringReplace(StringReplace(ManifestResult.Problem, #13, '', [rfReplaceAll]), #10, ' ', [rfReplaceAll]);

      if UTF8Length(ManifestResult.Problem) > 170 then
      begin
        ManifestResult.Problem:=UTF8Copy(ManifestResult.Problem, 1, 170) + '...';
      end;

      TypeMessage:=tmInformation;

      if UTF8Length(ManifestResult.AcknowledgmentReason) > 120 then
      begin
        ManifestResult.AcknowledgmentReason:=UTF8Copy(ManifestResult.AcknowledgmentReason, 1, 120) + '...';
      end;

      if (ManifestResult.Problem <> '') or (ManifestResult.Failed > 0) or (ManifestResult.Refused > 0) then
      begin
        TypeMessage:=tmError;
      end;

      ShowResult(TNFeManifestUtil.ResultTitle(ManifestResult), Environment + TNFeManifestUtil.ResultDetail(ManifestResult), TypeMessage);
    except
      on E:EACBrException do
      begin
        FLogger.Save(tlError, E.Message);

        ShowResult('Erro ao realizar consulta.', Environment + E.Message, tmError);
      end;

      on E:Exception do
      begin
        FLogger.Save(tlError, E.Message);

        ShowResult('Erro ao realizar consulta.', Environment + E.Message, tmError);
      end;
    end;
  finally
    if Assigned(Enterprise) then
    begin
      Enterprise.Free;
    end;
  end;
end;

procedure TMainController.ShowResult(const ATitle, ADetail: String; ATypeMessage: TTypeMessage);
begin
  with TOverlayUtil.Create do
  try
    FMessage:=TMessageController.Create;

    FMessage.UserShowMessage(ATitle, ADetail, [ATypeMessage]);
  finally
    Free;
  end;
end;

procedure TMainController.ShowEnvironment(const AConfig: TFiscalConfig);
begin
  FMainView.EnvironmentLabel.Caption:=TFiscalUtil.EnvironmentStatus(FSession, AConfig);
end;

function TMainController.SelectedEnterprise: TEnterpriseModel;
var
  Index: Integer;
begin
  Result:=Nil;

  Index:=FMainView.EnterpriseComboBox.ItemIndex;

  if Assigned(FEnterprises) and (Index >= 0) and (Index < FEnterprises.Count) then
  begin
    Result:=FEnterprises[Index];
  end;
end;

procedure TMainController.LoadEnterprises;
var
  SelectedID, I: Integer;
begin
  SelectedID:=0;

  if Assigned(SelectedEnterprise) then
  begin
    SelectedID:=SelectedEnterprise.ID;
  end;

  FMainView.EnterpriseComboBox.Items.Clear;
  FreeAndNil(FEnterprises);
  FEnterpriseProblem:='';

  if not FRepository.Enterprise.HasRegistrationFields then
  begin
    FEnterpriseProblem:='Este banco ainda não tem o cadastro de empresas. Feche o programa e execute sql\update-database.sql ' +
      'no banco. Até lá, a consulta fica bloqueada.';
  end
  else
  begin
    FEnterprises:=FRepository.Enterprise.FindAll;

    for I:=FEnterprises.Count-1 downto 0 do
    begin
      if FEnterprises[I].IsActive <> 1 then
      begin
        FEnterprises.Delete(I);
      end;
    end;

    for I:=0 to FEnterprises.Count-1 do
    begin
      FMainView.EnterpriseComboBox.Items.Add(TEnterpriseUtil.FormatCNPJ(FEnterprises[I].CNPJ) + ' - ' + FEnterprises[I].LegalName);

      if FEnterprises[I].ID = SelectedID then
      begin
        FMainView.EnterpriseComboBox.ItemIndex:=I;
      end;
    end;

    if (FMainView.EnterpriseComboBox.ItemIndex < 0) and (FEnterprises.Count > 0) then
    begin
      FMainView.EnterpriseComboBox.ItemIndex:=0;
    end;

    if FEnterprises.Count = 0 then
    begin
      FEnterpriseProblem:='Nenhuma empresa ativa. Cadastre ou ative uma em Menu, Empresas.';
    end;
  end;

  FMainView.EnterpriseComboBox.Enabled:=FMainView.EnterpriseComboBox.Items.Count > 0;

  LoadNFeGrid;
end;

procedure TMainController.OnPasswordClick(Sender: TObject);
var
  PasswordView: TPasswordView;
  PasswordController: TPasswordController;
  Changed: Boolean;
begin
  with TOverlayUtil.Create do
  try
    PasswordController:=Nil;
    PasswordView:=TPasswordView.Create(Nil);
    try
      PasswordController:=TPasswordController.Create(PasswordView, TSetupService.Create, FLogger);

      Changed:=PasswordView.ShowModal = mrOK;
    finally
      PasswordController.Free;
      PasswordView.Free;
    end;
  finally
    Free;
  end;

  if Changed then
  begin
    ShowResult('Senha trocada.', 'Use a nova senha na próxima vez que abrir o programa.', tmInformation);
  end;
end;

procedure TMainController.OnQueryModeClick(Sender: TObject);
var
  QueryModeView: TQueryModeView;
  QueryModeController: TQueryModeController;
  Changed: Boolean;
begin
  with TOverlayUtil.Create do
  try
    QueryModeController:=Nil;
    QueryModeView:=TQueryModeView.Create(Nil);
    try
      QueryModeController:=TQueryModeController.Create(
        QueryModeView,
        TQueryModeService.Create(FSession, TSetupService.Create, FLogger),
        FLogger,
        FSession
      );

      Changed:=QueryModeView.ShowModal = mrOK;
    finally
      QueryModeController.Free;
      QueryModeView.Free;
    end;
  finally
    Free;
  end;

  ShowEnvironment(TSecureSettingsUtil.ReadFiscalConfig);

  if Changed then
  begin
    ShowResult('Consulta à SEFAZ.', TQueryModeUtil.SavedText(FSession, TSecureSettingsUtil.ReadFiscalConfig), tmInformation);
  end;
end;

procedure TMainController.OnEnterpriseClick(Sender: TObject);
var
  EnterpriseView: TEnterpriseView;
  EnterpriseController: TEnterpriseController;
begin
  if not FRepository.Enterprise.HasRegistrationFields then
  begin
    ShowResult('Cadastro de empresas.', FEnterpriseProblem, tmError);

    Exit;
  end;

  with TOverlayUtil.Create do
  try
    EnterpriseController:=Nil;
    EnterpriseView:=TEnterpriseView.Create(Nil);
    try
      EnterpriseController:=TEnterpriseController.Create(EnterpriseView, FRepository, FLogger, TSecureSettingsUtil.ReadFiscalConfig);

      EnterpriseView.ShowModal;
    finally
      EnterpriseController.Free;
      EnterpriseView.Free;
    end;
  finally
    Free;
  end;

  LoadEnterprises;
end;

procedure TMainController.OnEnterpriseChange(Sender: TObject);
begin
  LoadNFeGrid;
end;

procedure TMainController.OnRefreshClick(Sender: TObject);
begin
  LoadEnterprises;
end;

procedure TMainController.OnDownloadClick(Sender: TObject);
var
  NFeManifest: TNFeManifestModel;
  Stream: TFileStream;
  XML: String;
begin
  if FMainView.NFeBufDataset.IsEmpty then
  begin
    ShowResult('Nenhuma nota para baixar.', 'A empresa escolhida não tem notas na lista.', tmError);

    Exit;
  end;

  XML:='';

  NFeManifest:=FRepository.NFeManifest.FindByID(FMainView.NFeBufDataset.FieldByName('ID').AsInteger);
  try
    if Assigned(NFeManifest) then
    begin
      XML:=NFeManifest.XML;
    end;
  finally
    NFeManifest.Free;
  end;

  if Trim(XML) = '' then
  begin
    ShowResult('XML ainda não disponível.', 'Esta nota só tem o resumo. O XML completo chega em uma consulta depois da ciência.', tmError);

    Exit;
  end;

  FMainView.SaveDialog.Filter:='XML (*.xml)|*.xml';
  FMainView.SaveDialog.FileName:=FMainView.NFeBufDataset.FieldByName('NFE_KEY').AsString + '.xml';

  if not FMainView.SaveDialog.Execute then
  begin
    Exit;
  end;

  Stream:=TFileStream.Create(FMainView.SaveDialog.FileName, fmCreate);
  try
    Stream.WriteBuffer(XML[1], Length(XML));
  finally
    Stream.Free;
  end;
end;

procedure TMainController.OnException(Sender: TObject; E: Exception);
var
  Target: TForm;
  Detail: String;
begin
  Detail:=StringReplace(StringReplace(E.Message, #13, '', [rfReplaceAll]), #10, ' ', [rfReplaceAll]);

  if FindInvalidUTF8Codepoint(PChar(Detail), Length(Detail)) >= 0 then
  begin
    Detail:=WinCPToUTF8(Detail);
  end;

  if UTF8Length(Detail) > 170 then
  begin
    Detail:=UTF8Copy(Detail, 1, 170) + '...';
  end;

  try
    FLogger.Save(tlError, E.Message);
  except
    Detail:=Detail + LineEnding + 'O erro não foi gravado no log.';
  end;

  Target:=Screen.ActiveForm;

  if Target = FMainView then
  begin
    Target:=Nil;
  end;

  with TOverlayUtil.Create(Target) do
  try
    FMessage:=TMessageController.Create;

    FMessage.UserShowMessage('A operação não foi concluída.', Detail, [tmError]);
  finally
    Free;
  end;
end;

procedure TMainController.LoadNFeGrid;
var
  NFeManifestList: TNFeManifestList;
  NFeManifest: TNFeManifestModel;
  IDEnterprise, I: Integer;
begin
  IDEnterprise:=LEGACY_ENTERPRISE_ID;

  if Assigned(FEnterprises) then
  begin
    IDEnterprise:=0;
  end;

  if Assigned(SelectedEnterprise) then
  begin
    IDEnterprise:=SelectedEnterprise.ID;
  end;

  FMainView.EnterpriseComboBox.Hint:=FMainView.EnterpriseComboBox.Text;

  FMainView.NFeBufDataset.Close;
  FMainView.NFeBufDataset.IndexName:='';
  FMainView.NFeBufDataset.CreateDataset;
  FMainView.NFeBufDataset.Open;

  NFeManifestList:=FRepository.NFeManifest.FindSummaryByEnterprise(IDEnterprise);
  try
    for I:=0 to NFeManifestList.Count-1 do
    begin
      NFeManifest:=NFeManifestList[I];

      FMainView.NFeBufDataset.Append;

      FMainView.NFeBufDataset.FieldByName('ID').AsInteger:=NFeManifest.ID;
      FMainView.NFeBufDataset.FieldByName('ISSUE_DATE').AsDateTime:=NFeManifest.IssueDate;
      FMainView.NFeBufDataset.FieldByName('ISSUER').AsString:=NFeManifest.Issuer;
      FMainView.NFeBufDataset.FieldByName('TOTAL_VALUE').AsCurrency:=NFeManifest.TotalValue;
      FMainView.NFeBufDataset.FieldByName('NFE_KEY').AsString:=NFeManifest.NFeKey;
      FMainView.NFeBufDataset.FieldByName('EVENT_STATUS').AsString:=TNFeManifestUtil.EventStatusText(
        NFeManifest.EventStatus, NFeManifest.AcknowledgmentRefused = 1, NFeManifest.AcknowledgmentReason);

      if NFeManifest.IsCancelled = 1 then
      begin
        FMainView.NFeBufDataset.FieldByName('SITUATION').AsString:='CANCELADA';
      end;

      FMainView.NFeBufDataset.Post;
    end;
  finally
    NFeManifestList.Free;
  end;

  FMainView.NFeBufDataset.AddIndex(
    'IDX_ISSUE_DATE_DESC',
    'ISSUE_DATE',
    [ixDescending]
  );

  FMainView.NFeBufDataset.IndexName:='IDX_ISSUE_DATE_DESC';

  FMainView.NFeBufDataset.First;
end;

constructor TMainController.Create(AMainView: TMainView; ARepository: IRepositoryProvider; ALogger: ILogger; const ASession: TFiscalSession);
begin
  inherited Create;

  FMainView:=AMainView;
  FRepository:=ARepository;
  FLogger:=ALogger;
  FSession:=ASession;

  FMainView.OnShow:=@OnShow;
  FMainView.OnClose:=@OnClose;
  FMainView.OnActivate:=@OnActivate;

  FMainView.OnMenuClick:=@OnMenuClick;
  FMainView.OnBackClick:=@OnBackClick;
  FMainView.OnNFeManifestClick:=@OnNFeManifestClick;
  FMainView.OnEnterpriseClick:=@OnEnterpriseClick;
  FMainView.OnPasswordClick:=@OnPasswordClick;
  FMainView.OnQueryModeClick:=@OnQueryModeClick;
  FMainView.EnterpriseComboBox.OnChange:=@OnEnterpriseChange;
  FMainView.OnRefreshClick:=@OnRefreshClick;
  FMainView.OnDownloadClick:=@OnDownloadClick;

  Application.OnException:=@OnException;

  ShowEnvironment(TSecureSettingsUtil.ReadFiscalConfig);
end;

destructor TMainController.Destroy;
begin
  Application.OnException:=Nil;

  FEnterprises.Free;

  inherited Destroy;
end;

end.

