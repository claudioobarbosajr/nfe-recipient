unit UFiscalUtilTest;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, UFiscalUtil, USecureSettingsUtil;

type

  { TFiscalUtilTest }

  TFiscalUtilTest = class(TTestCase)
  private
    FFolder: String;

    procedure WriteText(const AName: String; const ALines: array of String);
    procedure WriteFiscal(const AEnabled, AEnvironment: String);
    procedure WriteConnection(const AHost, AProduction, AHomologation: String);

    function Config: TFiscalConfig;
    function Session: TFiscalSession;

    procedure CheckDisabled(const AMessage: String);

  protected
    procedure SetUp; override;
    procedure TearDown; override;

  published
    procedure MissingFileIsDisabled;
    procedure EmptyFileIsDisabled;
    procedure OnlyEnabledYesAllows;
    procedure InvalidEnvironmentIsDisabled;
    procedure HomologationIsRead;
    procedure ProductionIsRead;
    procedure EmptyOptionalKeysUseDefaults;
    procedure OptionalKeysAreRespected;
    procedure InvalidOptionalKeysAreDisabled;
    procedure MissingPfxFileDoesNotDisable;
    procedure DisabledOpensProductionDatabase;
    procedure ProductionOpensProductionDatabase;
    procedure HomologationOpensItsDatabase;
    procedure HomologationWithoutKeyIsBlocked;
    procedure HomologationWithoutFileIsBlocked;
    procedure HomologationWithSameDatabaseIsBlocked;
    procedure HomologationWithoutComparisonIsBlocked;
    procedure ChangedEnvironmentIsBlocked;
    procedure DisabledWhileOpenIsBlocked;
    procedure StatusNames;
  end;

implementation

procedure TFiscalUtilTest.WriteText(const AName: String; const ALines: array of String);
var
  List: TStringList;
begin
  List:=TStringList.Create;
  try
    List.AddStrings(ALines);
    List.SaveToFile(FFolder + AName);
  finally
    List.Free;
  end;
end;

procedure TFiscalUtilTest.WriteFiscal(const AEnabled, AEnvironment: String);
begin
  WriteText('fiscal.ini', ['[Fiscal]', 'Enabled=' + AEnabled, 'Environment=' + AEnvironment, 'UF=', 'TimeoutMS=60000', 'PfxFile=']);
end;

procedure TFiscalUtilTest.WriteConnection(const AHost, AProduction, AHomologation: String);
begin
  WriteText('firebirdconnection.ini', ['[Config]', 'DatabaseName=' + AProduction, 'DatabaseNameHomologation=' + AHomologation, 'HostName=' + AHost]);
end;

function TFiscalUtilTest.Config: TFiscalConfig;
begin
  Result:=TSecureSettingsUtil.ReadFiscalConfig(FFolder + 'fiscal.ini');
end;

function TFiscalUtilTest.Session: TFiscalSession;
begin
  Result:=TSecureSettingsUtil.ReadFiscalSession(FFolder + 'fiscal.ini', FFolder + 'firebirdconnection.ini');
end;

procedure TFiscalUtilTest.CheckDisabled(const AMessage: String);
begin
  AssertTrue(AMessage, Config.Environment = feDisabled);
  AssertTrue(AMessage + ': sem motivo', Config.Problem <> '');
  AssertTrue(AMessage + ': consulta liberada', TFiscalUtil.QueryProblem(Session, Config) <> '');
end;

procedure TFiscalUtilTest.SetUp;
begin
  FFolder:=IncludeTrailingPathDelimiter(GetTempFileName(GetTempDir(False), 'fis') + '.d');
  ForceDirectories(FFolder);

  WriteText('prod.fdb', ['production']);
  WriteText('hom.fdb', ['homologation']);
  WriteConnection('localhost', FFolder + 'prod.fdb', FFolder + 'hom.fdb');
end;

procedure TFiscalUtilTest.TearDown;
begin
  DeleteFile(FFolder + 'fiscal.ini');
  DeleteFile(FFolder + 'firebirdconnection.ini');
  DeleteFile(FFolder + 'prod.fdb');
  DeleteFile(FFolder + 'hom.fdb');
  RemoveDir(ExcludeTrailingPathDelimiter(FFolder));
  DeleteFile(ChangeFileExt(ExcludeTrailingPathDelimiter(FFolder), ''));
end;

procedure TFiscalUtilTest.MissingFileIsDisabled;
begin
  CheckDisabled('sem arquivo');
end;

procedure TFiscalUtilTest.EmptyFileIsDisabled;
begin
  WriteText('fiscal.ini', []);

  CheckDisabled('arquivo vazio');
end;

procedure TFiscalUtilTest.OnlyEnabledYesAllows;
begin
  WriteFiscal('NO', 'homologation');
  CheckDisabled('NAO em homologacao');

  WriteFiscal('NO', 'production');
  CheckDisabled('NAO em producao');

  WriteFiscal('', 'production');
  CheckDisabled('vazio');

  WriteFiscal('1', 'production');
  CheckDisabled('1');
end;

procedure TFiscalUtilTest.InvalidEnvironmentIsDisabled;
begin
  WriteFiscal('YES', '');
  CheckDisabled('ambiente vazio');

  WriteFiscal('YES', 'teste');
  CheckDisabled('ambiente desconhecido');

  WriteText('fiscal.ini', ['[Fiscal]', 'Enabled=YES']);
  CheckDisabled('sem a chave');
end;

procedure TFiscalUtilTest.HomologationIsRead;
begin
  WriteFiscal('YES', 'homologation');

  AssertTrue(Config.Environment = feHomologation);
  AssertEquals('', TFiscalUtil.QueryProblem(Session, Config));
end;

procedure TFiscalUtilTest.ProductionIsRead;
begin
  WriteFiscal('YES', 'production');

  AssertTrue(Config.Environment = feProduction);
  AssertEquals('', TFiscalUtil.QueryProblem(Session, Config));
end;

procedure TFiscalUtilTest.EmptyOptionalKeysUseDefaults;
begin
  WriteFiscal('YES', 'homologation');

  AssertEquals('SP', Config.UF);
  AssertEquals(60000, Config.TimeoutMS);
  AssertEquals('', Config.PfxPath);
end;

procedure TFiscalUtilTest.OptionalKeysAreRespected;
begin
  WriteText('fiscal.ini', ['[Fiscal]', 'Enabled=YES', 'Environment=homologation', 'UF=mg', 'TimeoutMS=5000', 'PfxFile=' + FFolder + 'prod.fdb']);

  AssertEquals('MG', Config.UF);
  AssertEquals(5000, Config.TimeoutMS);
  AssertEquals(FFolder + 'prod.fdb', Config.PfxPath);
end;

procedure TFiscalUtilTest.InvalidOptionalKeysAreDisabled;
begin
  WriteText('fiscal.ini', ['[Fiscal]', 'Enabled=YES', 'Environment=homologation', 'UF=XX']);
  CheckDisabled('UF');

  WriteText('fiscal.ini', ['[Fiscal]', 'Enabled=YES', 'Environment=homologation', 'TimeoutMS=abc']);
  CheckDisabled('TimeoutMS');
end;

procedure TFiscalUtilTest.MissingPfxFileDoesNotDisable;
begin
  WriteText('fiscal.ini', ['[Fiscal]', 'Enabled=YES', 'Environment=homologation', 'PfxFile=' + FFolder + 'missing.pfx']);

  AssertTrue(Config.Environment = feHomologation);
  AssertEquals(FFolder + 'missing.pfx', Config.PfxPath);
  AssertEquals('', TFiscalUtil.QueryProblem(Session, Config));
end;

procedure TFiscalUtilTest.DisabledOpensProductionDatabase;
begin
  WriteFiscal('NO', 'homologation');

  AssertEquals(FFolder + 'prod.fdb', Session.DatabaseName);
end;

procedure TFiscalUtilTest.ProductionOpensProductionDatabase;
begin
  WriteFiscal('YES', 'production');
  WriteConnection('localhost', FFolder + 'prod.fdb', '');

  AssertEquals(FFolder + 'prod.fdb', Session.DatabaseName);
  AssertEquals('', TFiscalUtil.QueryProblem(Session, Config));
end;

procedure TFiscalUtilTest.HomologationOpensItsDatabase;
begin
  WriteFiscal('YES', 'homologation');

  AssertEquals(FFolder + 'hom.fdb', Session.DatabaseName);
end;

procedure TFiscalUtilTest.HomologationWithoutKeyIsBlocked;
begin
  WriteFiscal('YES', 'homologation');
  WriteConnection('localhost', FFolder + 'prod.fdb', '');

  AssertTrue(TFiscalUtil.QueryProblem(Session, Config) <> '');
  AssertEquals(FFolder + 'prod.fdb', Session.DatabaseName);
end;

procedure TFiscalUtilTest.HomologationWithoutFileIsBlocked;
begin
  WriteFiscal('YES', 'homologation');
  WriteConnection('localhost', FFolder + 'prod.fdb', FFolder + 'nao-existe.fdb');

  AssertTrue(TFiscalUtil.QueryProblem(Session, Config) <> '');
  AssertEquals(FFolder + 'prod.fdb', Session.DatabaseName);
end;

procedure TFiscalUtilTest.HomologationWithSameDatabaseIsBlocked;
begin
  WriteFiscal('YES', 'homologation');

  WriteConnection('localhost', FFolder + 'prod.fdb', FFolder + 'prod.fdb');
  AssertTrue('same text', TFiscalUtil.QueryProblem(Session, Config) <> '');

  WriteConnection('localhost', FFolder + 'prod.fdb', FFolder + '.\PROD.fdb');
  AssertTrue('different text', TFiscalUtil.QueryProblem(Session, Config) <> '');
  AssertEquals(FFolder + 'prod.fdb', Session.DatabaseName);
end;

procedure TFiscalUtilTest.HomologationWithoutComparisonIsBlocked;
begin
  WriteFiscal('YES', 'homologation');

  WriteConnection('localhost', 'apelido', FFolder + 'hom.fdb');
  AssertTrue('alias', TFiscalUtil.QueryProblem(Session, Config) <> '');

  WriteConnection('outro-servidor', FFolder + 'prod.fdb', FFolder + 'hom.fdb');
  AssertTrue('another server', TFiscalUtil.QueryProblem(Session, Config) <> '');
end;

procedure TFiscalUtilTest.ChangedEnvironmentIsBlocked;
var
  Opened: TFiscalSession;
begin
  WriteFiscal('YES', 'homologation');
  Opened:=Session;
  WriteFiscal('YES', 'production');
  AssertTrue('homologation to production', TFiscalUtil.QueryProblem(Opened, Config) <> '');

  Opened:=Session;
  WriteFiscal('YES', 'homologation');
  AssertTrue('production to homologation', TFiscalUtil.QueryProblem(Opened, Config) <> '');

  WriteFiscal('NO', 'homologation');
  Opened:=Session;
  WriteFiscal('YES', 'homologation');
  AssertTrue('enabled while the program is open', TFiscalUtil.QueryProblem(Opened, Config) <> '');
end;

procedure TFiscalUtilTest.DisabledWhileOpenIsBlocked;
var
  Opened: TFiscalSession;
begin
  WriteFiscal('YES', 'production');
  Opened:=Session;
  AssertEquals('', TFiscalUtil.QueryProblem(Opened, Config));

  WriteFiscal('NO', 'production');
  AssertTrue(TFiscalUtil.QueryProblem(Opened, Config) <> '');
  AssertEquals('DESATIVADO', TFiscalUtil.EnvironmentStatus(Opened, Config));
end;

procedure TFiscalUtilTest.StatusNames;
var
  Opened: TFiscalSession;
begin
  WriteFiscal('YES', 'homologation');
  Opened:=Session;
  AssertEquals('HOMOLOGAÇÃO', TFiscalUtil.EnvironmentStatus(Opened, Config));

  WriteFiscal('YES', 'production');
  AssertEquals('PRODUÇÃO - REABRA O PROGRAMA', TFiscalUtil.EnvironmentStatus(Opened, Config));
  AssertEquals('PRODUÇÃO', TFiscalUtil.EnvironmentStatus(Session, Config));
end;

initialization
  RegisterTest(TFiscalUtilTest);

end.
