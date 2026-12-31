unit UEnterpriseRules;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

const
  LEGAL_NAME_MAX_LENGTH = 60;
  EXPIRY_WARNING_DAYS = 30;

  INITIAL_NSU = '000000000000000';

  LEGACY_ENTERPRISE_ID = 1;
  LEGACY_SECRET = 'pfx-producao';

type

  TCertificateInfo = record
    Loaded: Boolean;
    HasPrivateKey: Boolean;
    ValidFrom: TDateTime;
    ValidUntil: TDateTime;
    CNPJ: String;
    Problem: String;
  end;

  TCertificateKind = (ckNone, ckOwn, ckLegacy);

  TCertificateState = (csProblem, csExpiring, csValid);

function NormalizeCNPJ(const ACNPJ: String): String;
function FormatCNPJ(const ACNPJ: String): String;
function IsValidCNPJ(const ACNPJ: String): Boolean;
function SameCNPJ(const ACNPJ1, ACNPJ2: String): Boolean;
function SameCNPJRoot(const ACNPJ1, ACNPJ2: String): Boolean;

function RegistrationProblem(const ALegalName, ACNPJ, AUF: String; ALegalNameLength: Integer): String;
function CanChangeCNPJ(ANoteCount: Integer; const ALastNSU: String): Boolean;

function EffectiveUF(const AEnterpriseUF, AFiscalUF: String): String;

function CertificateSecretName(const ACNPJ: String): String;
function ChooseCertificate(AEnterpriseID: Integer; AHasOwnFile, AHasOwnSecret: Boolean; out AProblem: String): TCertificateKind;

function CertificateProblem(const AInfo: TCertificateInfo; const ACNPJ: String; ANow: TDateTime): String;
function CertificateState(const AInfo: TCertificateInfo; const ACNPJ: String; ANow: TDateTime): TCertificateState;
function CertificateText(const AInfo: TCertificateInfo; const ACNPJ: String; ANow: TDateTime): String;

implementation

uses
  UFiscalRules, UNFeManifestRules;

function NormalizeCNPJ(const ACNPJ: String): String;
var
  C: Char;
begin
  Result:='';

  for C in ACNPJ do
  begin
    if not (C in ['.', '/', '-', ' ']) then
    begin
      Result:=Result + UpCase(C);
    end;
  end;
end;

function FormatCNPJ(const ACNPJ: String): String;
begin
  Result:=NormalizeCNPJ(ACNPJ);

  if Length(Result) <> 14 then
  begin
    Exit(ACNPJ);
  end;

  Result:=Copy(Result, 1, 2) + '.' + Copy(Result, 3, 3) + '.' + Copy(Result, 6, 3) + '/' +
    Copy(Result, 9, 4) + '-' + Copy(Result, 13, 2);
end;

function CheckDigit(const AText: String): Char;
var
  Sum, Weight, I: Integer;
begin
  // Módulo 11. No CNPJ alfanumérico cada letra vale o código ASCII menos 48.
  Sum:=0;
  Weight:=2;

  for I:=Length(AText) downto 1 do
  begin
    Sum:=Sum + (Ord(AText[I]) - 48) * Weight;

    Inc(Weight);

    if Weight > 9 then
    begin
      Weight:=2;
    end;
  end;

  Sum:=Sum mod 11;

  if Sum < 2 then
  begin
    Exit('0');
  end;

  Result:=Chr(48 + 11 - Sum);
end;

function IsValidCNPJ(const ACNPJ: String): Boolean;
var
  Text: String;
  I: Integer;
begin
  Result:=False;

  Text:=NormalizeCNPJ(ACNPJ);

  if (Length(Text) <> 14) or (Text = StringOfChar(Text[1], 14)) then
  begin
    Exit;
  end;

  for I:=1 to 14 do
  begin
    if not ((Text[I] in ['0'..'9']) or ((I <= 12) and (Text[I] in ['A'..'Z']))) then
    begin
      Exit;
    end;
  end;

  Result:=(Text[13] = CheckDigit(Copy(Text, 1, 12))) and
    (Text[14] = CheckDigit(Copy(Text, 1, 13)));
end;

function SameCNPJ(const ACNPJ1, ACNPJ2: String): Boolean;
begin
  Result:=NormalizeCNPJ(ACNPJ1) = NormalizeCNPJ(ACNPJ2);
end;

function SameCNPJRoot(const ACNPJ1, ACNPJ2: String): Boolean;
var
  Text1, Text2: String;
begin
  Text1:=NormalizeCNPJ(ACNPJ1);
  Text2:=NormalizeCNPJ(ACNPJ2);

  Result:=(Length(Text1) = 14) and (Length(Text2) = 14) and (Copy(Text1, 1, 8) = Copy(Text2, 1, 8));
end;

function RegistrationProblem(const ALegalName, ACNPJ, AUF: String; ALegalNameLength: Integer): String;
begin
  Result:='';

  if Trim(ALegalName) = '' then
  begin
    Exit('Informe a razão social.');
  end;

  if ALegalNameLength > LEGAL_NAME_MAX_LENGTH then
  begin
    Exit(Format('A razão social aceita até %d caracteres.', [LEGAL_NAME_MAX_LENGTH]));
  end;

  if NormalizeCNPJ(ACNPJ) = '' then
  begin
    Exit('Informe o CNPJ.');
  end;

  if not IsValidCNPJ(ACNPJ) then
  begin
    Exit('CNPJ inválido. Confira os caracteres e os dois dígitos finais.');
  end;

  if not IsValidUF(AUF) then
  begin
    Exit('Escolha a UF.');
  end;
end;

function CanChangeCNPJ(ANoteCount: Integer; const ALastNSU: String): Boolean;
var
  Last: Int64;
begin
  if Trim(ALastNSU) = '' then
  begin
    Exit(ANoteCount = 0);
  end;

  Result:=(ANoteCount = 0) and TryParseNSU(ALastNSU, Last) and (Last = 0);
end;

function EffectiveUF(const AEnterpriseUF, AFiscalUF: String): String;
begin
  Result:=UpperCase(Trim(AEnterpriseUF));

  if Result = '' then
  begin
    Result:=AFiscalUF;
  end;
end;

function CertificateSecretName(const ACNPJ: String): String;
begin
  Result:='pfx-' + NormalizeCNPJ(ACNPJ);
end;

function ChooseCertificate(AEnterpriseID: Integer; AHasOwnFile, AHasOwnSecret: Boolean; out AProblem: String): TCertificateKind;
begin
  AProblem:='';

  if AHasOwnFile and AHasOwnSecret then
  begin
    Exit(ckOwn);
  end;

  Result:=ckNone;

  if AHasOwnFile or AHasOwnSecret then
  begin
    AProblem:='O certificado da empresa está incompleto. Escolha-o de novo em Empresas.';
  end
  else if AEnterpriseID = LEGACY_ENTERPRISE_ID then
  begin
    Result:=ckLegacy;
  end
  else
  begin
    AProblem:='Sem certificado. Escolha um em Empresas.';
  end;
end;

function CertificateProblem(const AInfo: TCertificateInfo; const ACNPJ: String; ANow: TDateTime): String;
begin
  Result:='';

  if not AInfo.Loaded then
  begin
    Result:=AInfo.Problem;

    if Result = '' then
    begin
      Result:='Não foi possível abrir o certificado.';
    end;

    Exit;
  end;

  if not AInfo.HasPrivateKey then
  begin
    Exit('O certificado não tem a chave privada.');
  end;

  if not IsValidCNPJ(AInfo.CNPJ) then
  begin
    Exit('O certificado não é de uma empresa: não há CNPJ nele.');
  end;

  if not SameCNPJRoot(AInfo.CNPJ, ACNPJ) then
  begin
    Exit('O certificado é de outra empresa: CNPJ ' + FormatCNPJ(AInfo.CNPJ) + '.');
  end;

  if ANow < AInfo.ValidFrom then
  begin
    Exit('O certificado só vale a partir de ' + FormatDateTime('dd"/"mm"/"yyyy', AInfo.ValidFrom) + '.');
  end;

  if ANow > AInfo.ValidUntil then
  begin
    Exit('O certificado venceu em ' + FormatDateTime('dd"/"mm"/"yyyy', AInfo.ValidUntil) + '.');
  end;
end;

function CertificateState(const AInfo: TCertificateInfo; const ACNPJ: String; ANow: TDateTime): TCertificateState;
begin
  if CertificateProblem(AInfo, ACNPJ, ANow) <> '' then
  begin
    Exit(csProblem);
  end;

  if AInfo.ValidUntil - ANow <= EXPIRY_WARNING_DAYS then
  begin
    Exit(csExpiring);
  end;

  Result:=csValid;
end;

function CertificateText(const AInfo: TCertificateInfo; const ACNPJ: String; ANow: TDateTime): String;
var
  Days: Integer;
begin
  case CertificateState(AInfo, ACNPJ, ANow) of
    csValid:
      Result:='Válido até ' + FormatDateTime('dd"/"mm"/"yyyy', AInfo.ValidUntil);

    csExpiring:
    begin
      Days:=Trunc(AInfo.ValidUntil) - Trunc(ANow);

      case Days of
        0: Result:='Vence hoje';
        1: Result:='Vence amanhã';
      else
        Result:=Format('Vence em %d dias', [Days]);
      end;

      Result:=Result + FormatDateTime(' (dd"/"mm"/"yyyy)', AInfo.ValidUntil);
    end;
  else
    Result:=CertificateProblem(AInfo, ACNPJ, ANow);
  end;
end;

end.
