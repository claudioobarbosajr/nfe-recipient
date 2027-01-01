unit UEnterpriseUtilTest;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, UEnterpriseUtil;

type

  { TEnterpriseUtilTest }

  TEnterpriseUtilTest = class(TTestCase)
  private
    FNow: TDateTime;

    function Certificate: TCertificateInfo;

  protected
    procedure SetUp; override;

  published
    procedure AcceptsNumericCNPJ;
    procedure AcceptsAlphanumericCNPJ;
    procedure RefusesInvalidCNPJ;
    procedure FormatsCNPJ;
    procedure ComparesCNPJWithoutPunctuation;
    procedure ComparesCNPJRoot;
    procedure RequiresRegistrationFields;
    procedure LimitsLegalName;
    procedure ChangesCNPJOnlyWithoutHistory;
    procedure EnterpriseUFComesFirst;
    procedure SecretNameUsesCNPJ;
    procedure OwnCertificateComesFirst;
    procedure LegacyCertificateOnlyForEnterprise1;
    procedure IncompleteCertificateDoesNotUseLegacy;
    procedure AcceptsHeadOfficeCertificate;
    procedure RefusesCertificateOfAnotherEnterprise;
    procedure RefusesCertificateWithoutCNPJ;
    procedure RefusesCertificateWithoutKey;
    procedure RefusesCertificateOutsideValidity;
    procedure SaysWhyItDidNotOpen;
    procedure WarnsAboutNearExpiry;
  end;

implementation

const
  HEAD_OFFICE = '11.222.333/0001-81';
  BRANCH = '11.222.333/0002-62';
  OTHER = '99.888.777/0001-00';
  ALPHANUMERIC = '12.ABC.345/01DE-35';

function TEnterpriseUtilTest.Certificate: TCertificateInfo;
begin
  Result:=Default(TCertificateInfo);
  Result.Loaded:=True;
  Result.HasPrivateKey:=True;
  Result.CNPJ:='11222333000181';
  Result.ValidFrom:=FNow - 100;
  Result.ValidUntil:=FNow + 200;
end;

procedure TEnterpriseUtilTest.SetUp;
begin
  FNow:=EncodeDate(2026, 12, 24) + EncodeTime(10, 0, 0, 0);
end;

procedure TEnterpriseUtilTest.AcceptsNumericCNPJ;
begin
  AssertTrue('with punctuation', TEnterpriseUtil.IsValidCNPJ(HEAD_OFFICE));
  AssertTrue('without punctuation', TEnterpriseUtil.IsValidCNPJ('11222333000181'));
  AssertTrue('branch', TEnterpriseUtil.IsValidCNPJ(BRANCH));
  AssertTrue('other', TEnterpriseUtil.IsValidCNPJ(OTHER));
end;

procedure TEnterpriseUtilTest.AcceptsAlphanumericCNPJ;
begin
  AssertTrue('uppercase', TEnterpriseUtil.IsValidCNPJ(ALPHANUMERIC));
  AssertTrue('lowercase', TEnterpriseUtil.IsValidCNPJ('12abc34501de35'));
  AssertFalse('wrong digit', TEnterpriseUtil.IsValidCNPJ('12ABC34501DE36'));
  AssertFalse('letter in the check digit', TEnterpriseUtil.IsValidCNPJ('12ABC34501DE3A'));
end;

procedure TEnterpriseUtilTest.RefusesInvalidCNPJ;
begin
  AssertFalse('empty', TEnterpriseUtil.IsValidCNPJ(''));
  AssertFalse('short', TEnterpriseUtil.IsValidCNPJ('1122233300018'));
  AssertFalse('long', TEnterpriseUtil.IsValidCNPJ('112223330001811'));
  AssertFalse('first digit', TEnterpriseUtil.IsValidCNPJ('11222333000191'));
  AssertFalse('second digit', TEnterpriseUtil.IsValidCNPJ('11222333000182'));
  AssertFalse('zeros', TEnterpriseUtil.IsValidCNPJ('00000000000000'));
  AssertFalse('symbol', TEnterpriseUtil.IsValidCNPJ('11222333#00181'));
  AssertFalse('accent', TEnterpriseUtil.IsValidCNPJ('1122233Ç00181'));
end;

procedure TEnterpriseUtilTest.FormatsCNPJ;
begin
  AssertEquals(HEAD_OFFICE, TEnterpriseUtil.FormatCNPJ('11222333000181'));
  AssertEquals(HEAD_OFFICE, TEnterpriseUtil.FormatCNPJ(HEAD_OFFICE));
  AssertEquals(ALPHANUMERIC, TEnterpriseUtil.FormatCNPJ('12abc34501de35'));
  AssertEquals('incomplete stays as it is', '123', TEnterpriseUtil.FormatCNPJ('123'));
end;

procedure TEnterpriseUtilTest.ComparesCNPJWithoutPunctuation;
begin
  AssertTrue(TEnterpriseUtil.SameCNPJ(HEAD_OFFICE, '11222333000181'));
  AssertTrue(TEnterpriseUtil.SameCNPJ(ALPHANUMERIC, '12abc34501de35'));
  AssertFalse(TEnterpriseUtil.SameCNPJ(HEAD_OFFICE, BRANCH));
end;

procedure TEnterpriseUtilTest.ComparesCNPJRoot;
begin
  AssertTrue(TEnterpriseUtil.SameCNPJRoot(HEAD_OFFICE, BRANCH));
  AssertFalse(TEnterpriseUtil.SameCNPJRoot(HEAD_OFFICE, OTHER));
  AssertFalse('empty ones are not equal', TEnterpriseUtil.SameCNPJRoot('', ''));
  AssertFalse('incomplete ones are not equal', TEnterpriseUtil.SameCNPJRoot('11222333', '11222333'));
end;

procedure TEnterpriseUtilTest.RequiresRegistrationFields;
begin
  AssertEquals('', TEnterpriseUtil.RegistrationProblem('Empresa', HEAD_OFFICE, 'SP', 7));
  AssertEquals('', TEnterpriseUtil.RegistrationProblem('Empresa', ALPHANUMERIC, 'MG', 7));
  AssertTrue('no name', Pos('razão social', TEnterpriseUtil.RegistrationProblem('  ', HEAD_OFFICE, 'SP', 2)) > 0);
  AssertTrue('no CNPJ', Pos('Informe o CNPJ', TEnterpriseUtil.RegistrationProblem('Empresa', '', 'SP', 7)) > 0);
  AssertTrue('invalid CNPJ', Pos('CNPJ inválido', TEnterpriseUtil.RegistrationProblem('Empresa', '123', 'SP', 7)) > 0);
  AssertTrue('no UF', Pos('UF', TEnterpriseUtil.RegistrationProblem('Empresa', HEAD_OFFICE, '', 7)) > 0);
  AssertTrue('unknown UF', Pos('UF', TEnterpriseUtil.RegistrationProblem('Empresa', HEAD_OFFICE, 'XX', 7)) > 0);
end;

procedure TEnterpriseUtilTest.LimitsLegalName;
begin
  AssertEquals('', TEnterpriseUtil.RegistrationProblem('Empresa', HEAD_OFFICE, 'SP', 60));
  AssertTrue(Pos('60', TEnterpriseUtil.RegistrationProblem('Empresa', HEAD_OFFICE, 'SP', 61)) > 0);
end;

procedure TEnterpriseUtilTest.ChangesCNPJOnlyWithoutHistory;
begin
  AssertTrue('never queried', TEnterpriseUtil.CanChangeCNPJ(0, '000000000000000'));
  AssertTrue('empty NSU', TEnterpriseUtil.CanChangeCNPJ(0, ''));
  AssertFalse('with notes', TEnterpriseUtil.CanChangeCNPJ(1, '000000000000000'));
  AssertFalse('with NSU', TEnterpriseUtil.CanChangeCNPJ(0, '000000000000010'));
  AssertFalse('unreadable NSU', TEnterpriseUtil.CanChangeCNPJ(0, 'abc'));
end;

procedure TEnterpriseUtilTest.EnterpriseUFComesFirst;
begin
  AssertEquals('MG', TEnterpriseUtil.EffectiveUF('mg', 'SP'));
  AssertEquals('SP', TEnterpriseUtil.EffectiveUF('', 'SP'));
end;

procedure TEnterpriseUtilTest.SecretNameUsesCNPJ;
begin
  AssertEquals('pfx-11222333000181', TEnterpriseUtil.CertificateSecretName(HEAD_OFFICE));
  AssertEquals('pfx-12ABC34501DE35', TEnterpriseUtil.CertificateSecretName('12.abc.345/01de-35'));
end;

procedure TEnterpriseUtilTest.OwnCertificateComesFirst;
var
  Problem: String;
begin
  AssertTrue('enterprise 1', TEnterpriseUtil.ChooseCertificate(1, True, True, Problem) = ckOwn);
  AssertEquals('', Problem);
  AssertTrue('enterprise 4', TEnterpriseUtil.ChooseCertificate(4, True, True, Problem) = ckOwn);
end;

procedure TEnterpriseUtilTest.LegacyCertificateOnlyForEnterprise1;
var
  Problem: String;
begin
  AssertTrue('enterprise 1', TEnterpriseUtil.ChooseCertificate(1, False, False, Problem) = ckLegacy);
  AssertEquals('', Problem);
  AssertTrue('enterprise 4', TEnterpriseUtil.ChooseCertificate(4, False, False, Problem) = ckNone);
  AssertTrue(Problem <> '');
end;

procedure TEnterpriseUtilTest.IncompleteCertificateDoesNotUseLegacy;
var
  Problem: String;
begin
  AssertTrue('no secret', TEnterpriseUtil.ChooseCertificate(1, True, False, Problem) = ckNone);
  AssertTrue(Pos('incompleto', Problem) > 0);
  AssertTrue('no file', TEnterpriseUtil.ChooseCertificate(1, False, True, Problem) = ckNone);
  AssertTrue(Pos('incompleto', Problem) > 0);
end;

procedure TEnterpriseUtilTest.AcceptsHeadOfficeCertificate;
begin
  AssertEquals('head office', '', TEnterpriseUtil.CertificateProblem(Certificate, HEAD_OFFICE, FNow));
  AssertEquals('branch', '', TEnterpriseUtil.CertificateProblem(Certificate, BRANCH, FNow));
end;

procedure TEnterpriseUtilTest.RefusesCertificateOfAnotherEnterprise;
var
  Problem: String;
begin
  Problem:=TEnterpriseUtil.CertificateProblem(Certificate, OTHER, FNow);

  AssertTrue(Pos('outra empresa', Problem) > 0);
  AssertTrue('shows the owner', Pos(HEAD_OFFICE, Problem) > 0);
end;

procedure TEnterpriseUtilTest.RefusesCertificateWithoutCNPJ;
var
  Info: TCertificateInfo;
begin
  Info:=Certificate;
  Info.CNPJ:='';
  AssertTrue(TEnterpriseUtil.CertificateProblem(Info, HEAD_OFFICE, FNow) <> '');

  // CPF from a personal certificate.
  Info.CNPJ:='11144477735';
  AssertTrue(TEnterpriseUtil.CertificateProblem(Info, HEAD_OFFICE, FNow) <> '');
end;

procedure TEnterpriseUtilTest.RefusesCertificateWithoutKey;
var
  Info: TCertificateInfo;
begin
  Info:=Certificate;
  Info.HasPrivateKey:=False;

  AssertTrue(Pos('chave privada', TEnterpriseUtil.CertificateProblem(Info, HEAD_OFFICE, FNow)) > 0);
end;

procedure TEnterpriseUtilTest.RefusesCertificateOutsideValidity;
var
  Info: TCertificateInfo;
begin
  Info:=Certificate;
  Info.ValidUntil:=FNow - 1;
  AssertEquals('O certificado venceu em 23/12/2026.', TEnterpriseUtil.CertificateProblem(Info, HEAD_OFFICE, FNow));
  AssertTrue(TEnterpriseUtil.CertificateState(Info, HEAD_OFFICE, FNow) = csProblem);

  Info:=Certificate;
  Info.ValidFrom:=FNow + 1;
  AssertEquals('O certificado só vale a partir de 25/12/2026.', TEnterpriseUtil.CertificateProblem(Info, HEAD_OFFICE, FNow));
end;

procedure TEnterpriseUtilTest.SaysWhyItDidNotOpen;
var
  Info: TCertificateInfo;
begin
  Info:=Default(TCertificateInfo);
  AssertTrue('always has a reason', TEnterpriseUtil.CertificateProblem(Info, HEAD_OFFICE, FNow) <> '');

  Info.Problem:='Senha incorreta.';
  AssertEquals('Senha incorreta.', TEnterpriseUtil.CertificateProblem(Info, HEAD_OFFICE, FNow));
end;

procedure TEnterpriseUtilTest.WarnsAboutNearExpiry;
var
  Info: TCertificateInfo;
begin
  Info:=Certificate;
  AssertTrue(TEnterpriseUtil.CertificateState(Info, HEAD_OFFICE, FNow) = csValid);
  AssertEquals('Válido até 12/07/2027', TEnterpriseUtil.CertificateText(Info, HEAD_OFFICE, FNow));

  Info.ValidUntil:=FNow + 30;
  AssertTrue(TEnterpriseUtil.CertificateState(Info, HEAD_OFFICE, FNow) = csExpiring);
  AssertEquals('Vence em 30 dias (23/01/2027)', TEnterpriseUtil.CertificateText(Info, HEAD_OFFICE, FNow));

  Info.ValidUntil:=FNow + 1;
  AssertEquals('Vence amanhã (25/12/2026)', TEnterpriseUtil.CertificateText(Info, HEAD_OFFICE, FNow));

  Info.ValidUntil:=FNow + 1 / 24;
  AssertEquals('Vence hoje (24/12/2026)', TEnterpriseUtil.CertificateText(Info, HEAD_OFFICE, FNow));

  Info.ValidUntil:=FNow - 1;
  AssertEquals('O certificado venceu em 23/12/2026.', TEnterpriseUtil.CertificateText(Info, HEAD_OFFICE, FNow));
end;

initialization
  RegisterTest(TEnterpriseUtilTest);

end.
