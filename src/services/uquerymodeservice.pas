unit UQueryModeService;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, UFiscalUtil, UQueryModeUtil, USetupUtil, USetupService, UIRepositoryProvider, UEnterpriseModel, ULogService;

type

  { IQueryModeService }

  IQueryModeService = interface
    ['{2C6E5C0B-3B1D-4C1A-9E4C-7D0F5B8A6E21}']

    function Current: TFiscalConfig;
    function IsLoginPassword(const APassword: String): Boolean;

    function FindProblem(AEnvironment: TFiscalEnvironment): String;

    procedure Save(AEnvironment: TFiscalEnvironment);

  end;

  { TQueryModeService }

  TQueryModeService = class(TInterfacedObject, IQueryModeService)
  private
    FSession: TFiscalSession;
    FSetup: ISetupService;
    FLogger: ILogger;

    function OpenRepository(const ADatabaseName: String): IRepositoryProvider;
    function FullName(const AAccess: TDatabaseAccess): String;
    function CertificateProblemOf(AEnterprise: TEnterpriseModel; const AConfig: TFiscalConfig): String;
    function ReadEnterprises(const ADatabaseName: String; const AConfig: TFiscalConfig): TRegisteredEnterprises;
    procedure CopyEnterprises(const ASource, ATarget: String; const AConfig: TFiscalConfig);

    function HomologationName: String;
    function HomologationProblem(const AConfig: TFiscalConfig): String;
    procedure PrepareHomologation(const AConfig: TFiscalConfig);

    procedure ReplaceIniValue(const AFileName, ASection, AKey, AValue: String);
    procedure ReplaceIniValues(const AFileName, ASection: String; const AKeys, AValues: array of String);

  public
    constructor Create(const ASession: TFiscalSession; ASetup: ISetupService; ALogger: ILogger);

    function Current: TFiscalConfig;
    function IsLoginPassword(const APassword: String): Boolean;

    function FindProblem(AEnvironment: TFiscalEnvironment): String;

    procedure Save(AEnvironment: TFiscalEnvironment);

  end;

implementation

uses
  IniFiles, UConfigFileUtil, USecureSettingsUtil, UDirectoryUtil, UFirebirdFactory, UEnterpriseUtil, UCertificateService;

{ TQueryModeService }

function TQueryModeService.OpenRepository(const ADatabaseName: String): IRepositoryProvider;
begin
  Result:=TRepositoryProvider.Create(TFirebirdFactory.Create(FLogger, ADatabaseName));
end;

function TQueryModeService.FullName(const AAccess: TDatabaseAccess): String;
begin
  Result:=TSetupUtil.ResolveDatabaseName(AAccess.HostName, AAccess.DatabaseName, TDirectoryUtil.GetDataPath);
end;

function TQueryModeService.CertificateProblemOf(AEnterprise: TEnterpriseModel; const AConfig: TFiscalConfig): String;
var
  Certificate: ICertificateService;
begin
  Certificate:=TCertificateService.Create;

  Result:=TEnterpriseUtil.CertificateProblem(
    Certificate.ReadSource(Certificate.Locate(AEnterprise, AConfig)),
    AEnterprise.CNPJ,
    Now
  );
end;

function TQueryModeService.ReadEnterprises(const ADatabaseName: String; const AConfig: TFiscalConfig): TRegisteredEnterprises;
var
  Repository: IRepositoryProvider;
  Enterprises: TEnterpriseList;
  Problem: String;
  I: Integer;
begin
  Result:=Default(TRegisteredEnterprises);

  Repository:=OpenRepository(ADatabaseName);

  Result.HasRegistration:=Repository.Enterprise.HasRegistrationFields;

  if not Result.HasRegistration then
  begin
    Exit;
  end;

  Enterprises:=Repository.Enterprise.FindAll;
  try
    Result.Total:=Enterprises.Count;

    for I:=0 to Enterprises.Count-1 do
    begin
      if Enterprises[I].IsActive <> 1 then
      begin
        Continue;
      end;

      Inc(Result.Active);

      Problem:=CertificateProblemOf(Enterprises[I], AConfig);

      if Problem = '' then
      begin
        Inc(Result.Ready);
      end
      else if Result.CertificateProblem = '' then
      begin
        Result.CertificateProblem:=Problem;
      end;
    end;
  finally
    Enterprises.Free;
  end;
end;

procedure TQueryModeService.CopyEnterprises(const ASource, ATarget: String; const AConfig: TFiscalConfig);
var
  Source, Target: IRepositoryProvider;
  Enterprises: TEnterpriseList;
  I: Integer;
begin
  Source:=OpenRepository(ASource);
  Target:=OpenRepository(ATarget);

  Enterprises:=Source.Enterprise.FindAll;
  try
    Target.StartTransaction;
    try
      for I:=0 to Enterprises.Count-1 do
      begin
        if (Enterprises[I].IsActive <> 1) or (CertificateProblemOf(Enterprises[I], AConfig) <> '') then
        begin
          Continue;
        end;

        Enterprises[I].LastReturnNSU:=INITIAL_NSU;
        Enterprises[I].MaxReturnNSU:=INITIAL_NSU;
        Enterprises[I].LastDateTime:=0;

        Target.Enterprise.Insert(Enterprises[I]);
      end;

      Target.Commit;
    except
      Target.Rollback;

      raise;
    end;
  finally
    Enterprises.Free;
  end;
end;

function TQueryModeService.HomologationName: String;
var
  Ini: TMemIniFile;
begin
  Ini:=TMemIniFile.Create(TDirectoryUtil.GetDataPath + CONNECTION_FILE);
  try
    Result:=Trim(Ini.ReadString('Config', HOMOLOGATION_KEY, ''));
  finally
    Ini.Free;
  end;

  if Result = '' then
  begin
    Result:=HOMOLOGATION_DATABASE;
  end;
end;

function TQueryModeService.HomologationProblem(const AConfig: TFiscalConfig): String;
var
  Access: TDatabaseAccess;
  Report: TDatabaseReport;
  Enterprises: TRegisteredEnterprises;
begin
  Access:=FSetup.StoredAccess;

  if not TSetupUtil.IsLocalHost(Access.HostName) then
  begin
    Result:='A homologação só funciona com o banco neste computador.';

    Exit;
  end;

  Result:=TQueryModeUtil.EnterprisesProblem(ReadEnterprises(FullName(Access), AConfig), FSession.Environment <> feHomologation);

  Access.DatabaseName:=HomologationName;
  Report:=FSetup.CheckDatabase(Access);

  if TSetupUtil.ReportProblem(Report) <> '' then
  begin
    Result:='Banco de homologação: ' + TSetupUtil.ReportProblem(Report);

    Exit;
  end;

  if (Report.Status <> dsReady) or (Report.Enterprises = 0) then
  begin
    Exit;
  end;

  Enterprises:=ReadEnterprises(FullName(Access), AConfig);

  if not Enterprises.HasRegistration then
  begin
    Result:='Banco de homologação: ' + TQueryModeUtil.EnterprisesProblem(Enterprises, True);

    Exit;
  end;

  if (Result <> '') and ((Enterprises.Ready > 0) or (FSession.Environment = feHomologation)) then
  begin
    Result:=TQueryModeUtil.EnterprisesProblem(Enterprises, True);
  end;
end;

procedure TQueryModeService.PrepareHomologation(const AConfig: TFiscalConfig);
var
  Access: TDatabaseAccess;
  Session: TFiscalSession;
  Main: String;
begin
  Access:=FSetup.StoredAccess;
  Main:=FullName(Access);

  Access.DatabaseName:=HomologationName;

  if FSetup.CheckDatabase(Access).Status = dsMissing then
  begin
    FSetup.CreateDatabase(Access);

    FLogger.Save(tlInformation, 'Banco de homologação criado.');
  end;

  ReplaceIniValue(TDirectoryUtil.GetDataPath + CONNECTION_FILE, 'Config', HOMOLOGATION_KEY, Access.DatabaseName);

  Session:=TSecureSettingsUtil.ReadFiscalSessionFor(AConfig);

  if Session.Problem <> '' then
  begin
    raise ESettings.Create(Session.Problem);
  end;

  if FSetup.CheckDatabase(Access).Enterprises = 0 then
  begin
    CopyEnterprises(Main, Session.DatabaseName, AConfig);
  end;
end;

procedure TQueryModeService.ReplaceIniValue(const AFileName, ASection, AKey, AValue: String);
begin
  ReplaceIniValues(AFileName, ASection, [AKey], [AValue]);
end;

procedure TQueryModeService.ReplaceIniValues(const AFileName, ASection: String; const AKeys, AValues: array of String);
var
  Ini: TMemIniFile;
  Text, Incoming: String;
  I: Integer;
begin
  Text:=TConfigFileUtil.ReadConfigText(AFileName);

  for I:=Low(AKeys) to High(AKeys) do
  begin
    Text:=TQueryModeUtil.SetIniValue(Text, ASection, AKeys[I], AValues[I]);
  end;

  Incoming:=AFileName + '.check';
  try
    TConfigFileUtil.SaveConfigText(Incoming, Text);

    Ini:=TMemIniFile.Create(Incoming);
    try
      for I:=Low(AKeys) to High(AKeys) do
      begin
        if Ini.ReadString(ASection, AKeys[I], '') <> AValues[I] then
        begin
          raise ESettings.Create('O arquivo ' + ExtractFileName(AFileName) + ' tem um formato inesperado e não foi mudado.');
        end;
      end;
    finally
      Ini.Free;
    end;
  finally
    SysUtils.DeleteFile(Incoming);
  end;

  TConfigFileUtil.SaveConfigText(AFileName, Text);
end;

constructor TQueryModeService.Create(const ASession: TFiscalSession; ASetup: ISetupService; ALogger: ILogger);
begin
  inherited Create;

  FSession:=ASession;
  FSetup:=ASetup;
  FLogger:=ALogger;
end;

function TQueryModeService.Current: TFiscalConfig;
begin
  Result:=TSecureSettingsUtil.ReadFiscalConfig;
end;

function TQueryModeService.IsLoginPassword(const APassword: String): Boolean;
begin
  Result:=FSetup.IsLoginPassword(APassword);
end;

function TQueryModeService.FindProblem(AEnvironment: TFiscalEnvironment): String;
var
  Config: TFiscalConfig;
  Access: TDatabaseAccess;
begin
  Result:='';

  if AEnvironment = feDisabled then
  begin
    Exit;
  end;

  Config:=TSecureSettingsUtil.ReadFiscalConfigFor(AEnvironment);

  if Config.Problem <> '' then
  begin
    Result:=Config.Problem;

    Exit;
  end;

  if AEnvironment = feHomologation then
  begin
    Result:=HomologationProblem(Config);

    Exit;
  end;

  Access:=FSetup.StoredAccess;

  Result:=TQueryModeUtil.EnterprisesProblem(ReadEnterprises(FullName(Access), Config), FSession.Environment <> feHomologation);
end;

procedure TQueryModeService.Save(AEnvironment: TFiscalEnvironment);
var
  Problem: String;
begin
  Problem:=FindProblem(AEnvironment);

  if Problem <> '' then
  begin
    raise ESettings.Create(Problem);
  end;

  if AEnvironment = feDisabled then
  begin
    ReplaceIniValue(TDirectoryUtil.GetDataPath + FISCAL_FILE, 'Fiscal', 'Enabled', 'NO');
  end
  else
  begin
    if AEnvironment = feHomologation then
    begin
      PrepareHomologation(TSecureSettingsUtil.ReadFiscalConfigFor(AEnvironment));
    end;

    ReplaceIniValues(TDirectoryUtil.GetDataPath + FISCAL_FILE, 'Fiscal', ['Enabled', 'Environment'], ['YES', TQueryModeUtil.EnvironmentValue(AEnvironment)]);
  end;

  FLogger.Save(tlInformation, 'Consulta à SEFAZ: ' + TQueryModeUtil.ModeName(AEnvironment) + '.');
end;

end.
