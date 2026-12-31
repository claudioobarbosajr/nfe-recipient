unit USetupRules;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

const
  SCHEMA_VERSION = 3;

  MIN_PASSWORD_LENGTH = 6;

type

  TSecretState = (ssMissing, ssUnreadable, ssReady);

  TDatabaseStatus = (dsNotChecked, dsReady, dsMissing, dsFailed);

  TSetupState = record
    Embedded: Boolean;
    HasAccessKey: Boolean;
    HasData: Boolean;
    Login: TSecretState;
    DatabaseUser: TSecretState;
    DatabasePassword: TSecretState;
    HasDatabaseName: Boolean;
    Database: TDatabaseStatus;
    DatabaseProblem: String;
  end;

  TDatabaseReport = record
    Status: TDatabaseStatus;
    IsManifestDatabase: Boolean;
    Version: Integer;
    Enterprises: Integer;
    Notes: Integer;
    HasAccessKey: Boolean;
    Problem: String;
  end;

  TDatabaseAccess = record
    Embedded: Boolean;
    HostName: String;
    DatabaseName: String;
    UserName: String;
    Password: String;
  end;

function CanStart(const AState: TSetupState): Boolean;

function NeedsCurrentPassword(const AState: TSetupState; AEmbedded: Boolean): Boolean;

function EmbeddedProblem(const AState: TSetupState): String;

function IsEmbedded(const AHostName: String; AHasEngine: Boolean): Boolean;

function SetupReason(const AState: TSetupState): String;

function NewPasswordProblem(const APassword, AConfirmation: String): String;
function AccessProblem(const AAccess: TDatabaseAccess): String;
function ReportProblem(const AReport: TDatabaseReport): String;
function ReportText(const AReport: TDatabaseReport): String;

function IsLocalHost(const AHostName: String): Boolean;

function ResolveDatabaseName(const AHostName, ADatabaseName, ADataPath: String): String;
function ShortDatabaseName(const AHostName, ADatabaseName, ADataPath: String): String;

function ChooseDataPath(const AAppPath, ACommonPath: String; AHasLocalConfig: Boolean): String;

implementation

function CanStart(const AState: TSetupState): Boolean;
begin
  Result:=(AState.Login = ssReady) and
    (AState.DatabaseUser = ssReady) and
    (AState.DatabasePassword = ssReady) and
    AState.HasDatabaseName and
    (AState.Database = dsReady);
end;

function NeedsCurrentPassword(const AState: TSetupState; AEmbedded: Boolean): Boolean;
begin
  Result:=(AState.Login = ssReady) or (AEmbedded and AState.HasAccessKey);
end;

function EmbeddedProblem(const AState: TSetupState): String;
begin
  Result:='';

  if (AState.Login <> ssReady) and AState.HasData and not AState.HasAccessKey then
  begin
    Result:='Este banco já tem dados, mas não tem a senha de entrada registrada. Fale com o suporte.';
  end;
end;

function IsEmbedded(const AHostName: String; AHasEngine: Boolean): Boolean;
begin
  Result:=AHasEngine and (Trim(AHostName) = '');
end;

function SetupReason(const AState: TSetupState): String;
begin
  if AState.Embedded and AState.HasAccessKey and (AState.Login <> ssReady) then
  begin
    Exit('Este usuário do Windows ainda não tem a senha guardada. Digite a senha de entrada que já era usada com este banco.');
  end;

  if ssUnreadable in [AState.Login, AState.DatabaseUser, AState.DatabasePassword] then
  begin
    Exit('As senhas guardadas foram criadas por outro usuário do Windows ou em outro computador. ' +
      'Feche e entre com aquele usuário, ou configure de novo aqui.');
  end;

  if AState.Embedded and (AState.Login = ssMissing) then
  begin
    Exit('Crie a senha de entrada do programa.');
  end;

  if (AState.Login = ssMissing) and (AState.DatabaseUser = ssMissing) and (AState.DatabasePassword = ssMissing) and
    not AState.HasDatabaseName then
  begin
    Exit('Crie a senha de entrada e informe o acesso ao banco de dados.');
  end;

  if (AState.Login = ssMissing) or (AState.DatabaseUser = ssMissing) or (AState.DatabasePassword = ssMissing) then
  begin
    Exit('Falta uma senha guardada. Para continuar, informe o usuário e a senha do banco.');
  end;

  if not AState.HasDatabaseName then
  begin
    Exit('Falta indicar o banco de dados.');
  end;

  if AState.Database = dsMissing then
  begin
    Exit('O banco de dados não foi encontrado. Confira o caminho antes de criar um banco novo.');
  end;

  Result:=AState.DatabaseProblem;
end;

function NewPasswordProblem(const APassword, AConfirmation: String): String;
begin
  Result:='';

  if Trim(APassword) = '' then
  begin
    Exit('Digite a nova senha de entrada.');
  end;

  if Trim(APassword) <> APassword then
  begin
    Exit('A senha não pode começar nem terminar com espaço.');
  end;

  if Length(APassword) < MIN_PASSWORD_LENGTH then
  begin
    Exit(Format('A senha de entrada precisa de pelo menos %d caracteres.', [MIN_PASSWORD_LENGTH]));
  end;

  if APassword <> AConfirmation then
  begin
    Exit('As duas senhas de entrada são diferentes.');
  end;
end;

function AccessProblem(const AAccess: TDatabaseAccess): String;
begin
  Result:='';

  if AAccess.Embedded then
  begin
    Exit;
  end;

  if Trim(AAccess.HostName) = '' then
  begin
    Exit('Informe o servidor. Neste computador, use localhost.');
  end;

  if Trim(AAccess.DatabaseName) = '' then
  begin
    Exit('Informe o banco de dados.');
  end;

  if (Trim(AAccess.UserName) = '') or (AAccess.Password = '') then
  begin
    Exit('Digite o usuário e a senha do banco.');
  end;
end;

function ReportProblem(const AReport: TDatabaseReport): String;
begin
  Result:='';

  if AReport.Status in [dsNotChecked, dsFailed] then
  begin
    Exit(AReport.Problem);
  end;

  if AReport.Status = dsMissing then
  begin
    Exit;
  end;

  if not AReport.IsManifestDatabase then
  begin
    Exit('Este banco não é do ManifestoNFe. Nada foi mudado nele.');
  end;

  if AReport.Version > SCHEMA_VERSION then
  begin
    Exit('Este banco é de uma versão mais nova do programa. Atualize o programa.');
  end;
end;

function ReportText(const AReport: TDatabaseReport): String;
begin
  Result:=ReportProblem(AReport);

  if Result <> '' then
  begin
    Exit;
  end;

  if AReport.Status = dsMissing then
  begin
    Exit('O banco ainda não existe. Ele será criado vazio ao salvar.');
  end;

  Result:=Format('Conexão feita. Empresas: %d. Notas: %d.', [AReport.Enterprises, AReport.Notes]);
end;

function IsLocalHost(const AHostName: String): Boolean;
begin
  Result:=(Trim(AHostName) = '') or SameText(Trim(AHostName), 'localhost') or (Trim(AHostName) = '127.0.0.1');
end;

function IsRelativeFile(const AHostName, ADatabaseName: String): Boolean;
begin
  Result:=IsLocalHost(AHostName) and
    (Pos(':', ADatabaseName) = 0) and
    (Copy(ADatabaseName, 1, 1) <> '\') and
    (Copy(ADatabaseName, 1, 1) <> '/') and
    (ExtractFileExt(ADatabaseName) <> '');
end;

function ResolveDatabaseName(const AHostName, ADatabaseName, ADataPath: String): String;
begin
  Result:=Trim(ADatabaseName);

  if IsRelativeFile(AHostName, Result) then
  begin
    Result:=IncludeTrailingPathDelimiter(ADataPath) + Result;
  end;
end;

function ShortDatabaseName(const AHostName, ADatabaseName, ADataPath: String): String;
var
  Path: String;
begin
  Result:=Trim(ADatabaseName);
  Path:=IncludeTrailingPathDelimiter(ADataPath);

  if IsLocalHost(AHostName) and SameText(Copy(Result, 1, Length(Path)), Path) then
  begin
    Result:=Copy(Result, Length(Path) + 1, MaxInt);
  end;
end;

function ChooseDataPath(const AAppPath, ACommonPath: String; AHasLocalConfig: Boolean): String;
begin
  if AHasLocalConfig then
  begin
    Exit(AAppPath);
  end;

  Result:=IncludeTrailingPathDelimiter(ACommonPath) + 'ManifestoNFe' + PathDelim;
end;

end.
