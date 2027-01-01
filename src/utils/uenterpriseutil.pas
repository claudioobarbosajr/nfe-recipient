unit UEnterpriseUtil;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

const
  LEGAL_NAME_MAX_LENGTH = 60;
  EXPIRY_WARNING_DAYS = 30;

  INITIAL_NSU = '000000000000000';

  LEGACY_ENTERPRISE_ID = 1;
  LEGACY_SECRET = 'pfx-production';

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

  { TEnterpriseUtil }

  TEnterpriseUtil = class
  private
    class function CheckDigit(const AText: String): Char;
  public
    class function NormalizeCNPJ(const ACNPJ: String): String;
    class function FormatCNPJ(const ACNPJ: String): String;
    class function IsValidCNPJ(const ACNPJ: String): Boolean;
    class function SameCNPJ(const ACNPJ1, ACNPJ2: String): Boolean;
    class function SameCNPJRoot(const ACNPJ1, ACNPJ2: String): Boolean;

    class function RegistrationProblem(const ALegalName, ACNPJ, AUF: String; ALegalNameLength: Integer): String;
    class function CanChangeCNPJ(ANoteCount: Integer; const ALastNSU: String): Boolean;

    class function EffectiveUF(const AEnterpriseUF, AFiscalUF: String): String;

    class function CertificateSecretName(const ACNPJ: String): String;
    class function ChooseCertificate(AEnterpriseID: Integer; AHasOwnFile, AHasOwnSecret: Boolean; out AProblem: String): TCertificateKind;

    class function CertificateProblem(const AInfo: TCertificateInfo; const ACNPJ: String; const ANow: TDateTime): String;
    class function CertificateState(const AInfo: TCertificateInfo; const ACNPJ: String; const ANow: TDateTime): TCertificateState;
    class function CertificateText(const AInfo: TCertificateInfo; const ACNPJ: String; const ANow: TDateTime): String;
  end;

implementation

uses
  UFiscalUtil, UNFeManifestUtil;

{ TEnterpriseUtil }

class function TEnterpriseUtil.CheckDigit(const AText: String): Char;
var
  Sum, Weight, I: Integer;
begin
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
    Result:='0';

    Exit;
  end;

  Result:=Chr(48 + 11 - Sum);
end;

class function TEnterpriseUtil.NormalizeCNPJ(const ACNPJ: String): String;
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

class function TEnterpriseUtil.FormatCNPJ(const ACNPJ: String): String;
begin
  Result:=NormalizeCNPJ(ACNPJ);

  if Length(Result) <> 14 then
  begin
    Result:=ACNPJ;

    Exit;
  end;

  Result:=Copy(Result, 1, 2) + '.' + Copy(Result, 3, 3) + '.' + Copy(Result, 6, 3) + '/' +
    Copy(Result, 9, 4) + '-' + Copy(Result, 13, 2);
end;

class function TEnterpriseUtil.IsValidCNPJ(const ACNPJ: String): Boolean;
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

class function TEnterpriseUtil.SameCNPJ(const ACNPJ1, ACNPJ2: String): Boolean;
begin
  Result:=NormalizeCNPJ(ACNPJ1) = NormalizeCNPJ(ACNPJ2);
end;

class function TEnterpriseUtil.SameCNPJRoot(const ACNPJ1, ACNPJ2: String): Boolean;
var
  Text1, Text2: String;
begin
  Text1:=NormalizeCNPJ(ACNPJ1);
  Text2:=NormalizeCNPJ(ACNPJ2);

  Result:=(Length(Text1) = 14) and (Length(Text2) = 14) and (Copy(Text1, 1, 8) = Copy(Text2, 1, 8));
end;

class function TEnterpriseUtil.RegistrationProblem(const ALegalName, ACNPJ, AUF: String; ALegalNameLength: Integer): String;
begin
  Result:='';

  if Trim(ALegalName) = '' then
  begin
    Result:='Informe a razão social.';

    Exit;
  end;

  if ALegalNameLength > LEGAL_NAME_MAX_LENGTH then
  begin
    Result:=Format('A razão social aceita até %d caracteres.', [LEGAL_NAME_MAX_LENGTH]);

    Exit;
  end;

  if NormalizeCNPJ(ACNPJ) = '' then
  begin
    Result:='Informe o CNPJ.';

    Exit;
  end;

  if not IsValidCNPJ(ACNPJ) then
  begin
    Result:='CNPJ inválido. Confira os caracteres e os dois dígitos finais.';

    Exit;
  end;

  if not TFiscalUtil.IsValidUF(AUF) then
  begin
    Result:='Escolha a UF.';

    Exit;
  end;
end;

class function TEnterpriseUtil.CanChangeCNPJ(ANoteCount: Integer; const ALastNSU: String): Boolean;
var
  Last: Int64;
begin
  if Trim(ALastNSU) = '' then
  begin
    Result:=ANoteCount = 0;

    Exit;
  end;

  Result:=(ANoteCount = 0) and TNFeManifestUtil.TryParseNSU(ALastNSU, Last) and (Last = 0);
end;

class function TEnterpriseUtil.EffectiveUF(const AEnterpriseUF, AFiscalUF: String): String;
begin
  Result:=UpperCase(Trim(AEnterpriseUF));

  if Result = '' then
  begin
    Result:=AFiscalUF;
  end;
end;

class function TEnterpriseUtil.CertificateSecretName(const ACNPJ: String): String;
begin
  Result:='pfx-' + NormalizeCNPJ(ACNPJ);
end;

class function TEnterpriseUtil.ChooseCertificate(AEnterpriseID: Integer; AHasOwnFile, AHasOwnSecret: Boolean; out AProblem: String): TCertificateKind;
begin
  AProblem:='';

  if AHasOwnFile and AHasOwnSecret then
  begin
    Result:=ckOwn;

    Exit;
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

class function TEnterpriseUtil.CertificateProblem(const AInfo: TCertificateInfo; const ACNPJ: String; const ANow: TDateTime): String;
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
    Result:='O certificado não tem a chave privada.';

    Exit;
  end;

  if not IsValidCNPJ(AInfo.CNPJ) then
  begin
    Result:='O certificado não é de uma empresa: não há CNPJ nele.';

    Exit;
  end;

  if not SameCNPJRoot(AInfo.CNPJ, ACNPJ) then
  begin
    Result:='O certificado é de outra empresa: CNPJ ' + FormatCNPJ(AInfo.CNPJ) + '.';

    Exit;
  end;

  if ANow < AInfo.ValidFrom then
  begin
    Result:='O certificado só vale a partir de ' + FormatDateTime('dd"/"mm"/"yyyy', AInfo.ValidFrom) + '.';

    Exit;
  end;

  if ANow > AInfo.ValidUntil then
  begin
    Result:='O certificado venceu em ' + FormatDateTime('dd"/"mm"/"yyyy', AInfo.ValidUntil) + '.';

    Exit;
  end;
end;

class function TEnterpriseUtil.CertificateState(const AInfo: TCertificateInfo; const ACNPJ: String; const ANow: TDateTime): TCertificateState;
begin
  if CertificateProblem(AInfo, ACNPJ, ANow) <> '' then
  begin
    Result:=csProblem;

    Exit;
  end;

  if AInfo.ValidUntil - ANow <= EXPIRY_WARNING_DAYS then
  begin
    Result:=csExpiring;

    Exit;
  end;

  Result:=csValid;
end;

class function TEnterpriseUtil.CertificateText(const AInfo: TCertificateInfo; const ACNPJ: String; const ANow: TDateTime): String;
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
