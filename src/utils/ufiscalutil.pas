unit UFiscalUtil;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

const
  DEFAULT_UF = 'SP';
  DEFAULT_TIMEOUT_MS = 60000;

  UF_LIST = 'AC|AL|AP|AM|BA|CE|DF|ES|GO|MA|MT|MS|MG|PA|PB|PR|PE|PI|RJ|RN|RS|RO|RR|SC|SP|SE|TO';

type
  TFiscalEnvironment = (feDisabled, feHomologation, feProduction);

  TFiscalValues = record
    FileFound: Boolean;
    Enabled: String;
    Environment: String;
    UF: String;
    TimeoutMS: String;
    PfxPath: String;
  end;

  TFiscalConfig = record
    Environment: TFiscalEnvironment;
    UF: String;
    TimeoutMS: Integer;
    PfxPath: String;
    Problem: String;
  end;

  TFiscalSession = record
    Environment: TFiscalEnvironment;
    DatabaseName: String;
    Problem: String;
  end;

  TDatabaseCheck = record
    ProductionFound: Boolean;
    HomologationFound: Boolean;
    SameFile: Boolean;
  end;

  { TFiscalUtil }

  TFiscalUtil = class
  private
    class function DisabledConfig(const AProblem: String): TFiscalConfig;
  public
    class function IsValidUF(const AUF: String): Boolean;

    class function ParseFiscalConfig(const AValues: TFiscalValues): TFiscalConfig;

    class function PlanSession(const AConfig: TFiscalConfig; const AProductionDB, AHomologationDB: String; const ACheck: TDatabaseCheck): TFiscalSession;

    class function QueryProblem(const ASession: TFiscalSession; const ACurrent: TFiscalConfig): String;

    class function EnvironmentName(AEnvironment: TFiscalEnvironment): String;
    class function EnvironmentStatus(const ASession: TFiscalSession; const ACurrent: TFiscalConfig): String;
  end;

implementation

{ TFiscalUtil }

class function TFiscalUtil.DisabledConfig(const AProblem: String): TFiscalConfig;
begin
  Result:=Default(TFiscalConfig);
  Result.Environment:=feDisabled;
  Result.Problem:=AProblem;
end;

class function TFiscalUtil.IsValidUF(const AUF: String): Boolean;
begin
  Result:=(Length(AUF) = 2) and
    (Pos('|' + AUF + '|', '|' + UF_LIST + '|') > 0);
end;

class function TFiscalUtil.ParseFiscalConfig(const AValues: TFiscalValues): TFiscalConfig;
var
  Environment: TFiscalEnvironment;
begin
  if not AValues.FileFound then
  begin
    Result:=DisabledConfig('O arquivo fiscal.ini não foi encontrado.');

    Exit;
  end;

  if not SameText(Trim(AValues.Enabled), 'YES') then
  begin
    Result:=DisabledConfig('A consulta à SEFAZ está desligada. Para ligar, use Menu, Consulta à SEFAZ.');

    Exit;
  end;

  if SameText(Trim(AValues.Environment), 'homologation') then
  begin
    Environment:=feHomologation;
  end
  else if SameText(Trim(AValues.Environment), 'production') then
  begin
    Environment:=feProduction;
  end
  else
  begin
    Result:=DisabledConfig('Environment inválido no fiscal.ini. Use homologation ou production.');

    Exit;
  end;

  Result:=Default(TFiscalConfig);
  Result.UF:=UpperCase(Trim(AValues.UF));
  Result.PfxPath:=Trim(AValues.PfxPath);
  Result.TimeoutMS:=DEFAULT_TIMEOUT_MS;

  if Result.UF = '' then
  begin
    Result.UF:=DEFAULT_UF;
  end;

  if not IsValidUF(Result.UF) then
  begin
    Result:=DisabledConfig('UF inválida no fiscal.ini.');

    Exit;
  end;

  if Trim(AValues.TimeoutMS) <> '' then
  begin
    Result.TimeoutMS:=StrToIntDef(Trim(AValues.TimeoutMS), 0);
  end;

  if (Result.TimeoutMS < 1000) or (Result.TimeoutMS > 300000) then
  begin
    Result:=DisabledConfig('TimeoutMS inválido no fiscal.ini. Use de 1000 a 300000.');

    Exit;
  end;

  Result.Environment:=Environment;
end;

class function TFiscalUtil.PlanSession(const AConfig: TFiscalConfig; const AProductionDB, AHomologationDB: String; const ACheck: TDatabaseCheck): TFiscalSession;
begin
  Result:=Default(TFiscalSession);
  Result.Environment:=AConfig.Environment;

  Result.DatabaseName:=AProductionDB;

  if AConfig.Environment <> feHomologation then
  begin
    Exit;
  end;

  if Trim(AHomologationDB) = '' then
  begin
    Result.Problem:='Falta DatabaseNameHomologation no firebirdconnection.ini.';
  end
  else if not ACheck.HomologationFound then
  begin
    Result.Problem:='O banco de homologação não foi encontrado neste computador.';
  end
  else if not ACheck.ProductionFound then
  begin
    Result.Problem:='Não foi possível comparar o banco de homologação com o de produção.';
  end
  else if ACheck.SameFile then
  begin
    Result.Problem:='O banco de homologação é o mesmo de produção.';
  end
  else
  begin
    Result.DatabaseName:=AHomologationDB;
  end;
end;

class function TFiscalUtil.QueryProblem(const ASession: TFiscalSession; const ACurrent: TFiscalConfig): String;
begin
  if ACurrent.Environment = feDisabled then
  begin
    Result:=ACurrent.Problem;

    Exit;
  end;

  if ACurrent.Environment <> ASession.Environment then
  begin
    Result:='O ambiente da consulta mudou. Feche e abra o programa.';

    Exit;
  end;

  Result:=ASession.Problem;

  if Result <> '' then
  begin
    Result:=Result + ' Corrija, feche e abra o programa.';
  end;
end;

class function TFiscalUtil.EnvironmentName(AEnvironment: TFiscalEnvironment): String;
begin
  case AEnvironment of
    feHomologation: Result:='HOMOLOGAÇÃO';
    feProduction: Result:='PRODUÇÃO';
  else
    Result:='DESATIVADO';
  end;
end;

class function TFiscalUtil.EnvironmentStatus(const ASession: TFiscalSession; const ACurrent: TFiscalConfig): String;
begin
  Result:=EnvironmentName(ACurrent.Environment);

  if ACurrent.Environment = feDisabled then
  begin
    if (ASession.Environment = feHomologation) and (ASession.Problem = '') then
    begin
      Result:=Result + ' (HOMOLOGAÇÃO)';
    end;
  end
  else if ACurrent.Environment <> ASession.Environment then
  begin
    Result:=Result + ' - REABRA O PROGRAMA';
  end
  else if QueryProblem(ASession, ACurrent) <> '' then
  begin
    Result:=Result + ' - BLOQUEADO';
  end;
end;

end.
