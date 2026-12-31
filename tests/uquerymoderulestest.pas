unit UQueryModeRulesTest;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, UFiscalRules, UQueryModeRules;

type

  { TQueryModeRulesTest }

  TQueryModeRulesTest = class(TTestCase)
  private
    function Session(AEnvironment: TFiscalEnvironment; const AProblem: String = ''): TFiscalSession;
    function Config(AEnvironment: TFiscalEnvironment): TFiscalConfig;
    function Enterprises(ATotal, AActive, AReady: Integer): TRegisteredEnterprises;

  published
    procedure IniValueIsReplacedInPlace;
    procedure IniKeepsCommentsAndOtherKeys;
    procedure IniMissingKeyGoesIntoItsSection;
    procedure IniMissingSectionIsAdded;
    procedure IniKeepsLineEndings;
    procedure IniOnlyFirstSectionCounts;
    procedure EnvironmentValueIsWhatTheProgramReads;
    procedure NeedsActiveEnterpriseWithCertificate;
    procedure ProblemSaysWhichDatabase;
    procedure SameModeIsNotSavedAgain;
    procedure BlockedModeCanBeSavedAgain;
    procedure ChangeOnlyWorksAfterReopening;
    procedure DisablingWorksAtOnce;
    procedure CurrentModeIsShown;

  end;

implementation

function TQueryModeRulesTest.Session(AEnvironment: TFiscalEnvironment; const AProblem: String): TFiscalSession;
begin
  Result:=Default(TFiscalSession);
  Result.Environment:=AEnvironment;
  Result.Problem:=AProblem;
end;

function TQueryModeRulesTest.Config(AEnvironment: TFiscalEnvironment): TFiscalConfig;
begin
  Result:=Default(TFiscalConfig);
  Result.Environment:=AEnvironment;

  if AEnvironment = feDisabled then
  begin
    Result.Problem:='Desligada.';
  end;
end;

function TQueryModeRulesTest.Enterprises(ATotal, AActive, AReady: Integer): TRegisteredEnterprises;
begin
  Result:=Default(TRegisteredEnterprises);
  Result.HasRegistration:=True;
  Result.Total:=ATotal;
  Result.Active:=AActive;
  Result.Ready:=AReady;
end;

procedure TQueryModeRulesTest.IniValueIsReplacedInPlace;
begin
  AssertEquals('[Fiscal]'#13#10'Habilitado=SIM'#13#10'UF=SP'#13#10,
    SetIniValue('[Fiscal]'#13#10'Habilitado=NAO'#13#10'UF=SP'#13#10, 'Fiscal', 'Habilitado', 'SIM'));

  AssertEquals('[fiscal]'#13#10' habilitado =SIM', SetIniValue('[fiscal]'#13#10' habilitado = nao', 'Fiscal', 'Habilitado', 'SIM'));
end;

procedure TQueryModeRulesTest.IniKeepsCommentsAndOtherKeys;
begin
  AssertEquals('; nota'#13#10'[Fiscal]'#13#10';Habilitado=NAO'#13#10#13#10'Habilitado=SIM'#13#10'ArquivoPFX=C:\a=b.pfx'#13#10'[Outra]'#13#10'Habilitado=X'#13#10,
    SetIniValue('; nota'#13#10'[Fiscal]'#13#10';Habilitado=NAO'#13#10#13#10'Habilitado='#13#10'ArquivoPFX=C:\a=b.pfx'#13#10'[Outra]'#13#10'Habilitado=X'#13#10,
      'Fiscal', 'Habilitado', 'SIM'));
end;

procedure TQueryModeRulesTest.IniMissingKeyGoesIntoItsSection;
begin
  AssertEquals('[Fiscal]'#13#10'Ambiente=producao'#13#10'UF=SP'#13#10'[Outra]'#13#10'Ambiente=x',
    SetIniValue('[Fiscal]'#13#10'UF=SP'#13#10'[Outra]'#13#10'Ambiente=x', 'Fiscal', 'Ambiente', 'producao'));
end;

procedure TQueryModeRulesTest.IniMissingSectionIsAdded;
begin
  AssertEquals('[Fiscal]'#13#10'Habilitado=NAO'#13#10, SetIniValue('', 'Fiscal', 'Habilitado', 'NAO'));
  AssertEquals('[Outra]'#13#10'A=1'#13#10'[Fiscal]'#13#10'Habilitado=NAO'#13#10, SetIniValue('[Outra]'#13#10'A=1', 'Fiscal', 'Habilitado', 'NAO'));
end;

procedure TQueryModeRulesTest.IniKeepsLineEndings;
begin
  AssertEquals('[Fiscal]'#10'Ambiente=producao'#10'UF=SP'#10, SetIniValue('[Fiscal]'#10'UF=SP'#10, 'Fiscal', 'Ambiente', 'producao'));
end;

procedure TQueryModeRulesTest.IniOnlyFirstSectionCounts;
begin
  AssertEquals('[Fiscal]'#13#10'Habilitado=SIM'#13#10'UF=SP'#13#10'[Fiscal]'#13#10'Habilitado=NAO',
    SetIniValue('[Fiscal]'#13#10'UF=SP'#13#10'[Fiscal]'#13#10'Habilitado=NAO', 'Fiscal', 'Habilitado', 'SIM'));
end;

procedure TQueryModeRulesTest.EnvironmentValueIsWhatTheProgramReads;
var
  Values: TFiscalValues;
  Environment: TFiscalEnvironment;
begin
  Values:=Default(TFiscalValues);
  Values.FileFound:=True;
  Values.Enabled:='SIM';

  for Environment in [feHomologation, feProduction] do
  begin
    Values.Environment:=EnvironmentValue(Environment);

    AssertTrue(ParseFiscalConfig(Values).Environment = Environment);
  end;
end;

procedure TQueryModeRulesTest.NeedsActiveEnterpriseWithCertificate;
var
  Expired: TRegisteredEnterprises;
begin
  AssertEquals('', EnterprisesProblem(Enterprises(2, 2, 1), True));
  AssertTrue(EnterprisesProblem(Enterprises(0, 0, 0), True) <> '');
  AssertTrue(EnterprisesProblem(Enterprises(3, 0, 0), True) <> '');

  Expired:=Enterprises(1, 1, 0);
  Expired.CertificateProblem:='O certificado venceu em 01/01/2026.';
  AssertTrue(Pos(Expired.CertificateProblem, EnterprisesProblem(Expired, True)) > 0);

  AssertTrue(EnterprisesProblem(Default(TRegisteredEnterprises), True) <> '');
end;

procedure TQueryModeRulesTest.ProblemSaysWhichDatabase;
begin
  AssertTrue(Pos('desligue a consulta', EnterprisesProblem(Enterprises(0, 0, 0), False)) > 0);
  AssertEquals(0, Pos('desligue a consulta', EnterprisesProblem(Enterprises(0, 0, 0), True)));
end;

procedure TQueryModeRulesTest.SameModeIsNotSavedAgain;
begin
  AssertTrue(IsSameMode(Session(feProduction), Config(feProduction), feProduction));
  AssertTrue(IsSameMode(Session(feProduction), Config(feDisabled), feDisabled));
  AssertFalse(IsSameMode(Session(feProduction), Config(feProduction), feDisabled));
  AssertFalse(IsSameMode(Session(feDisabled), Config(feDisabled), feProduction));
end;

procedure TQueryModeRulesTest.BlockedModeCanBeSavedAgain;
begin
  AssertFalse(IsSameMode(Session(feHomologation, 'O banco não foi encontrado.'), Config(feHomologation), feHomologation));
end;

procedure TQueryModeRulesTest.ChangeOnlyWorksAfterReopening;
var
  Before, After: TFiscalEnvironment;
begin
  for Before in TFiscalEnvironment do
  begin
    for After in [feHomologation, feProduction] do
    begin
      AssertEquals(Before = After, QueryProblem(Session(Before), Config(After)) = '');
      AssertEquals(Before <> After, Pos('Feche e abra', SavedText(Session(Before), Config(After))) > 0);
      AssertEquals(Before <> After, Pos('REABRA', EnvironmentStatus(Session(Before), Config(After))) > 0);
    end;
  end;
end;

procedure TQueryModeRulesTest.DisablingWorksAtOnce;
var
  Before: TFiscalEnvironment;
begin
  for Before in TFiscalEnvironment do
  begin
    AssertTrue(QueryProblem(Session(Before), Config(feDisabled)) <> '');
  end;

  AssertEquals('DESATIVADO (HOMOLOGAÇÃO)', EnvironmentStatus(Session(feHomologation), Config(feDisabled)));
  AssertTrue(Pos('banco de testes', SavedText(Session(feHomologation), Config(feDisabled))) > 0);
  AssertEquals('DESATIVADO', EnvironmentStatus(Session(feProduction), Config(feDisabled)));
end;

procedure TQueryModeRulesTest.CurrentModeIsShown;
begin
  AssertEquals('Situação atual: Desligada.', CurrentModeText(Session(feDisabled), Config(feDisabled)));
  AssertEquals('Situação atual: Produção.', CurrentModeText(Session(feProduction), Config(feProduction)));
  AssertTrue(Pos('reaberto', CurrentModeText(Session(feDisabled), Config(feProduction))) > 0);
  AssertTrue(Pos('Falta o banco.', CurrentModeText(Session(feHomologation, 'Falta o banco.'), Config(feHomologation))) > 0);
end;

initialization
  RegisterTest(TQueryModeRulesTest);

end.
