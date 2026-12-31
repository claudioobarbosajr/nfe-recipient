unit UEnterpriseRulesTest;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, UEnterpriseRules;

type

  { TEnterpriseRulesTest }

  TEnterpriseRulesTest = class(TTestCase)
  private
    FNow: TDateTime;

    function Certificate: TCertificateInfo;

  protected
    procedure SetUp; override;

  published
    procedure AceitaCNPJNumerico;
    procedure AceitaCNPJAlfanumerico;
    procedure RecusaCNPJInvalido;
    procedure FormataCNPJ;
    procedure ComparaCNPJSemPontuacao;
    procedure ComparaRaizDoCNPJ;
    procedure ExigeCamposDoCadastro;
    procedure LimitaRazaoSocial;
    procedure SoTrocaCNPJSemHistorico;
    procedure UFDaEmpresaVemAntes;
    procedure SegredoPeloCNPJ;
    procedure CertificadoProprioVemAntes;
    procedure CertificadoAntigoSoNaEmpresa1;
    procedure CertificadoIncompletoNaoUsaOAntigo;
    procedure AceitaCertificadoDaMatriz;
    procedure RecusaCertificadoDeOutraEmpresa;
    procedure RecusaCertificadoSemCNPJ;
    procedure RecusaCertificadoSemChave;
    procedure RecusaCertificadoForaDaValidade;
    procedure InformaPorQueNaoAbriu;
    procedure AvisaVencimentoProximo;
  end;

implementation

const
  MATRIZ = '11.222.333/0001-81';
  FILIAL = '11.222.333/0002-62';
  OUTRA = '99.888.777/0001-00';
  ALFA = '12.ABC.345/01DE-35';

function TEnterpriseRulesTest.Certificate: TCertificateInfo;
begin
  Result:=Default(TCertificateInfo);
  Result.Loaded:=True;
  Result.HasPrivateKey:=True;
  Result.CNPJ:='11222333000181';
  Result.ValidFrom:=FNow - 100;
  Result.ValidUntil:=FNow + 200;
end;

procedure TEnterpriseRulesTest.SetUp;
begin
  FNow:=EncodeDate(2026, 12, 24) + EncodeTime(10, 0, 0, 0);
end;

procedure TEnterpriseRulesTest.AceitaCNPJNumerico;
begin
  AssertTrue('com pontuação', IsValidCNPJ(MATRIZ));
  AssertTrue('sem pontuação', IsValidCNPJ('11222333000181'));
  AssertTrue('filial', IsValidCNPJ(FILIAL));
  AssertTrue('outra', IsValidCNPJ(OUTRA));
end;

procedure TEnterpriseRulesTest.AceitaCNPJAlfanumerico;
begin
  AssertTrue('maiúsculas', IsValidCNPJ(ALFA));
  AssertTrue('minúsculas', IsValidCNPJ('12abc34501de35'));
  AssertFalse('dígito errado', IsValidCNPJ('12ABC34501DE36'));
  AssertFalse('letra no dígito verificador', IsValidCNPJ('12ABC34501DE3A'));
end;

procedure TEnterpriseRulesTest.RecusaCNPJInvalido;
begin
  AssertFalse('vazio', IsValidCNPJ(''));
  AssertFalse('curto', IsValidCNPJ('1122233300018'));
  AssertFalse('longo', IsValidCNPJ('112223330001811'));
  AssertFalse('primeiro dígito', IsValidCNPJ('11222333000191'));
  AssertFalse('segundo dígito', IsValidCNPJ('11222333000182'));
  AssertFalse('zeros', IsValidCNPJ('00000000000000'));
  AssertFalse('símbolo', IsValidCNPJ('11222333#00181'));
  AssertFalse('acento', IsValidCNPJ('1122233Ç00181'));
end;

procedure TEnterpriseRulesTest.FormataCNPJ;
begin
  AssertEquals(MATRIZ, FormatCNPJ('11222333000181'));
  AssertEquals(MATRIZ, FormatCNPJ(MATRIZ));
  AssertEquals(ALFA, FormatCNPJ('12abc34501de35'));
  AssertEquals('incompleto fica como está', '123', FormatCNPJ('123'));
end;

procedure TEnterpriseRulesTest.ComparaCNPJSemPontuacao;
begin
  AssertTrue(SameCNPJ(MATRIZ, '11222333000181'));
  AssertTrue(SameCNPJ(ALFA, '12abc34501de35'));
  AssertFalse(SameCNPJ(MATRIZ, FILIAL));
end;

procedure TEnterpriseRulesTest.ComparaRaizDoCNPJ;
begin
  AssertTrue(SameCNPJRoot(MATRIZ, FILIAL));
  AssertFalse(SameCNPJRoot(MATRIZ, OUTRA));
  AssertFalse('vazios não são iguais', SameCNPJRoot('', ''));
  AssertFalse('incompletos não são iguais', SameCNPJRoot('11222333', '11222333'));
end;

procedure TEnterpriseRulesTest.ExigeCamposDoCadastro;
begin
  AssertEquals('', RegistrationProblem('Empresa', MATRIZ, 'SP', 7));
  AssertEquals('', RegistrationProblem('Empresa', ALFA, 'MG', 7));
  AssertTrue('sem nome', Pos('razão social', RegistrationProblem('  ', MATRIZ, 'SP', 2)) > 0);
  AssertTrue('sem CNPJ', Pos('Informe o CNPJ', RegistrationProblem('Empresa', '', 'SP', 7)) > 0);
  AssertTrue('CNPJ inválido', Pos('CNPJ inválido', RegistrationProblem('Empresa', '123', 'SP', 7)) > 0);
  AssertTrue('sem UF', Pos('UF', RegistrationProblem('Empresa', MATRIZ, '', 7)) > 0);
  AssertTrue('UF inexistente', Pos('UF', RegistrationProblem('Empresa', MATRIZ, 'XX', 7)) > 0);
end;

procedure TEnterpriseRulesTest.LimitaRazaoSocial;
begin
  AssertEquals('', RegistrationProblem('Empresa', MATRIZ, 'SP', 60));
  AssertTrue(Pos('60', RegistrationProblem('Empresa', MATRIZ, 'SP', 61)) > 0);
end;

procedure TEnterpriseRulesTest.SoTrocaCNPJSemHistorico;
begin
  AssertTrue('nunca consultada', CanChangeCNPJ(0, '000000000000000'));
  AssertTrue('NSU vazio', CanChangeCNPJ(0, ''));
  AssertFalse('com notas', CanChangeCNPJ(1, '000000000000000'));
  AssertFalse('com NSU', CanChangeCNPJ(0, '000000000000010'));
  AssertFalse('NSU ilegível', CanChangeCNPJ(0, 'abc'));
end;

procedure TEnterpriseRulesTest.UFDaEmpresaVemAntes;
begin
  AssertEquals('MG', EffectiveUF('mg', 'SP'));
  AssertEquals('SP', EffectiveUF('', 'SP'));
end;

procedure TEnterpriseRulesTest.SegredoPeloCNPJ;
begin
  AssertEquals('pfx-11222333000181', CertificateSecretName(MATRIZ));
  AssertEquals('pfx-12ABC34501DE35', CertificateSecretName('12.abc.345/01de-35'));
end;

procedure TEnterpriseRulesTest.CertificadoProprioVemAntes;
var
  Problem: String;
begin
  AssertTrue('empresa 1', ChooseCertificate(1, True, True, Problem) = ckOwn);
  AssertEquals('', Problem);
  AssertTrue('empresa 4', ChooseCertificate(4, True, True, Problem) = ckOwn);
end;

procedure TEnterpriseRulesTest.CertificadoAntigoSoNaEmpresa1;
var
  Problem: String;
begin
  AssertTrue('empresa 1', ChooseCertificate(1, False, False, Problem) = ckLegacy);
  AssertEquals('', Problem);
  AssertTrue('empresa 4', ChooseCertificate(4, False, False, Problem) = ckNone);
  AssertTrue(Problem <> '');
end;

procedure TEnterpriseRulesTest.CertificadoIncompletoNaoUsaOAntigo;
var
  Problem: String;
begin
  AssertTrue('sem segredo', ChooseCertificate(1, True, False, Problem) = ckNone);
  AssertTrue(Pos('incompleto', Problem) > 0);
  AssertTrue('sem arquivo', ChooseCertificate(1, False, True, Problem) = ckNone);
  AssertTrue(Pos('incompleto', Problem) > 0);
end;

procedure TEnterpriseRulesTest.AceitaCertificadoDaMatriz;
begin
  AssertEquals('matriz', '', CertificateProblem(Certificate, MATRIZ, FNow));
  AssertEquals('filial', '', CertificateProblem(Certificate, FILIAL, FNow));
end;

procedure TEnterpriseRulesTest.RecusaCertificadoDeOutraEmpresa;
var
  Problem: String;
begin
  Problem:=CertificateProblem(Certificate, OUTRA, FNow);

  AssertTrue(Pos('outra empresa', Problem) > 0);
  AssertTrue('mostra de quem é', Pos(MATRIZ, Problem) > 0);
end;

procedure TEnterpriseRulesTest.RecusaCertificadoSemCNPJ;
var
  Info: TCertificateInfo;
begin
  Info:=Certificate;
  Info.CNPJ:='';
  AssertTrue(CertificateProblem(Info, MATRIZ, FNow) <> '');

  // CPF de um certificado de pessoa física.
  Info.CNPJ:='11144477735';
  AssertTrue(CertificateProblem(Info, MATRIZ, FNow) <> '');
end;

procedure TEnterpriseRulesTest.RecusaCertificadoSemChave;
var
  Info: TCertificateInfo;
begin
  Info:=Certificate;
  Info.HasPrivateKey:=False;

  AssertTrue(Pos('chave privada', CertificateProblem(Info, MATRIZ, FNow)) > 0);
end;

procedure TEnterpriseRulesTest.RecusaCertificadoForaDaValidade;
var
  Info: TCertificateInfo;
begin
  Info:=Certificate;
  Info.ValidUntil:=FNow - 1;
  AssertEquals('O certificado venceu em 23/12/2026.', CertificateProblem(Info, MATRIZ, FNow));
  AssertTrue(CertificateState(Info, MATRIZ, FNow) = csProblem);

  Info:=Certificate;
  Info.ValidFrom:=FNow + 1;
  AssertEquals('O certificado só vale a partir de 25/12/2026.', CertificateProblem(Info, MATRIZ, FNow));
end;

procedure TEnterpriseRulesTest.InformaPorQueNaoAbriu;
var
  Info: TCertificateInfo;
begin
  Info:=Default(TCertificateInfo);
  AssertTrue('nunca fica sem motivo', CertificateProblem(Info, MATRIZ, FNow) <> '');

  Info.Problem:='Senha incorreta.';
  AssertEquals('Senha incorreta.', CertificateProblem(Info, MATRIZ, FNow));
end;

procedure TEnterpriseRulesTest.AvisaVencimentoProximo;
var
  Info: TCertificateInfo;
begin
  Info:=Certificate;
  AssertTrue(CertificateState(Info, MATRIZ, FNow) = csValid);
  AssertEquals('Válido até 12/07/2027', CertificateText(Info, MATRIZ, FNow));

  Info.ValidUntil:=FNow + 30;
  AssertTrue(CertificateState(Info, MATRIZ, FNow) = csExpiring);
  AssertEquals('Vence em 30 dias (23/01/2027)', CertificateText(Info, MATRIZ, FNow));

  Info.ValidUntil:=FNow + 1;
  AssertEquals('Vence amanhã (25/12/2026)', CertificateText(Info, MATRIZ, FNow));

  Info.ValidUntil:=FNow + 1 / 24;
  AssertEquals('Vence hoje (24/12/2026)', CertificateText(Info, MATRIZ, FNow));

  Info.ValidUntil:=FNow - 1;
  AssertEquals('O certificado venceu em 23/12/2026.', CertificateText(Info, MATRIZ, FNow));
end;

initialization
  RegisterTest(TEnterpriseRulesTest);

end.
