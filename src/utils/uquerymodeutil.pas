unit UQueryModeUtil;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, UFiscalUtil;

const
  PRODUCTION_WARNING = 'O programa passará a consultar as notas reais e a registrar na SEFAZ, automaticamente, a Ciência da ' +
    'Operação em nome da empresa. Esse registro tem valor fiscal.';

type

  TRegisteredEnterprises = record
    HasRegistration: Boolean;
    Total: Integer;
    Active: Integer;
    Ready: Integer;
    CertificateProblem: String;
  end;

  { TQueryModeUtil }

  TQueryModeUtil = class
  public
    class function SetIniValue(const AText, ASection, AKey, AValue: String): String;

    class function EnvironmentValue(AEnvironment: TFiscalEnvironment): String;

    class function ModeName(AEnvironment: TFiscalEnvironment): String;
    class function ModeNote(AEnvironment: TFiscalEnvironment): String;
    class function CurrentModeText(const ASession: TFiscalSession; const ACurrent: TFiscalConfig): String;

    class function EnterprisesProblem(const AEnterprises: TRegisteredEnterprises; AIsOpen: Boolean): String;

    class function IsSameMode(const ASession: TFiscalSession; const ACurrent: TFiscalConfig; ASelected: TFiscalEnvironment): Boolean;

    class function SavedText(const ASession: TFiscalSession; const ACurrent: TFiscalConfig): String;
  end;

implementation

{ TQueryModeUtil }

class function TQueryModeUtil.SetIniValue(const AText, ASection, AKey, AValue: String): String;
var
  EOL, Line: String;
  First, Last, Separator, InsertAt: Integer;
  InSection: Boolean;
begin
  EOL:=#13#10;

  if (Pos(#10, AText) > 0) and (Pos(#13#10, AText) = 0) then
  begin
    EOL:=#10;
  end;

  InSection:=False;
  InsertAt:=0;
  First:=1;

  while First <= Length(AText) do
  begin
    Last:=First;

    while (Last <= Length(AText)) and not (AText[Last] in [#13, #10]) do
    begin
      Inc(Last);
    end;

    Line:=Copy(AText, First, Last - First);

    if Copy(Trim(Line), 1, 1) = '[' then
    begin
      if InSection then
      begin
        Break;
      end;

      InSection:=SameText(Trim(Line), '[' + ASection + ']');

      if InSection then
      begin
        InsertAt:=Last;
      end;
    end
    else if InSection and (Copy(Trim(Line), 1, 1) <> ';') then
    begin
      Separator:=Pos('=', Line);

      if (Separator > 0) and SameText(Trim(Copy(Line, 1, Separator - 1)), AKey) then
      begin
        Result:=Copy(AText, 1, First + Separator - 1) + AValue + Copy(AText, Last, MaxInt);

        Exit;
      end;
    end;

    First:=Last + 1;
  end;

  if InsertAt > 0 then
  begin
    Result:=Copy(AText, 1, InsertAt - 1) + EOL + AKey + '=' + AValue + Copy(AText, InsertAt, MaxInt);

    Exit;
  end;

  Result:=AText;

  if (Result <> '') and not (Result[Length(Result)] in [#13, #10]) then
  begin
    Result:=Result + EOL;
  end;

  Result:=Result + '[' + ASection + ']' + EOL + AKey + '=' + AValue + EOL;
end;

class function TQueryModeUtil.EnvironmentValue(AEnvironment: TFiscalEnvironment): String;
begin
  case AEnvironment of
    feHomologation: Result:='homologation';
    feProduction: Result:='production';
  else
    Result:='';
  end;
end;

class function TQueryModeUtil.ModeName(AEnvironment: TFiscalEnvironment): String;
begin
  case AEnvironment of
    feHomologation: Result:='Homologação (testes)';
    feProduction: Result:='Produção';
  else
    Result:='Desligada';
  end;
end;

class function TQueryModeUtil.ModeNote(AEnvironment: TFiscalEnvironment): String;
begin
  case AEnvironment of
    feHomologation: Result:='Consulta o ambiente de testes da SEFAZ, sem valor fiscal. Usa outro banco: as notas de produção não ' +
      'aparecem. Na primeira vez, as empresas ativas são copiadas; depois, o cadastro de cada ambiente é separado.';
    feProduction: Result:='Consulta as notas reais da empresa e registra a Ciência da Operação automaticamente, com valor fiscal. ' +
      'Usa o cadastro de empresas de produção.';
  else
    Result:='O programa não acessa a SEFAZ. As notas já recebidas continuam na lista.';
  end;
end;

class function TQueryModeUtil.CurrentModeText(const ASession: TFiscalSession; const ACurrent: TFiscalConfig): String;
begin
  Result:='Situação atual: ' + ModeName(ACurrent.Environment) + '.';

  if (ACurrent.Environment <> feDisabled) and (TFiscalUtil.QueryProblem(ASession, ACurrent) <> '') then
  begin
    Result:=Result + ' Bloqueada até o programa ser reaberto.';

    if (ACurrent.Environment = ASession.Environment) and (ASession.Problem <> '') then
    begin
      Result:='Situação atual: ' + ModeName(ACurrent.Environment) + ', bloqueada. ' + ASession.Problem;
    end;
  end;
end;

class function TQueryModeUtil.EnterprisesProblem(const AEnterprises: TRegisteredEnterprises; AIsOpen: Boolean): String;
begin
  Result:='';

  if AEnterprises.Ready > 0 then
  begin
    Exit;
  end;

  if not AEnterprises.HasRegistration then
  begin
    Result:='O banco ainda não tem o cadastro de empresas.';

    Exit;
  end;

  if AEnterprises.Active = 0 then
  begin
    Result:='Não há empresa ativa.';
  end
  else
  begin
    Result:='Não há empresa ativa com certificado válido. ' + AEnterprises.CertificateProblem;
  end;

  if AIsOpen then
  begin
    Result:=Result + ' Confira em Menu, Empresas.';

    Exit;
  end;

  Result:=Result + ' O cadastro de produção é separado: desligue a consulta, feche e abra o programa e confira em Menu, Empresas.';
end;

class function TQueryModeUtil.IsSameMode(const ASession: TFiscalSession; const ACurrent: TFiscalConfig; ASelected: TFiscalEnvironment): Boolean;
begin
  Result:=ACurrent.Environment = ASelected;

  if Result and (ASelected <> feDisabled) then
  begin
    Result:=ASession.Problem = '';
  end;
end;

class function TQueryModeUtil.SavedText(const ASession: TFiscalSession; const ACurrent: TFiscalConfig): String;
begin
  if ACurrent.Environment = feDisabled then
  begin
    Result:='A consulta à SEFAZ está desligada.';

    if ASession.Environment = feHomologation then
    begin
      Result:=Result + ' A lista ainda mostra o banco de testes. Feche e abra o programa para voltar às notas de produção.';
    end;

    Exit;
  end;

  if TFiscalUtil.QueryProblem(ASession, ACurrent) = '' then
  begin
    Result:='A consulta à SEFAZ está ligada em ' + ModeName(ACurrent.Environment) + '.';

    Exit;
  end;

  Result:='Feche e abra o programa para usar o ambiente ' + ModeName(ACurrent.Environment) +
    '. Até lá, a consulta fica bloqueada e a lista não muda.';
end;

end.
