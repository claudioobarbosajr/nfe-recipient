unit USetupService;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, IBConnection, SQLDB, USetupUtil;

type

  { ISetupService }

  ISetupService = interface
    ['{0C1C8A5E-52A1-4B0C-8F59-1F0A6B1B7C36}']

    function Inspect: TSetupState;
    function CurrentAccess: TDatabaseAccess;

    function StoredAccess: TDatabaseAccess;

    function CheckDatabase(const AAccess: TDatabaseAccess): TDatabaseReport;
    procedure CreateDatabase(const AAccess: TDatabaseAccess);

    function SessionAccess: TDatabaseAccess;

    function UpdateDatabase(const AAccess: TDatabaseAccess): String;

    procedure Save(const AAccess: TDatabaseAccess; const ALoginPassword: String);

    function IsLoginPassword(const APassword: String): Boolean;
    procedure ChangeLoginPassword(const APassword: String);

  end;

  { TSetupService }

  TSetupService = class(TInterfacedObject, ISetupService)
  private
    function DatabaseErrorText(AException: Exception; const AAccess: TDatabaseAccess): String;
    function BackupSuffix: String;
    function ReadInteger(AQuery: TSQLQuery; const ASQL: String): Integer;
    function HasTable(AQuery: TSQLQuery; const AName: String): Boolean;
    function ReadAccessKey(const AAccess: TDatabaseAccess): String;
    procedure WriteAccessKey(const AAccess: TDatabaseAccess; const APassword: String);
    function CreateConnection(const AAccess: TDatabaseAccess): TIBConnection;
    procedure RunScript(AConnection: TIBConnection; ATransaction: TSQLTransaction; const AResource: String);
    procedure RunUpdate(const AAccess: TDatabaseAccess);
    function BackupFile(const AAccess: TDatabaseAccess; const ABefore: TDatabaseReport): String;
    function BackupOnServer(const AAccess: TDatabaseAccess): String;
    procedure ReplaceSecret(const AName, AValue: String);
    procedure WriteFiscalConfig;

  public
    function Inspect: TSetupState;
    function CurrentAccess: TDatabaseAccess;
    function StoredAccess: TDatabaseAccess;

    function CheckDatabase(const AAccess: TDatabaseAccess): TDatabaseReport;
    procedure CreateDatabase(const AAccess: TDatabaseAccess);

    function SessionAccess: TDatabaseAccess;

    function UpdateDatabase(const AAccess: TDatabaseAccess): String;

    procedure Save(const AAccess: TDatabaseAccess; const ALoginPassword: String);

    function IsLoginPassword(const APassword: String): Boolean;
    procedure ChangeLoginPassword(const APassword: String);

  end;

implementation

uses
  LCLType, Windows, IniFiles, SQLScript, FBAdmin, UDirectoryUtil, UIniFileService, USecureSettingsUtil, UFirebirdConnectionService, UPasswordUtil,
    UFiscalUtil, UQueryModeUtil;

const
  CREATE_RESOURCE = 'INITIAL_DATABASE';
  UPDATE_RESOURCE = 'UPDATE_DATABASE';

  ISC_LOGIN = 335544472;
  ISC_IO_ERROR = 335544344;
  ISC_NETWORK_ERROR = 335544721;
  ISC_CONNECT_REJECT = 335544421;

{ TSetupService }

function TSetupService.DatabaseErrorText(AException: Exception; const AAccess: TDatabaseAccess): String;
var
  Code: Integer;
begin
  Code:=0;

  if AAccess.Embedded then
  begin
    Result:='Não foi possível abrir o banco. Confira se o programa já está aberto e se há permissão na pasta dos dados. ' + AException.Message;

    Exit;
  end;

  if AException is EIBDatabaseError then
  begin
    Code:=EIBDatabaseError(AException).ErrorCode;
  end;

  case Code of
    ISC_LOGIN: Result:='O usuário ou a senha do banco está incorreto.';
    ISC_NETWORK_ERROR, ISC_CONNECT_REJECT: Result:='O servidor Firebird não respondeu em ' + Trim(AAccess.HostName) +
      '. Confira se ele está instalado e em execução.';
    ISC_IO_ERROR: Result:='O servidor Firebird não conseguiu abrir o banco. Confira o caminho e a permissão da pasta.';
  else
    Result:='Não foi possível abrir o banco. ' + AException.Message;
  end;
end;

function TSetupService.BackupSuffix: String;
begin
  Result:=FormatDateTime('"-before-version-' + IntToStr(SCHEMA_VERSION) + '-"yyyymmdd"-"hhnnss', Now);
end;

function TSetupService.ReadInteger(AQuery: TSQLQuery; const ASQL: String): Integer;
begin
  AQuery.Close;
  AQuery.SQL.Text:=ASQL;
  AQuery.Open;

  Result:=0;

  if not AQuery.EOF then
  begin
    Result:=AQuery.Fields[0].AsInteger;
  end;

  AQuery.Close;
end;

function TSetupService.HasTable(AQuery: TSQLQuery; const AName: String): Boolean;
begin
  Result:=ReadInteger(AQuery, 'SELECT COUNT(*) FROM RDB$RELATIONS WHERE RDB$RELATION_NAME = ''' + AName + '''') > 0;
end;

function TSetupService.ReadAccessKey(const AAccess: TDatabaseAccess): String;
var
  Connection: TIBConnection;
  Transaction: TSQLTransaction;
  Query: TSQLQuery;
begin
  Connection:=CreateConnection(AAccess);
  Transaction:=TSQLTransaction.Create(Nil);
  Query:=TSQLQuery.Create(Nil);
  try
    Transaction.DataBase:=Connection;
    Query.DataBase:=Connection;
    Query.Transaction:=Transaction;
    Query.SQL.Text:='SELECT PASSWORD_HASH FROM ACCESS_KEY';
    Query.Open;

    Result:=Query.Fields[0].AsString;
  finally
    Query.Free;
    Transaction.Free;
    Connection.Free;
  end;
end;

procedure TSetupService.WriteAccessKey(const AAccess: TDatabaseAccess; const APassword: String);
var
  Connection: TIBConnection;
  Transaction: TSQLTransaction;
  Query: TSQLQuery;
begin
  Connection:=CreateConnection(AAccess);
  Transaction:=TSQLTransaction.Create(Nil);
  Query:=TSQLQuery.Create(Nil);
  try
    Transaction.DataBase:=Connection;
    Query.DataBase:=Connection;
    Query.Transaction:=Transaction;

    Query.SQL.Text:='SELECT COUNT(*) FROM RDB$RELATIONS WHERE RDB$RELATION_NAME = ''ACCESS_KEY''';
    Query.Open;

    if Query.Fields[0].AsInteger = 0 then
    begin
      Exit;
    end;

    Query.Close;
    Query.SQL.Text:='DELETE FROM ACCESS_KEY';
    Query.ExecSQL;
    Query.SQL.Text:='INSERT INTO ACCESS_KEY (PASSWORD_HASH) VALUES (:PASSWORD_HASH)';
    Query.ParamByName('PASSWORD_HASH').AsString:=TPasswordUtil.HashPassword(APassword);
    Query.ExecSQL;

    Transaction.Commit;
  finally
    Query.Free;
    Transaction.Free;
    Connection.Free;
  end;
end;

function TSetupService.CreateConnection(const AAccess: TDatabaseAccess): TIBConnection;
begin
  Result:=TIBConnection.Create(Nil);
  Result.CharSet:='WIN1252';
  Result.Dialect:=3;
  Result.LoginPrompt:=False;
  Result.HostName:=Trim(AAccess.HostName);
  Result.Port:=IB_DEFAULT_PORT;
  Result.DatabaseName:=TSetupUtil.ResolveDatabaseName(AAccess.HostName, AAccess.DatabaseName, TDirectoryUtil.GetDataPath);
  Result.UserName:=Trim(AAccess.UserName);
  Result.Password:=AAccess.Password;

  if AAccess.Embedded then
  begin
    Result.HostName:='';
    Result.UserName:=EMBEDDED_USER;
    Result.Password:='';
  end;
end;

procedure TSetupService.RunScript(AConnection: TIBConnection; ATransaction: TSQLTransaction; const AResource: String);
var
  Resource: TResourceStream;
  Script: TSQLScript;
begin
  Resource:=TResourceStream.Create(HInstance, AResource, RT_RCDATA);
  Script:=TSQLScript.Create(Nil);
  try
    Script.DataBase:=AConnection;
    Script.Transaction:=ATransaction;
    Script.UseSetTerm:=True;
    Script.UseCommit:=True;
    Script.CommentsInSQL:=False;
    Script.Script.LoadFromStream(Resource);
    Script.Execute;

    ATransaction.Commit;
  finally
    Script.Free;
    Resource.Free;
  end;
end;

procedure TSetupService.RunUpdate(const AAccess: TDatabaseAccess);
var
  Connection: TIBConnection;
  Transaction: TSQLTransaction;
begin
  Connection:=CreateConnection(AAccess);
  Transaction:=TSQLTransaction.Create(Nil);
  try
    Transaction.DataBase:=Connection;
    Connection.Open;

    RunScript(Connection, Transaction, UPDATE_RESOURCE);
  finally
    Transaction.Free;
    Connection.Free;
  end;
end;

function TSetupService.BackupFile(const AAccess: TDatabaseAccess; const ABefore: TDatabaseReport): String;
var
  Backup: TDatabaseAccess;
  Report: TDatabaseReport;
  FileName: String;
begin
  FileName:=TSetupUtil.ResolveDatabaseName(AAccess.HostName, AAccess.DatabaseName, TDirectoryUtil.GetDataPath);

  Backup:=AAccess;
  Backup.DatabaseName:=TDirectoryUtil.GetDataPath + BACKUP_PATH + ChangeFileExt(ExtractFileName(FileName), '') + BackupSuffix + '.fdb';

  ForceDirectories(ExtractFilePath(Backup.DatabaseName));

  if not CopyFileW(PWideChar(UnicodeString(FileName)), PWideChar(UnicodeString(Backup.DatabaseName)), True) then
  begin
    raise Exception.Create('O banco precisa ser atualizado, mas a cópia de segurança falhou. Nada foi mudado. ' + SysErrorMessage(GetLastError));
  end;

  Report:=CheckDatabase(Backup);

  if (Report.Status <> dsReady) or (Report.Enterprises <> ABefore.Enterprises) or (Report.Notes <> ABefore.Notes) then
  begin
    raise Exception.Create('O banco precisa ser atualizado, mas a cópia de segurança não abriu. Nada foi mudado. ' + Report.Problem);
  end;

  Result:=Backup.DatabaseName;
end;

function TSetupService.BackupOnServer(const AAccess: TDatabaseAccess): String;
var
  Admin: TFBAdmin;
  DatabaseName: String;
begin
  DatabaseName:=TSetupUtil.ResolveDatabaseName(AAccess.HostName, AAccess.DatabaseName, TDirectoryUtil.GetDataPath);

  Admin:=TFBAdmin.Create(Nil);
  try
    try
      if LastDelimiter('\/', DatabaseName) = 0 then
      begin
        raise Exception.Create('O caminho do banco no servidor não é conhecido.');
      end;

      Result:=ChangeFileExt(DatabaseName, '') + BackupSuffix + '.fbk';

      Admin.UseExceptions:=True;
      Admin.Protocol:=IBSPTCPIP;
      Admin.Host:=Trim(AAccess.HostName);
      Admin.Port:=IB_DEFAULT_PORT;
      Admin.User:=Trim(AAccess.UserName);
      Admin.Password:=AAccess.Password;
      Admin.Connect;

      if not Admin.Backup(DatabaseName, Result, [IBBkpVerbose]) or (Pos('committing, and finishing', Admin.Output.Text) = 0) then
      begin
        raise Exception.Create(Trim(Admin.Output.Text));
      end;
    except
      on E:Exception do
      begin
        raise Exception.Create('O banco precisa ser atualizado, mas a cópia de segurança no servidor falhou. Nada foi mudado. ' +
          'Copie o banco e execute nele o arquivo sql\update-database.sql. ' + E.Message);
      end;
    end;
  finally
    Admin.Free;
  end;
end;

procedure TSetupService.ReplaceSecret(const AName, AValue: String);
begin
  if TSecureSettingsUtil.SecretState(AName) = ssUnreadable then
  begin
    TSecureSettingsUtil.KeepSecretCopy(AName);
  end;

  TSecureSettingsUtil.WriteSecret(AName, AValue);
end;

procedure TSetupService.WriteFiscalConfig;
var
  Ini: TIniFile;
begin
  if FileExists(TDirectoryUtil.GetDataPath + FISCAL_FILE) then
  begin
    Exit;
  end;

  Ini:=TIniFile.Create(TDirectoryUtil.GetDataPath + FISCAL_FILE);
  try
    Ini.WriteString('Fiscal', 'Enabled', 'NO');
    Ini.WriteString('Fiscal', 'Environment', TQueryModeUtil.EnvironmentValue(feHomologation));
    Ini.WriteString('Fiscal', 'UF', '');
    Ini.WriteString('Fiscal', 'TimeoutMS', '60000');
    Ini.WriteString('Fiscal', 'PfxFile', '');
  finally
    Ini.Free;
  end;
end;

function TSetupService.Inspect: TSetupState;
var
  Access: TDatabaseAccess;
  Report: TDatabaseReport;
begin
  Result:=Default(TSetupState);
  Result.Login:=TSecureSettingsUtil.SecretState('login');
  Result.DatabaseUser:=TSecureSettingsUtil.SecretState('dbuser');
  Result.DatabasePassword:=TSecureSettingsUtil.SecretState('dbpass');

  Access:=CurrentAccess;
  Result.HasDatabaseName:=Access.DatabaseName <> '';
  Result.Embedded:=Access.Embedded;

  if Result.Embedded then
  begin
    Result.DatabaseUser:=ssReady;
    Result.DatabasePassword:=ssReady;

    Report:=CheckDatabase(Access);
    Result.HasAccessKey:=Report.HasAccessKey;
    Result.HasData:=(Report.Enterprises > 0) or (Report.Notes > 0);

    if Result.HasAccessKey and (Result.Login = ssReady) and not IsLoginPassword(TSecureSettingsUtil.ReadSecret('login')) then
    begin
      Result.Login:=ssMissing;
    end;
  end;

  if not Result.HasDatabaseName or (Result.DatabaseUser <> ssReady) or (Result.DatabasePassword <> ssReady) then
  begin
    Exit;
  end;

  Report:=CheckDatabase(SessionAccess);

  Result.Database:=Report.Status;
  Result.DatabaseProblem:=TSetupUtil.ReportProblem(Report);

  if (Result.Database = dsReady) and (Result.DatabaseProblem <> '') then
  begin
    Result.Database:=dsFailed;
  end;
end;

function TSetupService.CurrentAccess: TDatabaseAccess;
var
  IniFileService: IIniFileService;
begin
  Result:=Default(TDatabaseAccess);

  IniFileService:=TIniFileService.Create(CONNECTION_FILE);

  Result.HostName:=Trim(IniFileService.ReadString('Config', 'HostName', ''));
  Result.DatabaseName:=TSetupUtil.ChooseDatabaseName(
    Result.HostName,
    IniFileService.ReadString('Config', 'DatabaseName', ''),
    TDirectoryUtil.HasEmbeddedFirebird
  );
  Result.Embedded:=TSetupUtil.IsEmbedded(Result.HostName, TDirectoryUtil.HasEmbeddedFirebird);
end;

function TSetupService.StoredAccess: TDatabaseAccess;
begin
  Result:=CurrentAccess;

  if not Result.Embedded then
  begin
    Result.UserName:=TSecureSettingsUtil.ReadSecret('dbuser');
    Result.Password:=TSecureSettingsUtil.ReadSecret('dbpass');
  end;
end;

function TSetupService.CheckDatabase(const AAccess: TDatabaseAccess): TDatabaseReport;
var
  Connection: TIBConnection;
  Transaction: TSQLTransaction;
  Query: TSQLQuery;
begin
  Result:=Default(TDatabaseReport);

  Connection:=CreateConnection(AAccess);
  Transaction:=TSQLTransaction.Create(Nil);
  Query:=TSQLQuery.Create(Nil);
  try
    Transaction.DataBase:=Connection;
    Query.DataBase:=Connection;
    Query.Transaction:=Transaction;

    if TSetupUtil.IsLocalHost(AAccess.HostName) and (ExtractFileDrive(Connection.DatabaseName) <> '') and
      not FileExists(Connection.DatabaseName) then
    begin
      Result.Status:=dsMissing;

      Exit;
    end;

    try
      Connection.Open;

      Result.IsManifestDatabase:=HasTable(Query, 'ENTERPRISE') and HasTable(Query, 'NFE_MANIFEST');

      if Result.IsManifestDatabase then
      begin
        Result.Enterprises:=ReadInteger(Query, 'SELECT COUNT(*) FROM ENTERPRISE');
        Result.Notes:=ReadInteger(Query, 'SELECT COUNT(*) FROM NFE_MANIFEST');
      end;

      if HasTable(Query, 'SCHEMA_VERSION') then
      begin
        Result.Version:=ReadInteger(Query, 'SELECT MAX(VERSION) FROM SCHEMA_VERSION');
      end;

      Result.HasAccessKey:=HasTable(Query, 'ACCESS_KEY') and (ReadInteger(Query, 'SELECT COUNT(*) FROM ACCESS_KEY') > 0);
      Result.Status:=dsReady;

      Transaction.Rollback;
      Connection.Close;
    except
      on E:Exception do
      begin
        Result.Status:=dsFailed;
        Result.Problem:=DatabaseErrorText(E, AAccess);
      end;
    end;
  finally
    Query.Free;
    Transaction.Free;
    Connection.Free;
  end;
end;

procedure TSetupService.CreateDatabase(const AAccess: TDatabaseAccess);
var
  Connection: TIBConnection;
  Transaction: TSQLTransaction;
begin
  Connection:=CreateConnection(AAccess);
  Transaction:=TSQLTransaction.Create(Nil);
  try
    Transaction.DataBase:=Connection;

    if FileExists(Connection.DatabaseName) then
    begin
      raise Exception.Create('O banco já existe.');
    end;

    ForceDirectories(ExtractFilePath(Connection.DatabaseName));

    try
      Connection.CreateDB;
    except
      on E:Exception do
      begin
        raise Exception.Create(DatabaseErrorText(E, AAccess));
      end;
    end;

    try
      Connection.Open;

      RunScript(Connection, Transaction, CREATE_RESOURCE);
    except
      if Transaction.Active then
      begin
        Transaction.Rollback;
      end;

      Connection.Close;
      Connection.DropDB;

      raise;
    end;

    Connection.Close;
  finally
    Transaction.Free;
    Connection.Free;
  end;
end;

function TSetupService.SessionAccess: TDatabaseAccess;
begin
  Result:=StoredAccess;

  if TSecureSettingsUtil.ReadFiscalSession.DatabaseName <> '' then
  begin
    Result.DatabaseName:=TSecureSettingsUtil.ReadFiscalSession.DatabaseName;
  end;
end;

function TSetupService.UpdateDatabase(const AAccess: TDatabaseAccess): String;
var
  Before, After: TDatabaseReport;
begin
  Result:='';

  Before:=CheckDatabase(AAccess);

  if (Before.Status <> dsReady) or not Before.IsManifestDatabase or (Before.Version >= SCHEMA_VERSION) then
  begin
    Exit;
  end;

  if AAccess.Embedded then
  begin
    Result:=BackupFile(AAccess, Before);
  end
  else
  begin
    Result:=BackupOnServer(AAccess);
  end;

  try
    RunUpdate(AAccess);

    After:=CheckDatabase(AAccess);

    if (After.Version <> SCHEMA_VERSION) or (After.Enterprises <> Before.Enterprises) or (After.Notes <> Before.Notes) then
    begin
      raise Exception.Create('O banco não ficou como esperado. ' + After.Problem);
    end;
  except
    on E:Exception do
    begin
      raise Exception.Create('A atualização do banco não terminou. Abra o programa de novo; se o erro continuar, fale com o suporte. ' +
        'Cópia de antes: ' + Result + '. ' + E.Message);
    end;
  end;
end;

procedure TSetupService.Save(const AAccess: TDatabaseAccess; const ALoginPassword: String);
var
  IniFileService: IIniFileService;
begin
  IniFileService:=TIniFileService.Create(CONNECTION_FILE);

  IniFileService.WriteString('Config', 'HostName', Trim(AAccess.HostName));
  IniFileService.WriteString('Config', 'DatabaseName', TSetupUtil.ShortDatabaseName(AAccess.HostName, AAccess.DatabaseName, TDirectoryUtil.GetDataPath));

  if not AAccess.Embedded then
  begin
    ReplaceSecret('dbuser', Trim(AAccess.UserName));
    ReplaceSecret('dbpass', AAccess.Password);
  end;

  WriteFiscalConfig;

  if ALoginPassword <> '' then
  begin
    WriteAccessKey(AAccess, ALoginPassword);
    ReplaceSecret('login', ALoginPassword);
  end;
end;

function TSetupService.IsLoginPassword(const APassword: String): Boolean;
begin
  if CurrentAccess.Embedded and CheckDatabase(CurrentAccess).HasAccessKey then
  begin
    Result:=TPasswordUtil.IsPasswordOf(APassword, ReadAccessKey(CurrentAccess));

    Exit;
  end;

  Result:=(APassword <> '') and (TSecureSettingsUtil.SecretState('login') = ssReady) and (APassword = TSecureSettingsUtil.ReadSecret('login'));
end;

procedure TSetupService.ChangeLoginPassword(const APassword: String);
var
  Previous: String;
begin
  Previous:=TSecureSettingsUtil.ReadSecret('login');

  WriteAccessKey(StoredAccess, APassword);
  try
    TSecureSettingsUtil.WriteSecret('login', APassword);
  except
    WriteAccessKey(StoredAccess, Previous);

    raise;
  end;
end;

end.
