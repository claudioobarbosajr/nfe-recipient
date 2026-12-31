unit USetupRulesTest;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, USetupRules, UPasswordHash;

type

  { TSetupRulesTest }

  TSetupRulesTest = class(TTestCase)
  private
    function ReadyState: TSetupState;
    function ReadyReport: TDatabaseReport;
    function Access(const AHost, ADatabase, AUser, APassword: String): TDatabaseAccess;

  published
    procedure ReadyInstallationStarts;
    procedure AnythingMissingStopsStart;
    procedure CurrentPasswordOnlyWhenReadable;
    procedure EmbeddedNeedsRegisteredPassword;
    procedure EmbeddedOnlyWithEngineAndWithoutServer;
    procedure PasswordHash;
    procedure NewPassword;
    procedure AccessNeedsServerAndCredentials;
    procedure OtherDatabasesAreRefused;
    procedure MissingDatabaseIsNotAProblem;
    procedure RelativeDatabaseName;
    procedure ShortNameOnlyInsideDataFolder;
    procedure DataPath;

  end;

implementation

const
  DATA = 'C:\Dados\ManifestoNFe\';

function TSetupRulesTest.ReadyState: TSetupState;
begin
  Result:=Default(TSetupState);
  Result.Login:=ssReady;
  Result.DatabaseUser:=ssReady;
  Result.DatabasePassword:=ssReady;
  Result.HasDatabaseName:=True;
  Result.Database:=dsReady;
end;

function TSetupRulesTest.ReadyReport: TDatabaseReport;
begin
  Result:=Default(TDatabaseReport);
  Result.Status:=dsReady;
  Result.IsManifestDatabase:=True;
  Result.Version:=SCHEMA_VERSION;
end;

function TSetupRulesTest.Access(const AHost, ADatabase, AUser, APassword: String): TDatabaseAccess;
begin
  Result:=Default(TDatabaseAccess);
  Result.HostName:=AHost;
  Result.DatabaseName:=ADatabase;
  Result.UserName:=AUser;
  Result.Password:=APassword;
end;

procedure TSetupRulesTest.ReadyInstallationStarts;
begin
  AssertTrue(CanStart(ReadyState));
end;

procedure TSetupRulesTest.AnythingMissingStopsStart;
var
  State: TSetupState;
begin
  State:=ReadyState;
  State.Login:=ssMissing;
  AssertFalse('senha de entrada', CanStart(State));
  AssertTrue(SetupReason(State) <> '');

  State:=ReadyState;
  State.DatabaseUser:=ssUnreadable;
  AssertFalse('usuário do banco', CanStart(State));
  AssertTrue(Pos('outro usuário', SetupReason(State)) > 0);

  State:=ReadyState;
  State.DatabasePassword:=ssMissing;
  AssertFalse('senha do banco', CanStart(State));

  State:=ReadyState;
  State.HasDatabaseName:=False;
  AssertFalse('nome do banco', CanStart(State));

  State:=ReadyState;
  State.Database:=dsMissing;
  AssertFalse('banco', CanStart(State));

  State:=ReadyState;
  State.Database:=dsFailed;
  State.DatabaseProblem:='problema';
  AssertFalse('banco com erro', CanStart(State));
  AssertEquals('problema', SetupReason(State));
end;

procedure TSetupRulesTest.CurrentPasswordOnlyWhenReadable;
var
  State: TSetupState;
begin
  State:=ReadyState;
  State.Database:=dsMissing;
  AssertTrue('com senha de entrada, pede a atual', NeedsCurrentPassword(State, False));

  State.Login:=ssMissing;
  AssertFalse(NeedsCurrentPassword(State, False));

  State.Login:=ssUnreadable;
  AssertFalse(NeedsCurrentPassword(State, False));
end;

procedure TSetupRulesTest.EmbeddedNeedsRegisteredPassword;
var
  State: TSetupState;
begin
  State:=ReadyState;
  State.Embedded:=True;
  State.Login:=ssMissing;
  State.HasData:=True;
  State.HasAccessKey:=True;
  AssertTrue('senha registrada no banco', NeedsCurrentPassword(State, True));
  AssertFalse('com servidor, a prova é o acesso ao banco', NeedsCurrentPassword(State, False));
  AssertEquals('', EmbeddedProblem(State));

  State.HasAccessKey:=False;
  AssertTrue('dados sem senha registrada', EmbeddedProblem(State) <> '');

  State.HasData:=False;
  AssertEquals('banco vazio', '', EmbeddedProblem(State));
  AssertFalse(NeedsCurrentPassword(State, True));
end;

procedure TSetupRulesTest.EmbeddedOnlyWithEngineAndWithoutServer;
begin
  AssertTrue(IsEmbedded('', True));
  AssertFalse('instalação antiga', IsEmbedded('', False));
  AssertFalse('com servidor', IsEmbedded('localhost', True));
end;

procedure TSetupRulesTest.PasswordHash;
var
  Hash: String;
begin
  Hash:=HashPassword('SENHA-FICTICIA');

  AssertTrue('não guarda a senha', Pos('FICTICIA', Hash) = 0);
  AssertTrue('cabe no campo', Length(Hash) <= 200);
  AssertTrue(IsPasswordOf('SENHA-FICTICIA', Hash));
  AssertFalse('outra senha', IsPasswordOf('SENHA-FICTICIB', Hash));
  AssertFalse('vazia', IsPasswordOf('', Hash));
  AssertFalse('registro vazio', IsPasswordOf('SENHA-FICTICIA', ''));
  AssertFalse('registro inválido', IsPasswordOf('SENHA-FICTICIA', '1:ZZ:00'));
  AssertTrue('cada registro é diferente', HashPassword('SENHA-FICTICIA') <> Hash);
end;

procedure TSetupRulesTest.NewPassword;
begin
  AssertEquals('', NewPasswordProblem('SENHA1', 'SENHA1'));
  AssertTrue('vazia', NewPasswordProblem('', '') <> '');
  AssertTrue('curta', NewPasswordProblem('ABCDE', 'ABCDE') <> '');
  AssertTrue('diferente', NewPasswordProblem('SENHA1', 'SENHA2') <> '');
  AssertTrue('espaço', NewPasswordProblem(' SENHA1', ' SENHA1') <> '');
end;

procedure TSetupRulesTest.AccessNeedsServerAndCredentials;
begin
  AssertEquals('', AccessProblem(Access('localhost', 'database.fdb', 'usuario', 'senha')));

  AssertTrue('servidor', AccessProblem(Access(' ', 'database.fdb', 'usuario', 'senha')) <> '');
  AssertTrue('banco', AccessProblem(Access('localhost', '', 'usuario', 'senha')) <> '');
  AssertTrue('usuário', AccessProblem(Access('localhost', 'database.fdb', '', 'senha')) <> '');
  AssertTrue('senha', AccessProblem(Access('localhost', 'database.fdb', 'usuario', '')) <> '');
end;

procedure TSetupRulesTest.OtherDatabasesAreRefused;
var
  Report: TDatabaseReport;
begin
  AssertEquals('', ReportProblem(ReadyReport));

  Report:=ReadyReport;
  Report.IsManifestDatabase:=False;
  AssertTrue('outro sistema', ReportProblem(Report) <> '');

  Report:=ReadyReport;
  Report.Version:=SCHEMA_VERSION + 1;
  AssertTrue('versão mais nova', ReportProblem(Report) <> '');

  Report:=ReadyReport;
  Report.Version:=0;
  AssertEquals('banco de antes da tabela de versão', '', ReportProblem(Report));

  Report:=ReadyReport;
  Report.Status:=dsFailed;
  Report.Problem:='falhou';
  AssertEquals('falhou', ReportProblem(Report));
end;

procedure TSetupRulesTest.MissingDatabaseIsNotAProblem;
var
  Report: TDatabaseReport;
begin
  Report:=Default(TDatabaseReport);
  Report.Status:=dsMissing;

  AssertEquals('', ReportProblem(Report));
  AssertTrue(Pos('criado vazio', ReportText(Report)) > 0);
end;

procedure TSetupRulesTest.RelativeDatabaseName;
begin
  AssertEquals(DATA + 'database.fdb', ResolveDatabaseName('localhost', 'database.fdb', DATA));
  AssertEquals('D:\x\a.fdb', ResolveDatabaseName('localhost', 'D:\x\a.fdb', DATA));
  AssertEquals('apelido', ResolveDatabaseName('localhost', 'apelido', DATA));
  AssertEquals('servidor na rede', 'database.fdb', ResolveDatabaseName('servidor', 'database.fdb', DATA));
  AssertEquals('', ResolveDatabaseName('localhost', '', DATA));
end;

procedure TSetupRulesTest.ShortNameOnlyInsideDataFolder;
begin
  AssertEquals('database.fdb', ShortDatabaseName('localhost', 'c:\dados\manifestonfe\database.fdb', DATA));
  AssertEquals('D:\x\a.fdb', ShortDatabaseName('localhost', 'D:\x\a.fdb', DATA));
  AssertEquals(DATA + 'a.fdb', ShortDatabaseName('servidor', DATA + 'a.fdb', DATA));
end;

procedure TSetupRulesTest.DataPath;
begin
  AssertEquals('instalação que já existe', 'C:\bin\', ChooseDataPath('C:\bin\', 'C:\ProgramData', True));
  AssertEquals('C:\ProgramData\ManifestoNFe\', ChooseDataPath('C:\Program Files (x86)\ManifestoNFe\', 'C:\ProgramData', False));
end;

initialization
  RegisterTest(TSetupRulesTest);

end.
