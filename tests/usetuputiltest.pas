unit USetupUtilTest;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, USetupUtil, UPasswordUtil;

type

  { TSetupUtilTest }

  TSetupUtilTest = class(TTestCase)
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
    procedure DefaultDatabaseOnlyWhenEmbedded;
    procedure RelativeDatabaseName;
    procedure ShortNameOnlyInsideDataFolder;
    procedure DataPath;

  end;

implementation

const
  DATA = 'C:\Data\NFeRecipient\';

function TSetupUtilTest.ReadyState: TSetupState;
begin
  Result:=Default(TSetupState);
  Result.Login:=ssReady;
  Result.DatabaseUser:=ssReady;
  Result.DatabasePassword:=ssReady;
  Result.HasDatabaseName:=True;
  Result.Database:=dsReady;
end;

function TSetupUtilTest.ReadyReport: TDatabaseReport;
begin
  Result:=Default(TDatabaseReport);
  Result.Status:=dsReady;
  Result.IsManifestDatabase:=True;
  Result.Version:=SCHEMA_VERSION;
end;

function TSetupUtilTest.Access(const AHost, ADatabase, AUser, APassword: String): TDatabaseAccess;
begin
  Result:=Default(TDatabaseAccess);
  Result.HostName:=AHost;
  Result.DatabaseName:=ADatabase;
  Result.UserName:=AUser;
  Result.Password:=APassword;
end;

procedure TSetupUtilTest.ReadyInstallationStarts;
begin
  AssertTrue(TSetupUtil.CanStart(ReadyState));
end;

procedure TSetupUtilTest.AnythingMissingStopsStart;
var
  State: TSetupState;
begin
  State:=ReadyState;
  State.Login:=ssMissing;
  AssertFalse('login password', TSetupUtil.CanStart(State));
  AssertTrue(TSetupUtil.SetupReason(State) <> '');

  State:=ReadyState;
  State.DatabaseUser:=ssUnreadable;
  AssertFalse('database user', TSetupUtil.CanStart(State));
  AssertTrue(Pos('outro usuário', TSetupUtil.SetupReason(State)) > 0);

  State:=ReadyState;
  State.DatabasePassword:=ssMissing;
  AssertFalse('database password', TSetupUtil.CanStart(State));

  State:=ReadyState;
  State.HasDatabaseName:=False;
  AssertFalse('database name', TSetupUtil.CanStart(State));

  State:=ReadyState;
  State.Database:=dsMissing;
  AssertFalse('database', TSetupUtil.CanStart(State));

  State:=ReadyState;
  State.Database:=dsFailed;
  State.DatabaseProblem:='problem';
  AssertFalse('database with an error', TSetupUtil.CanStart(State));
  AssertEquals('problem', TSetupUtil.SetupReason(State));
end;

procedure TSetupUtilTest.CurrentPasswordOnlyWhenReadable;
var
  State: TSetupState;
begin
  State:=ReadyState;
  State.Database:=dsMissing;
  AssertTrue('with a login password, asks for the current one', TSetupUtil.NeedsCurrentPassword(State, False));

  State.Login:=ssMissing;
  AssertFalse(TSetupUtil.NeedsCurrentPassword(State, False));

  State.Login:=ssUnreadable;
  AssertFalse(TSetupUtil.NeedsCurrentPassword(State, False));
end;

procedure TSetupUtilTest.EmbeddedNeedsRegisteredPassword;
var
  State: TSetupState;
begin
  State:=ReadyState;
  State.Embedded:=True;
  State.Login:=ssMissing;
  State.HasData:=True;
  State.HasAccessKey:=True;
  AssertTrue('password stored in the database', TSetupUtil.NeedsCurrentPassword(State, True));
  AssertFalse('with a server, the proof is the database access', TSetupUtil.NeedsCurrentPassword(State, False));
  AssertEquals('', TSetupUtil.EmbeddedProblem(State));

  State.HasAccessKey:=False;
  AssertTrue('data without a stored password', TSetupUtil.EmbeddedProblem(State) <> '');

  State.HasData:=False;
  AssertEquals('empty database', '', TSetupUtil.EmbeddedProblem(State));
  AssertFalse(TSetupUtil.NeedsCurrentPassword(State, True));
end;

procedure TSetupUtilTest.EmbeddedOnlyWithEngineAndWithoutServer;
begin
  AssertTrue(TSetupUtil.IsEmbedded('', True));
  AssertFalse('old installation', TSetupUtil.IsEmbedded('', False));
  AssertFalse('with a server', TSetupUtil.IsEmbedded('localhost', True));
end;

procedure TSetupUtilTest.PasswordHash;
var
  Hash: String;
begin
  Hash:=TPasswordUtil.HashPassword('SENHA-FICTITIOUS');

  AssertTrue('does not keep the password', Pos('FICTITIOUS', Hash) = 0);
  AssertTrue('fits the field', Length(Hash) <= 200);
  AssertTrue(TPasswordUtil.IsPasswordOf('SENHA-FICTITIOUS', Hash));
  AssertFalse('another password', TPasswordUtil.IsPasswordOf('SENHA-FICTITIOUT', Hash));
  AssertFalse('empty', TPasswordUtil.IsPasswordOf('', Hash));
  AssertFalse('empty record', TPasswordUtil.IsPasswordOf('SENHA-FICTITIOUS', ''));
  AssertFalse('invalid record', TPasswordUtil.IsPasswordOf('SENHA-FICTITIOUS', '1:ZZ:00'));
  AssertTrue('each record is different', TPasswordUtil.HashPassword('SENHA-FICTITIOUS') <> Hash);
end;

procedure TSetupUtilTest.NewPassword;
begin
  AssertEquals('', TSetupUtil.NewPasswordProblem('SENHA1', 'SENHA1'));
  AssertTrue('empty', TSetupUtil.NewPasswordProblem('', '') <> '');
  AssertTrue('short', TSetupUtil.NewPasswordProblem('ABCDE', 'ABCDE') <> '');
  AssertTrue('different', TSetupUtil.NewPasswordProblem('SENHA1', 'SENHA2') <> '');
  AssertTrue('space', TSetupUtil.NewPasswordProblem(' SENHA1', ' SENHA1') <> '');
end;

procedure TSetupUtilTest.AccessNeedsServerAndCredentials;
begin
  AssertEquals('', TSetupUtil.AccessProblem(Access('localhost', 'database.fdb', 'user', 'password')));

  AssertTrue('server', TSetupUtil.AccessProblem(Access(' ', 'database.fdb', 'user', 'password')) <> '');
  AssertTrue('database', TSetupUtil.AccessProblem(Access('localhost', '', 'user', 'password')) <> '');
  AssertTrue('user', TSetupUtil.AccessProblem(Access('localhost', 'database.fdb', '', 'password')) <> '');
  AssertTrue('password', TSetupUtil.AccessProblem(Access('localhost', 'database.fdb', 'user', '')) <> '');
end;

procedure TSetupUtilTest.OtherDatabasesAreRefused;
var
  Report: TDatabaseReport;
begin
  AssertEquals('', TSetupUtil.ReportProblem(ReadyReport));

  Report:=ReadyReport;
  Report.IsManifestDatabase:=False;
  AssertTrue('another system', TSetupUtil.ReportProblem(Report) <> '');

  Report:=ReadyReport;
  Report.Version:=SCHEMA_VERSION + 1;
  AssertTrue('newer version', TSetupUtil.ReportProblem(Report) <> '');

  Report:=ReadyReport;
  Report.Version:=0;
  AssertEquals('database from before the version table', '', TSetupUtil.ReportProblem(Report));

  Report:=ReadyReport;
  Report.Status:=dsFailed;
  Report.Problem:='failed';
  AssertEquals('failed', TSetupUtil.ReportProblem(Report));
end;

procedure TSetupUtilTest.MissingDatabaseIsNotAProblem;
var
  Report: TDatabaseReport;
begin
  Report:=Default(TDatabaseReport);
  Report.Status:=dsMissing;

  AssertEquals('', TSetupUtil.ReportProblem(Report));
  AssertTrue(Pos('criado vazio', TSetupUtil.ReportText(Report)) > 0);
end;

procedure TSetupUtilTest.DefaultDatabaseOnlyWhenEmbedded;
begin
  AssertEquals('database.fdb', TSetupUtil.ChooseDatabaseName('', ' ', True));
  AssertEquals('another.fdb', TSetupUtil.ChooseDatabaseName('', ' another.fdb ', True));
  AssertEquals('without the engine', '', TSetupUtil.ChooseDatabaseName('', '', False));
  AssertEquals('with a server', '', TSetupUtil.ChooseDatabaseName('localhost', '', True));
end;

procedure TSetupUtilTest.RelativeDatabaseName;
begin
  AssertEquals(DATA + 'database.fdb', TSetupUtil.ResolveDatabaseName('localhost', 'database.fdb', DATA));
  AssertEquals('D:\x\a.fdb', TSetupUtil.ResolveDatabaseName('localhost', 'D:\x\a.fdb', DATA));
  AssertEquals('alias', TSetupUtil.ResolveDatabaseName('localhost', 'alias', DATA));
  AssertEquals('server on the network', 'database.fdb', TSetupUtil.ResolveDatabaseName('server', 'database.fdb', DATA));
  AssertEquals('', TSetupUtil.ResolveDatabaseName('localhost', '', DATA));
end;

procedure TSetupUtilTest.ShortNameOnlyInsideDataFolder;
begin
  AssertEquals('database.fdb', TSetupUtil.ShortDatabaseName('localhost', 'c:\data\nferecipient\database.fdb', DATA));
  AssertEquals('D:\x\a.fdb', TSetupUtil.ShortDatabaseName('localhost', 'D:\x\a.fdb', DATA));
  AssertEquals(DATA + 'a.fdb', TSetupUtil.ShortDatabaseName('servidor', DATA + 'a.fdb', DATA));
end;

procedure TSetupUtilTest.DataPath;
begin
  AssertEquals('existing installation', 'C:\bin\', TSetupUtil.ChooseDataPath('C:\bin\', 'C:\ProgramData', True));
  AssertEquals('C:\ProgramData\NFeRecipient\', TSetupUtil.ChooseDataPath('C:\Program Files (x86)\NFeRecipient\', 'C:\ProgramData', False));
end;

initialization
  RegisterTest(TSetupUtilTest);

end.
