unit UFiscalRulesTest;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, UFiscalRules, USecureSettings;

type

  { TFiscalRulesTest }

  TFiscalRulesTest = class(TTestCase)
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
    procedure OnlyEnabledSimAllows;
    procedure InvalidEnvironmentIsDisabled;
    procedure HomologationIsRead;
    procedure ProductionIsRead;
    procedure EmptyOptionalKeysUseDefaults;
    procedure OptionalKeysAreRespected;
    procedure InvalidOptionalKeysAreDisabled;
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

procedure TFiscalRulesTest.WriteText(const AName: String; const ALines: array of String);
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

procedure TFiscalRulesTest.WriteFiscal(const AEnabled, AEnvironment: String);
begin
  WriteText('fiscal.ini', ['[Fiscal]', 'Habilitado=' + AEnabled, 'Ambiente=' + AEnvironment, 'UF=', 'TimeoutMS=60000', 'ArquivoPFX=']);
end;

procedure TFiscalRulesTest.WriteConnection(const AHost, AProduction, AHomologation: String);
begin
  WriteText('firebirdconnection.ini', ['[Config]', 'DatabaseName=' + AProduction, 'DatabaseNameHomologacao=' + AHomologation, 'HostName=' + AHost]);
end;

function TFiscalRulesTest.Config: TFiscalConfig;
begin
  Result:=ReadFiscalConfig(FFolder + 'fiscal.ini');
end;

function TFiscalRulesTest.Session: TFiscalSession;
begin
  Result:=ReadFiscalSession(FFolder + 'fiscal.ini', FFolder + 'firebirdconnection.ini');
end;

procedure TFiscalRulesTest.CheckDisabled(const AMessage: String);
begin
  AssertTrue(AMessage, Config.Environment = feDisabled);
  AssertTrue(AMessage + ': sem motivo', Config.Problem <> '');
  AssertTrue(AMessage + ': consulta liberada', QueryProblem(Session, Config) <> '');
end;

procedure TFiscalRulesTest.SetUp;
begin
  FFolder:=IncludeTrailingPathDelimiter(GetTempFileName(GetTempDir(False), 'fis') + '.d');
  ForceDirectories(FFolder);

  WriteText('prod.fdb', ['producao']);
  WriteText('hom.fdb', ['homologacao']);
  WriteConnection('localhost', FFolder + 'prod.fdb', FFolder + 'hom.fdb');
end;

procedure TFiscalRulesTest.TearDown;
begin
  DeleteFile(FFolder + 'fiscal.ini');
  DeleteFile(FFolder + 'firebirdconnection.ini');
  DeleteFile(FFolder + 'prod.fdb');
  DeleteFile(FFolder + 'hom.fdb');
  RemoveDir(ExcludeTrailingPathDelimiter(FFolder));
  DeleteFile(ChangeFileExt(ExcludeTrailingPathDelimiter(FFolder), ''));
end;

procedure TFiscalRulesTest.MissingFileIsDisabled;
begin
  CheckDisabled('sem arquivo');
end;

procedure TFiscalRulesTest.EmptyFileIsDisabled;
begin
  WriteText('fiscal.ini', []);

  CheckDisabled('arquivo vazio');
end;

procedure TFiscalRulesTest.OnlyEnabledSimAllows;
begin
  WriteFiscal('NAO', 'homologacao');
  CheckDisabled('NAO em homologacao');

  WriteFiscal('NAO', 'producao');
  CheckDisabled('NAO em producao');

  WriteFiscal('', 'producao');
  CheckDisabled('vazio');

  WriteFiscal('1', 'producao');
  CheckDisabled('1');
end;

procedure TFiscalRulesTest.InvalidEnvironmentIsDisabled;
begin
  WriteFiscal('SIM', '');
  CheckDisabled('ambiente vazio');

  WriteFiscal('SIM', 'teste');
  CheckDisabled('ambiente desconhecido');

  WriteText('fiscal.ini', ['[Fiscal]', 'Habilitado=SIM']);
  CheckDisabled('sem a chave');
end;

procedure TFiscalRulesTest.HomologationIsRead;
begin
  WriteFiscal('SIM', 'homologacao');

  AssertTrue(Config.Environment = feHomologation);
  AssertEquals('', QueryProblem(Session, Config));
end;

procedure TFiscalRulesTest.ProductionIsRead;
begin
  WriteFiscal('SIM', 'producao');

  AssertTrue(Config.Environment = feProduction);
  AssertEquals('', QueryProblem(Session, Config));
end;

procedure TFiscalRulesTest.EmptyOptionalKeysUseDefaults;
begin
  WriteFiscal('SIM', 'homologacao');

  AssertEquals('SP', Config.UF);
  AssertEquals(60000, Config.TimeoutMS);
  AssertEquals('', Config.PfxPath);
end;

procedure TFiscalRulesTest.OptionalKeysAreRespected;
begin
  WriteText('fiscal.ini', ['[Fiscal]', 'Habilitado=SIM', 'Ambiente=homologacao', 'UF=mg', 'TimeoutMS=5000', 'ArquivoPFX=' + FFolder + 'prod.fdb']);

  AssertEquals('MG', Config.UF);
  AssertEquals(5000, Config.TimeoutMS);
  AssertEquals(FFolder + 'prod.fdb', Config.PfxPath);
end;

procedure TFiscalRulesTest.InvalidOptionalKeysAreDisabled;
begin
  WriteText('fiscal.ini', ['[Fiscal]', 'Habilitado=SIM', 'Ambiente=homologacao', 'UF=XX']);
  CheckDisabled('UF');

  WriteText('fiscal.ini', ['[Fiscal]', 'Habilitado=SIM', 'Ambiente=homologacao', 'TimeoutMS=abc']);
  CheckDisabled('TimeoutMS');

  WriteText('fiscal.ini', ['[Fiscal]', 'Habilitado=SIM', 'Ambiente=homologacao', 'ArquivoPFX=' + FFolder + 'nao-existe.pfx']);
  CheckDisabled('ArquivoPFX');
end;

procedure TFiscalRulesTest.DisabledOpensProductionDatabase;
begin
  WriteFiscal('NAO', 'homologacao');

  AssertEquals(FFolder + 'prod.fdb', Session.DatabaseName);
end;

procedure TFiscalRulesTest.ProductionOpensProductionDatabase;
begin
  WriteFiscal('SIM', 'producao');
  WriteConnection('localhost', FFolder + 'prod.fdb', '');

  AssertEquals(FFolder + 'prod.fdb', Session.DatabaseName);
  AssertEquals('', QueryProblem(Session, Config));
end;

procedure TFiscalRulesTest.HomologationOpensItsDatabase;
begin
  WriteFiscal('SIM', 'homologacao');

  AssertEquals(FFolder + 'hom.fdb', Session.DatabaseName);
end;

procedure TFiscalRulesTest.HomologationWithoutKeyIsBlocked;
begin
  WriteFiscal('SIM', 'homologacao');
  WriteConnection('localhost', FFolder + 'prod.fdb', '');

  AssertTrue(QueryProblem(Session, Config) <> '');
  AssertEquals(FFolder + 'prod.fdb', Session.DatabaseName);
end;

procedure TFiscalRulesTest.HomologationWithoutFileIsBlocked;
begin
  WriteFiscal('SIM', 'homologacao');
  WriteConnection('localhost', FFolder + 'prod.fdb', FFolder + 'nao-existe.fdb');

  AssertTrue(QueryProblem(Session, Config) <> '');
  AssertEquals(FFolder + 'prod.fdb', Session.DatabaseName);
end;

procedure TFiscalRulesTest.HomologationWithSameDatabaseIsBlocked;
begin
  WriteFiscal('SIM', 'homologacao');

  WriteConnection('localhost', FFolder + 'prod.fdb', FFolder + 'prod.fdb');
  AssertTrue('mesmo texto', QueryProblem(Session, Config) <> '');

  WriteConnection('localhost', FFolder + 'prod.fdb', FFolder + '.\PROD.fdb');
  AssertTrue('outro texto', QueryProblem(Session, Config) <> '');
  AssertEquals(FFolder + 'prod.fdb', Session.DatabaseName);
end;

procedure TFiscalRulesTest.HomologationWithoutComparisonIsBlocked;
begin
  WriteFiscal('SIM', 'homologacao');

  WriteConnection('localhost', 'apelido', FFolder + 'hom.fdb');
  AssertTrue('apelido', QueryProblem(Session, Config) <> '');

  WriteConnection('outro-servidor', FFolder + 'prod.fdb', FFolder + 'hom.fdb');
  AssertTrue('outro servidor', QueryProblem(Session, Config) <> '');
end;

procedure TFiscalRulesTest.ChangedEnvironmentIsBlocked;
var
  Opened: TFiscalSession;
begin
  WriteFiscal('SIM', 'homologacao');
  Opened:=Session;
  WriteFiscal('SIM', 'producao');
  AssertTrue('homologacao para producao', QueryProblem(Opened, Config) <> '');

  Opened:=Session;
  WriteFiscal('SIM', 'homologacao');
  AssertTrue('producao para homologacao', QueryProblem(Opened, Config) <> '');

  WriteFiscal('NAO', 'homologacao');
  Opened:=Session;
  WriteFiscal('SIM', 'homologacao');
  AssertTrue('ativado com o programa aberto', QueryProblem(Opened, Config) <> '');
end;

procedure TFiscalRulesTest.DisabledWhileOpenIsBlocked;
var
  Opened: TFiscalSession;
begin
  WriteFiscal('SIM', 'producao');
  Opened:=Session;
  AssertEquals('', QueryProblem(Opened, Config));

  WriteFiscal('NAO', 'producao');
  AssertTrue(QueryProblem(Opened, Config) <> '');
  AssertEquals('DESATIVADO', EnvironmentStatus(Opened, Config));
end;

procedure TFiscalRulesTest.StatusNames;
var
  Opened: TFiscalSession;
begin
  WriteFiscal('SIM', 'homologacao');
  Opened:=Session;
  AssertEquals('HOMOLOGAÇÃO', EnvironmentStatus(Opened, Config));

  WriteFiscal('SIM', 'producao');
  AssertEquals('PRODUÇÃO - REABRA O PROGRAMA', EnvironmentStatus(Opened, Config));
  AssertEquals('PRODUÇÃO', EnvironmentStatus(Session, Config));
end;

initialization
  RegisterTest(TFiscalRulesTest);

end.
