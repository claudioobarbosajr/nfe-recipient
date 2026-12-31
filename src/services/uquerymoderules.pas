unit UQueryModeRules;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, UFiscalRules;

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

function SetIniValue(const AText, ASection, AKey, AValue: String): String;

function EnvironmentValue(AEnvironment: TFiscalEnvironment): String;

function ModeName(AEnvironment: TFiscalEnvironment): String;
function ModeNote(AEnvironment: TFiscalEnvironment): String;
function CurrentModeText(const ASession: TFiscalSession; const ACurrent: TFiscalConfig): String;

function EnterprisesProblem(const AEnterprises: TRegisteredEnterprises; AIsOpen: Boolean): String;

function IsSameMode(const ASession: TFiscalSession; const ACurrent: TFiscalConfig; ASelected: TFiscalEnvironment): Boolean;

function SavedText(const ASession: TFiscalSession; const ACurrent: TFiscalConfig): String;

implementation

function SetIniValue(const AText, ASection, AKey, AValue: String): String;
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
        Exit(Copy(AText, 1, First + Separator - 1) + AValue + Copy(AText, Last, MaxInt));
      end;
    end;

    First:=Last + 1;
  end;

  if InsertAt > 0 then
  begin
    Exit(Copy(AText, 1, InsertAt - 1) + EOL + AKey + '=' + AValue + Copy(AText, InsertAt, MaxInt));
  end;

  Result:=AText;

  if (Result <> '') and not (Result[Length(Result)] in [#13, #10]) then
  begin
    Result:=Result + EOL;
  end;

  Result:=Result + '[' + ASection + ']' + EOL + AKey + '=' + AValue + EOL;
end;

function EnvironmentValue(AEnvironment: TFiscalEnvironment): String;
begin
  case AEnvironment of
    feHomologation: Result:='homologacao';
    feProduction: Result:='producao';
  else
    Result:='';
  end;
end;

function ModeName(AEnvironment: TFiscalEnvironment): String;
begin
  case AEnvironment of
    feHomologation: Result:='Homologação (testes)';
    feProduction: Result:='Produção';
  else
    Result:='Desligada';
  end;
end;

function ModeNote(AEnvironment: TFiscalEnvironment): String;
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

function CurrentModeText(const ASession: TFiscalSession; const ACurrent: TFiscalConfig): String;
begin
  Result:='Situação atual: ' + ModeName(ACurrent.Environment) + '.';

  if (ACurrent.Environment <> feDisabled) and (QueryProblem(ASession, ACurrent) <> '') then
  begin
    Result:=Result + ' Bloqueada até o programa ser reaberto.';

    if (ACurrent.Environment = ASession.Environment) and (ASession.Problem <> '') then
    begin
      Result:='Situação atual: ' + ModeName(ACurrent.Environment) + ', bloqueada. ' + ASession.Problem;
    end;
  end;
end;

function EnterprisesProblem(const AEnterprises: TRegisteredEnterprises; AIsOpen: Boolean): String;
begin
  Result:='';

  if AEnterprises.Ready > 0 then
  begin
    Exit;
  end;

  if not AEnterprises.HasRegistration then
  begin
    Exit('O banco ainda não tem o cadastro de empresas.');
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
    Exit(Result + ' Confira em Menu, Empresas.');
  end;

  Result:=Result + ' O cadastro de produção é separado: desligue a consulta, feche e abra o programa e confira em Menu, Empresas.';
end;

function IsSameMode(const ASession: TFiscalSession; const ACurrent: TFiscalConfig; ASelected: TFiscalEnvironment): Boolean;
begin
  Result:=ACurrent.Environment = ASelected;

  if Result and (ASelected <> feDisabled) then
  begin
    Result:=ASession.Problem = '';
  end;
end;

function SavedText(const ASession: TFiscalSession; const ACurrent: TFiscalConfig): String;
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

  if QueryProblem(ASession, ACurrent) = '' then
  begin
    Exit('A consulta à SEFAZ está ligada em ' + ModeName(ACurrent.Environment) + '.');
  end;

  Result:='Feche e abra o programa para usar o ambiente ' + ModeName(ACurrent.Environment) +
    '. Até lá, a consulta fica bloqueada e a lista não muda.';
end;

end.
