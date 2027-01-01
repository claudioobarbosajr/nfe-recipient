unit UQueryModeUtilTest;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, UFiscalUtil, UQueryModeUtil;

type

  { TQueryModeUtilTest }

  TQueryModeUtilTest = class(TTestCase)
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

function TQueryModeUtilTest.Session(AEnvironment: TFiscalEnvironment; const AProblem: String): TFiscalSession;
begin
  Result:=Default(TFiscalSession);
  Result.Environment:=AEnvironment;
  Result.Problem:=AProblem;
end;

function TQueryModeUtilTest.Config(AEnvironment: TFiscalEnvironment): TFiscalConfig;
begin
  Result:=Default(TFiscalConfig);
  Result.Environment:=AEnvironment;

  if AEnvironment = feDisabled then
  begin
    Result.Problem:='Desligada.';
  end;
end;

function TQueryModeUtilTest.Enterprises(ATotal, AActive, AReady: Integer): TRegisteredEnterprises;
begin
  Result:=Default(TRegisteredEnterprises);
  Result.HasRegistration:=True;
  Result.Total:=ATotal;
  Result.Active:=AActive;
  Result.Ready:=AReady;
end;

procedure TQueryModeUtilTest.IniValueIsReplacedInPlace;
begin
  AssertEquals('[Fiscal]'#13#10'Enabled=YES'#13#10'UF=SP'#13#10,
    TQueryModeUtil.SetIniValue('[Fiscal]'#13#10'Enabled=NO'#13#10'UF=SP'#13#10, 'Fiscal', 'Enabled', 'YES'));

  AssertEquals('[fiscal]'#13#10' enabled =YES', TQueryModeUtil.SetIniValue('[fiscal]'#13#10' enabled = no', 'Fiscal', 'Enabled', 'YES'));
end;

procedure TQueryModeUtilTest.IniKeepsCommentsAndOtherKeys;
begin
  AssertEquals('; note'#13#10'[Fiscal]'#13#10';Enabled=NO'#13#10#13#10'Enabled=YES'#13#10'PfxFile=C:\a=b.pfx'#13#10'[Other]'#13#10'Enabled=X'#13#10,
    TQueryModeUtil.SetIniValue('; note'#13#10'[Fiscal]'#13#10';Enabled=NO'#13#10#13#10'Enabled='#13#10'PfxFile=C:\a=b.pfx'#13#10'[Other]'#13#10'Enabled=X'#13#10,
      'Fiscal', 'Enabled', 'YES'));
end;

procedure TQueryModeUtilTest.IniMissingKeyGoesIntoItsSection;
begin
  AssertEquals('[Fiscal]'#13#10'Environment=production'#13#10'UF=SP'#13#10'[Other]'#13#10'Environment=x',
    TQueryModeUtil.SetIniValue('[Fiscal]'#13#10'UF=SP'#13#10'[Other]'#13#10'Environment=x', 'Fiscal', 'Environment', 'production'));
end;

procedure TQueryModeUtilTest.IniMissingSectionIsAdded;
begin
  AssertEquals('[Fiscal]'#13#10'Enabled=NO'#13#10, TQueryModeUtil.SetIniValue('', 'Fiscal', 'Enabled', 'NO'));
  AssertEquals('[Other]'#13#10'A=1'#13#10'[Fiscal]'#13#10'Enabled=NO'#13#10, TQueryModeUtil.SetIniValue('[Other]'#13#10'A=1', 'Fiscal', 'Enabled', 'NO'));
end;

procedure TQueryModeUtilTest.IniKeepsLineEndings;
begin
  AssertEquals('[Fiscal]'#10'Environment=production'#10'UF=SP'#10, TQueryModeUtil.SetIniValue('[Fiscal]'#10'UF=SP'#10, 'Fiscal', 'Environment', 'production'));
end;

procedure TQueryModeUtilTest.IniOnlyFirstSectionCounts;
begin
  AssertEquals('[Fiscal]'#13#10'Enabled=YES'#13#10'UF=SP'#13#10'[Fiscal]'#13#10'Enabled=NO',
    TQueryModeUtil.SetIniValue('[Fiscal]'#13#10'UF=SP'#13#10'[Fiscal]'#13#10'Enabled=NO', 'Fiscal', 'Enabled', 'YES'));
end;

procedure TQueryModeUtilTest.EnvironmentValueIsWhatTheProgramReads;
var
  Values: TFiscalValues;
  Environment: TFiscalEnvironment;
begin
  Values:=Default(TFiscalValues);
  Values.FileFound:=True;
  Values.Enabled:='YES';

  for Environment in [feHomologation, feProduction] do
  begin
    Values.Environment:=TQueryModeUtil.EnvironmentValue(Environment);

    AssertTrue(TFiscalUtil.ParseFiscalConfig(Values).Environment = Environment);
  end;
end;

procedure TQueryModeUtilTest.NeedsActiveEnterpriseWithCertificate;
var
  Expired: TRegisteredEnterprises;
begin
  AssertEquals('', TQueryModeUtil.EnterprisesProblem(Enterprises(2, 2, 1), True));
  AssertTrue(TQueryModeUtil.EnterprisesProblem(Enterprises(0, 0, 0), True) <> '');
  AssertTrue(TQueryModeUtil.EnterprisesProblem(Enterprises(3, 0, 0), True) <> '');

  Expired:=Enterprises(1, 1, 0);
  Expired.CertificateProblem:='O certificado venceu em 01/01/2026.';
  AssertTrue(Pos(Expired.CertificateProblem, TQueryModeUtil.EnterprisesProblem(Expired, True)) > 0);

  AssertTrue(TQueryModeUtil.EnterprisesProblem(Default(TRegisteredEnterprises), True) <> '');
end;

procedure TQueryModeUtilTest.ProblemSaysWhichDatabase;
begin
  AssertTrue(Pos('desligue a consulta', TQueryModeUtil.EnterprisesProblem(Enterprises(0, 0, 0), False)) > 0);
  AssertEquals(0, Pos('desligue a consulta', TQueryModeUtil.EnterprisesProblem(Enterprises(0, 0, 0), True)));
end;

procedure TQueryModeUtilTest.SameModeIsNotSavedAgain;
begin
  AssertTrue(TQueryModeUtil.IsSameMode(Session(feProduction), Config(feProduction), feProduction));
  AssertTrue(TQueryModeUtil.IsSameMode(Session(feProduction), Config(feDisabled), feDisabled));
  AssertFalse(TQueryModeUtil.IsSameMode(Session(feProduction), Config(feProduction), feDisabled));
  AssertFalse(TQueryModeUtil.IsSameMode(Session(feDisabled), Config(feDisabled), feProduction));
end;

procedure TQueryModeUtilTest.BlockedModeCanBeSavedAgain;
begin
  AssertFalse(TQueryModeUtil.IsSameMode(Session(feHomologation, 'O banco não foi encontrado.'), Config(feHomologation), feHomologation));
end;

procedure TQueryModeUtilTest.ChangeOnlyWorksAfterReopening;
var
  Before, After: TFiscalEnvironment;
begin
  for Before in TFiscalEnvironment do
  begin
    for After in [feHomologation, feProduction] do
    begin
      AssertEquals(Before = After, TFiscalUtil.QueryProblem(Session(Before), Config(After)) = '');
      AssertEquals(Before <> After, Pos('Feche e abra', TQueryModeUtil.SavedText(Session(Before), Config(After))) > 0);
      AssertEquals(Before <> After, Pos('REABRA', TFiscalUtil.EnvironmentStatus(Session(Before), Config(After))) > 0);
    end;
  end;
end;

procedure TQueryModeUtilTest.DisablingWorksAtOnce;
var
  Before: TFiscalEnvironment;
begin
  for Before in TFiscalEnvironment do
  begin
    AssertTrue(TFiscalUtil.QueryProblem(Session(Before), Config(feDisabled)) <> '');
  end;

  AssertEquals('DESATIVADO (HOMOLOGAÇÃO)', TFiscalUtil.EnvironmentStatus(Session(feHomologation), Config(feDisabled)));
  AssertTrue(Pos('banco de testes', TQueryModeUtil.SavedText(Session(feHomologation), Config(feDisabled))) > 0);
  AssertEquals('DESATIVADO', TFiscalUtil.EnvironmentStatus(Session(feProduction), Config(feDisabled)));
end;

procedure TQueryModeUtilTest.CurrentModeIsShown;
begin
  AssertEquals('Situação atual: Desligada.', TQueryModeUtil.CurrentModeText(Session(feDisabled), Config(feDisabled)));
  AssertEquals('Situação atual: Produção.', TQueryModeUtil.CurrentModeText(Session(feProduction), Config(feProduction)));
  AssertTrue(Pos('reaberto', TQueryModeUtil.CurrentModeText(Session(feDisabled), Config(feProduction))) > 0);
  AssertTrue(Pos('Falta o banco.', TQueryModeUtil.CurrentModeText(Session(feHomologation, 'Falta o banco.'), Config(feHomologation))) > 0);
end;

initialization
  RegisterTest(TQueryModeUtilTest);

end.
