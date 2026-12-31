unit USetupService;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, IBConnection, SQLDB, USetupRules;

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
    function ReadAccessKey(const AAccess: TDatabaseAccess): String;
    procedure WriteAccessKey(const AAccess: TDatabaseAccess; const APassword: String);
    function CreateConnection(const AAccess: TDatabaseAccess): TIBConnection;
    procedure RunScript(AConnection: TIBConnection; ATransaction: TSQLTransaction; const AResource: String);
    procedure RunUpdate(const AAccess: TDatabaseAccess);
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
  LCLType, Windows, IniFiles, SQLScript, UDirectoryUtil, UIniFileService, USecureSettings, UFirebirdConnectionService, UPasswordHash;

const
  FISCAL_FILE = 'fiscal.ini';
  DEFAULT_DATABASE = 'database.fdb';

  CREATE_RESOURCE = 'BANCO_INICIAL';
  UPDATE_RESOURCE = 'BANCO_ATUALIZACAO';

  BACKUP_PATH = 'copias' + PathDelim;

  // Códigos de erro do Firebird.
  ISC_LOGIN = 335544472;
  ISC_IO_ERROR = 335544344;
  ISC_NETWORK_ERROR = 335544721;
  ISC_CONNECT_REJECT = 335544421;

function DatabaseErrorText(E: Exception; const AAccess: TDatabaseAccess): String;
var
  Code: Integer;
begin
  Code:=0;

  if AAccess.Embedded then
  begin
    Exit('Não foi possível abrir o banco. Confira se o programa já está aberto e se há permissão na pasta dos dados. ' + E.Message);
  end;

  if E is EIBDatabaseError then
  begin
    Code:=EIBDatabaseError(E).ErrorCode;
  end;

  case Code of
    ISC_LOGIN: Result:='O usuário ou a senha do banco está incorreto.';
    ISC_NETWORK_ERROR, ISC_CONNECT_REJECT: Result:='O servidor Firebird não respondeu em ' + Trim(AAccess.HostName) +
      '. Confira se ele está instalado e em execução.';
    ISC_IO_ERROR: Result:='O servidor Firebird não conseguiu abrir o banco. Confira o caminho e a permissão da pasta.';
  else
    Result:='Não foi possível abrir o banco. ' + E.Message;
  end;
end;

{ TSetupService }

function TSetupService.CreateConnection(const AAccess: TDatabaseAccess): TIBConnection;
begin
  Result:=TIBConnection.Create(Nil);
  Result.CharSet:='WIN1252';
  Result.Dialect:=3;
  Result.LoginPrompt:=False;
  Result.HostName:=Trim(AAccess.HostName);
  Result.Port:=IB_DEFAULT_PORT;
  Result.DatabaseName:=ResolveDatabaseName(AAccess.HostName, AAccess.DatabaseName, TDirectoryUtil.GetDataPath);
  Result.UserName:=Trim(AAccess.UserName);
  Result.Password:=AAccess.Password;

  if AAccess.Embedded then
  begin
    Result.HostName:='';
    Result.UserName:=EMBEDDED_USER;
    Result.Password:='';
  end;
end;

function TSetupService.CurrentAccess: TDatabaseAccess;
var
  IniFileService: IIniFileService;
begin
  Result:=Default(TDatabaseAccess);

  IniFileService:=TIniFileService.Create(CONNECTION_FILE);

  Result.HostName:=Trim(IniFileService.ReadString('Config', 'HostName', ''));
  Result.DatabaseName:=Trim(IniFileService.ReadString('Config', 'DatabaseName', ''));
  Result.Embedded:=IsEmbedded(Result.HostName, TDirectoryUtil.HasEmbeddedFirebird);

  if Result.Embedded and (Result.DatabaseName = '') then
  begin
    Result.DatabaseName:=DEFAULT_DATABASE;
  end;
end;

function TSetupService.StoredAccess: TDatabaseAccess;
begin
  Result:=CurrentAccess;

  if not Result.Embedded then
  begin
    Result.UserName:=ReadSecret('dbuser');
    Result.Password:=ReadSecret('dbpass');
  end;
end;

function TSetupService.SessionAccess: TDatabaseAccess;
begin
  Result:=StoredAccess;

  if ReadFiscalSession.DatabaseName <> '' then
  begin
    Result.DatabaseName:=ReadFiscalSession.DatabaseName;
  end;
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
    Query.ParamByName('PASSWORD_HASH').AsString:=HashPassword(APassword);
    Query.ExecSQL;

    Transaction.Commit;
  finally
    Query.Free;
    Transaction.Free;
    Connection.Free;
  end;
end;

function TSetupService.Inspect: TSetupState;
var
  Access: TDatabaseAccess;
  Report: TDatabaseReport;
begin
  Result:=Default(TSetupState);
  Result.Login:=SecretState('login');
  Result.DatabaseUser:=SecretState('dbuser');
  Result.DatabasePassword:=SecretState('dbpass');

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

    if Result.HasAccessKey and (Result.Login = ssReady) and not IsLoginPassword(ReadSecret('login')) then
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
  Result.DatabaseProblem:=ReportProblem(Report);

  if (Result.Database = dsReady) and (Result.DatabaseProblem <> '') then
  begin
    Result.Database:=dsFailed;
  end;
end;

function TSetupService.CheckDatabase(const AAccess: TDatabaseAccess): TDatabaseReport;
var
  Connection: TIBConnection;
  Transaction: TSQLTransaction;
  Query: TSQLQuery;

  function ReadInteger(const ASQL: String): Integer;
  begin
    Query.Close;
    Query.SQL.Text:=ASQL;
    Query.Open;

    Result:=0;

    if not Query.EOF then
    begin
      Result:=Query.Fields[0].AsInteger;
    end;

    Query.Close;
  end;

  function HasTable(const AName: String): Boolean;
  begin
    Result:=ReadInteger('SELECT COUNT(*) FROM RDB$RELATIONS WHERE RDB$RELATION_NAME = ''' + AName + '''') > 0;
  end;

begin
  Result:=Default(TDatabaseReport);

  Connection:=CreateConnection(AAccess);
  Transaction:=TSQLTransaction.Create(Nil);
  Query:=TSQLQuery.Create(Nil);
  try
    Transaction.DataBase:=Connection;
    Query.DataBase:=Connection;
    Query.Transaction:=Transaction;

    if IsLocalHost(AAccess.HostName) and (ExtractFileDrive(Connection.DatabaseName) <> '') and
      not FileExists(Connection.DatabaseName) then
    begin
      Result.Status:=dsMissing;

      Exit;
    end;

    try
      Connection.Open;

      Result.IsManifestDatabase:=HasTable('ENTERPRISE') and HasTable('NFE_MANIFEST');

      if Result.IsManifestDatabase then
      begin
        Result.Enterprises:=ReadInteger('SELECT COUNT(*) FROM ENTERPRISE');
        Result.Notes:=ReadInteger('SELECT COUNT(*) FROM NFE_MANIFEST');
      end;

      if HasTable('SCHEMA_VERSION') then
      begin
        Result.Version:=ReadInteger('SELECT MAX(VERSION) FROM SCHEMA_VERSION');
      end;

      Result.HasAccessKey:=HasTable('ACCESS_KEY') and (ReadInteger('SELECT COUNT(*) FROM ACCESS_KEY') > 0);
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

function TSetupService.UpdateDatabase(const AAccess: TDatabaseAccess): String;
var
  Before, After: TDatabaseReport;
  Backup: TDatabaseAccess;
  FileName: String;
begin
  Result:='';

  Before:=CheckDatabase(AAccess);

  if (Before.Status <> dsReady) or not Before.IsManifestDatabase or (Before.Version >= SCHEMA_VERSION) then
  begin
    Exit;
  end;

  if not AAccess.Embedded then
  begin
    raise Exception.Create('Este banco ainda tem a estrutura antiga. Copie o banco e execute nele o arquivo sql\atualizar-banco.sql. ' +
      'Nada foi mudado.');
  end;

  FileName:=ResolveDatabaseName(AAccess.HostName, AAccess.DatabaseName, TDirectoryUtil.GetDataPath);

  Backup:=AAccess;
  Backup.DatabaseName:=TDirectoryUtil.GetDataPath + BACKUP_PATH + ChangeFileExt(ExtractFileName(FileName), '') +
    FormatDateTime('"-antes-da-versao-' + IntToStr(SCHEMA_VERSION) + '-"yyyymmdd"-"hhnnss', Now) + '.fdb';

  ForceDirectories(ExtractFilePath(Backup.DatabaseName));

  if not CopyFileW(PWideChar(UnicodeString(FileName)), PWideChar(UnicodeString(Backup.DatabaseName)), True) then
  begin
    raise Exception.Create('O banco precisa ser atualizado, mas a cópia de segurança falhou. Nada foi mudado. ' + SysErrorMessage(GetLastError));
  end;

  After:=CheckDatabase(Backup);

  if (After.Status <> dsReady) or (After.Enterprises <> Before.Enterprises) or (After.Notes <> Before.Notes) then
  begin
    raise Exception.Create('O banco precisa ser atualizado, mas a cópia de segurança não abriu. Nada foi mudado. ' + After.Problem);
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
        'Cópia de antes: ' + Backup.DatabaseName + '. ' + E.Message);
    end;
  end;

  Result:=Backup.DatabaseName;
end;

procedure TSetupService.ReplaceSecret(const AName, AValue: String);
begin
  if SecretState(AName) = ssUnreadable then
  begin
    KeepSecretCopy(AName);
  end;

  WriteSecret(AName, AValue);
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
    Ini.WriteString('Fiscal', 'Habilitado', 'NAO');
    Ini.WriteString('Fiscal', 'Ambiente', 'homologacao');
    Ini.WriteString('Fiscal', 'UF', '');
    Ini.WriteString('Fiscal', 'TimeoutMS', '60000');
    Ini.WriteString('Fiscal', 'ArquivoPFX', '');
  finally
    Ini.Free;
  end;
end;

procedure TSetupService.Save(const AAccess: TDatabaseAccess; const ALoginPassword: String);
var
  IniFileService: IIniFileService;
begin
  IniFileService:=TIniFileService.Create(CONNECTION_FILE);

  IniFileService.WriteString('Config', 'HostName', Trim(AAccess.HostName));
  IniFileService.WriteString('Config', 'DatabaseName', ShortDatabaseName(AAccess.HostName, AAccess.DatabaseName, TDirectoryUtil.GetDataPath));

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
    Exit(IsPasswordOf(APassword, ReadAccessKey(CurrentAccess)));
  end;

  Result:=(APassword <> '') and (SecretState('login') = ssReady) and (APassword = ReadSecret('login'));
end;

procedure TSetupService.ChangeLoginPassword(const APassword: String);
var
  Previous: String;
begin
  Previous:=ReadSecret('login');

  WriteAccessKey(StoredAccess, APassword);
  try
    WriteSecret('login', APassword);
  except
    WriteAccessKey(StoredAccess, Previous);

    raise;
  end;
end;

end.
