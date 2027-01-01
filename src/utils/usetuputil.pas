unit USetupUtil;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

const
  SCHEMA_VERSION = 4;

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

  { TSetupUtil }

  TSetupUtil = class
  private
    class function IsRelativeFile(const AHostName, ADatabaseName: String): Boolean;
  public
    class function CanStart(const AState: TSetupState): Boolean;

    class function NeedsCurrentPassword(const AState: TSetupState; AEmbedded: Boolean): Boolean;

    class function EmbeddedProblem(const AState: TSetupState): String;

    class function IsEmbedded(const AHostName: String; AHasEngine: Boolean): Boolean;

    class function ChooseDatabaseName(const AHostName, ADatabaseName: String; AHasEngine: Boolean): String;

    class function SetupReason(const AState: TSetupState): String;

    class function NewPasswordProblem(const APassword, AConfirmation: String): String;
    class function AccessProblem(const AAccess: TDatabaseAccess): String;
    class function ReportProblem(const AReport: TDatabaseReport): String;
    class function ReportText(const AReport: TDatabaseReport): String;

    class function IsLocalHost(const AHostName: String): Boolean;

    class function ResolveDatabaseName(const AHostName, ADatabaseName, ADataPath: String): String;
    class function ShortDatabaseName(const AHostName, ADatabaseName, ADataPath: String): String;

    class function ChooseDataPath(const AAppPath, ACommonPath: String; AHasLocalConfig: Boolean): String;
  end;

implementation

uses
  UDirectoryUtil;

{ TSetupUtil }

class function TSetupUtil.IsRelativeFile(const AHostName, ADatabaseName: String): Boolean;
begin
  Result:=IsLocalHost(AHostName) and
    (Pos(':', ADatabaseName) = 0) and
    (Copy(ADatabaseName, 1, 1) <> '\') and
    (Copy(ADatabaseName, 1, 1) <> '/') and
    (ExtractFileExt(ADatabaseName) <> '');
end;

class function TSetupUtil.CanStart(const AState: TSetupState): Boolean;
begin
  Result:=(AState.Login = ssReady) and
    (AState.DatabaseUser = ssReady) and
    (AState.DatabasePassword = ssReady) and
    AState.HasDatabaseName and
    (AState.Database = dsReady);
end;

class function TSetupUtil.NeedsCurrentPassword(const AState: TSetupState; AEmbedded: Boolean): Boolean;
begin
  Result:=(AState.Login = ssReady) or (AEmbedded and AState.HasAccessKey);
end;

class function TSetupUtil.EmbeddedProblem(const AState: TSetupState): String;
begin
  Result:='';

  if (AState.Login <> ssReady) and AState.HasData and not AState.HasAccessKey then
  begin
    Result:='Este banco já tem dados, mas não tem a senha de entrada registrada. Fale com o suporte.';
  end;
end;

class function TSetupUtil.IsEmbedded(const AHostName: String; AHasEngine: Boolean): Boolean;
begin
  Result:=AHasEngine and (Trim(AHostName) = '');
end;

class function TSetupUtil.ChooseDatabaseName(const AHostName, ADatabaseName: String; AHasEngine: Boolean): String;
begin
  Result:=Trim(ADatabaseName);

  if (Result = '') and IsEmbedded(AHostName, AHasEngine) then
  begin
    Result:=DEFAULT_DATABASE;
  end;
end;

class function TSetupUtil.SetupReason(const AState: TSetupState): String;
begin
  if AState.Embedded and AState.HasAccessKey and (AState.Login <> ssReady) then
  begin
    Result:='Este usuário do Windows ainda não tem a senha guardada. Digite a senha de entrada que já era usada com este banco.';

    Exit;
  end;

  if ssUnreadable in [AState.Login, AState.DatabaseUser, AState.DatabasePassword] then
  begin
    Result:='As senhas guardadas foram criadas por outro usuário do Windows ou em outro computador. ' +
      'Feche e entre com aquele usuário, ou configure de novo aqui.';

    Exit;
  end;

  if AState.Embedded and (AState.Login = ssMissing) then
  begin
    Result:='Crie a senha de entrada do programa.';

    Exit;
  end;

  if (AState.Login = ssMissing) and (AState.DatabaseUser = ssMissing) and (AState.DatabasePassword = ssMissing) and
    not AState.HasDatabaseName then
  begin
    Result:='Crie a senha de entrada e informe o acesso ao banco de dados.';

    Exit;
  end;

  if (AState.Login = ssMissing) or (AState.DatabaseUser = ssMissing) or (AState.DatabasePassword = ssMissing) then
  begin
    Result:='Falta uma senha guardada. Para continuar, informe o usuário e a senha do banco.';

    Exit;
  end;

  if not AState.HasDatabaseName then
  begin
    Result:='Falta indicar o banco de dados.';

    Exit;
  end;

  if AState.Database = dsMissing then
  begin
    Result:='O banco de dados não foi encontrado. Confira o caminho antes de criar um banco novo.';

    Exit;
  end;

  Result:=AState.DatabaseProblem;
end;

class function TSetupUtil.NewPasswordProblem(const APassword, AConfirmation: String): String;
begin
  Result:='';

  if Trim(APassword) = '' then
  begin
    Result:='Digite a nova senha de entrada.';

    Exit;
  end;

  if Trim(APassword) <> APassword then
  begin
    Result:='A senha não pode começar nem terminar com espaço.';

    Exit;
  end;

  if Length(APassword) < MIN_PASSWORD_LENGTH then
  begin
    Result:=Format('A senha de entrada precisa de pelo menos %d caracteres.', [MIN_PASSWORD_LENGTH]);

    Exit;
  end;

  if APassword <> AConfirmation then
  begin
    Result:='As duas senhas de entrada são diferentes.';

    Exit;
  end;
end;

class function TSetupUtil.AccessProblem(const AAccess: TDatabaseAccess): String;
begin
  Result:='';

  if AAccess.Embedded then
  begin
    Exit;
  end;

  if Trim(AAccess.HostName) = '' then
  begin
    Result:='Informe o servidor. Neste computador, use localhost.';

    Exit;
  end;

  if Trim(AAccess.DatabaseName) = '' then
  begin
    Result:='Informe o banco de dados.';

    Exit;
  end;

  if (Trim(AAccess.UserName) = '') or (AAccess.Password = '') then
  begin
    Result:='Digite o usuário e a senha do banco.';

    Exit;
  end;
end;

class function TSetupUtil.ReportProblem(const AReport: TDatabaseReport): String;
begin
  Result:='';

  if AReport.Status in [dsNotChecked, dsFailed] then
  begin
    Result:=AReport.Problem;

    Exit;
  end;

  if AReport.Status = dsMissing then
  begin
    Exit;
  end;

  if not AReport.IsManifestDatabase then
  begin
    Result:='Este banco não é do ManifestoNFe. Nada foi mudado nele.';

    Exit;
  end;

  if AReport.Version > SCHEMA_VERSION then
  begin
    Result:='Este banco é de uma versão mais nova do programa. Atualize o programa.';

    Exit;
  end;
end;

class function TSetupUtil.ReportText(const AReport: TDatabaseReport): String;
begin
  Result:=ReportProblem(AReport);

  if Result <> '' then
  begin
    Exit;
  end;

  if AReport.Status = dsMissing then
  begin
    Result:='O banco ainda não existe. Ele será criado vazio ao salvar.';

    Exit;
  end;

  Result:=Format('Conexão feita. Empresas: %d. Notas: %d.', [AReport.Enterprises, AReport.Notes]);
end;

class function TSetupUtil.IsLocalHost(const AHostName: String): Boolean;
begin
  Result:=(Trim(AHostName) = '') or SameText(Trim(AHostName), 'localhost') or (Trim(AHostName) = '127.0.0.1');
end;

class function TSetupUtil.ResolveDatabaseName(const AHostName, ADatabaseName, ADataPath: String): String;
begin
  Result:=Trim(ADatabaseName);

  if IsRelativeFile(AHostName, Result) then
  begin
    Result:=IncludeTrailingPathDelimiter(ADataPath) + Result;
  end;
end;

class function TSetupUtil.ShortDatabaseName(const AHostName, ADatabaseName, ADataPath: String): String;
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

class function TSetupUtil.ChooseDataPath(const AAppPath, ACommonPath: String; AHasLocalConfig: Boolean): String;
begin
  if AHasLocalConfig then
  begin
    Result:=AAppPath;

    Exit;
  end;

  Result:=IncludeTrailingPathDelimiter(ACommonPath) + 'NFeRecipient' + PathDelim;
end;

end.
