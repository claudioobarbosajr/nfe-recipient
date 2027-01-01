unit UNFeManifestFlowTest;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, LCLType, fpcunit, testregistry, SQLDB, SQLScript, IBConnection, USimulatedSefaz, UFirebirdFactory, UIRepositoryProvider,
    ULogService, UNFeManifestUtil;

type

  { TParallelQuery }

  TParallelQuery = class(TThread)
  private
    FSefaz: TSimulatedSefaz;

    procedure WaitForTheOther(Sender: TObject);

  protected
    procedure Execute; override;

  public
    Problem: String;
    NewNotes: Integer;

    constructor Create(ASefaz: TSimulatedSefaz);

  end;

  { TNFeManifestFlowTest }

  TNFeManifestFlowTest = class(TTestCase)
  private
    FSefaz: TSimulatedSefaz;
    FRepository: IRepositoryProvider;
    FLogger: ILogger;

    FConnection: TIBConnection;
    FTransaction: TSQLTransaction;

    procedure Execute(const ASQL: String);
    function Value(const ASQL: String): String;
    function Count(const ASQL: String): Integer;

    procedure AddSummary(const ACNPJ: String; ANSU, ANumber: Integer; ADaysAgo: Double = 1; const AIssuer: String = 'FORNECEDOR FICTICIO');
    procedure AddFull(const ACNPJ: String; ANSU, ANumber: Integer; const AIssuer: String = 'FORNECEDOR FICTICIO');
    procedure AddEventSummary(ANSU, ANumber: Integer; const AEvent: String);
    procedure AddEvent(ANSU, ANumber: Integer; const AEvent: String; ACStat: Integer = 135);

    function Sign(const AXML: String): String;
    function SignatureProblem(const AXML: String): String;
    function SavedXML(ANumber: Integer): String;

    function Query(AID: Integer): TManifestResult;
    procedure Release(AID: Integer);
    procedure ReleaseAcknowledgments;
    procedure CheckCancelled(ANumber: Integer; AExpected: Boolean);

    procedure CheckOpenTransactions(const AName: String; AExpected: Integer);
    procedure CheckUpdate(const AName: String; AVersion: Integer; const AChanges: array of String);

    procedure CheckBlockedService(ABatchCStat, AEventCStat: Integer);
    procedure CheckNSU(AID: Integer; const ALast, AMax: String);
    procedure CheckNothingSaved(const AResult: TManifestResult; const AProblem: String);
    procedure ChangeNSU(Sender: TObject);
    procedure FailToDisconnect(Sender: TObject);

  protected
    procedure SetUp; override;
    procedure TearDown; override;

  published
    procedure SummaryIsSavedAndAcknowledgmentRegistered;
    procedure FullXMLCompletesTheSummary;
    procedure FullXMLWithoutSummaryNeedsNoAcknowledgment;
    procedure SummaryAndFullXMLTogether;
    procedure RepeatedSummaryKeepsTheFullXML;
    procedure EventsDoNotCreateNotes;
    procedure CancelledNoteGetsNoAcknowledgment;
    procedure CancellationBeforeTheNote;
    procedure CancellationAfterTheAcknowledgment;
    procedure CancellationBySubstitution;
    procedure CancelledSituationInTheNote;
    procedure OtherEventsDoNotCancel;
    procedure FailureUndoesTheCancellation;
    procedure RefusedAcknowledgmentIsNotSentAgain;
    procedure UnknownRefusalStopsAtTheThird;
    procedure OldTextXMLIsStillRead;
    procedure UpdateFromVersion2;
    procedure UpdateFromVersion3;
    procedure InterruptedUpdateContinues;
    procedure SignatureSurvivesTheDatabase;
    procedure NoDocumentsWaitsOneHour;
    procedure SeveralPages;
    procedure Rejection593SavesNothing;
    procedure Rejection656Waits;
    procedure Rejection656WithPendingDocumentsWaits;
    procedure InvalidRepliesSaveNothing;
    procedure NoteWithoutKeySavesNothing;
    procedure FailureOnANoteUndoesTheBatch;
    procedure FailureOnTheNSUUndoesTheBatch;
    procedure NSUChangedByAnotherQuery;
    procedure AcknowledgmentRejectedIsTriedAgain;
    procedure AcknowledgmentBatchRejected;
    procedure AcknowledgmentWithoutReply;
    procedure AcknowledgmentsStopWhenTheServiceIsBlocked;
    procedure AcknowledgmentsContinueAfterOneRefusal;
    procedure AcknowledgmentAlreadyRegistered;
    procedure AcknowledgmentAcceptedButNotSaved;
    procedure OldNoteIsTriedOnce;
    procedure TwoQueriesAtTheSameTimeDoNotRepeatNotes;
    procedure TwoEnterprisesDoNotMix;
    procedure CertificateOfAnotherEnterprise;
    procedure MissingPfxFileBlocksOnlyWhoUsesIt;
    procedure SessionUsesTheDefaultDatabase;
    procedure InactiveEnterprise;
    procedure SpecialCharacters;
    procedure FullXMLIsNotChanged;
    procedure AlphanumericIssuer;
    procedure OnlyHomologationAddresses;
    procedure SummaryDoesNotBringTheXML;
    procedure ReadingLeavesNoOpenTransaction;
    procedure ReadingKeepsTheStartedTransaction;
    procedure DisconnectErrorGoesToTheLog;
    procedure InsertDoesNotLoseMemory;

  end;

implementation

uses
  DateUtils, FileUtil, ACBrNFe, ACBrDFeSSL, UEnterpriseModel, UFiscalUtil, UNFeManifestModel, UTextFileService, USecureSettingsUtil, UDirectoryUtil,
    UFirebirdConnectionService, USetupUtil, USetupService, UCertificateService;

const
  CNPJ_A = '11222333000181';
  CNPJ_B = '99888777000100';

  ISSUER_CNPJ = '11222333000262';

  TEST_PASSWORD = 'fictitious-test';

  VERSION_3_VALUES = 'UPDATE NFE_MANIFEST SET CIENCIA_ATTEMPTS = 4, CIENCIA_REFUSALS = 3, CIENCIA_REFUSED = 1, ' +
    'CIENCIA_LAST_TRY = ''2026-12-24'', CIENCIA_REASON = ''596 - Prazo n'' || ASCII_CHAR(227) || ''o aceito'' WHERE NFE_KEY = ''B''';

  FAILURE = 'simulated failure';

  FAILURE_POINTS: array[0..3] of String = (
    'CREATE TABLE TEST_FAILURE (POINT VARCHAR(60) NOT NULL)',
    'CREATE EXCEPTION E_TEST ''' + FAILURE + '''',
    'CREATE TRIGGER TEST_NFE FOR NFE_MANIFEST ACTIVE BEFORE INSERT OR UPDATE POSITION 1 AS BEGIN ' +
      'IF (EXISTS(SELECT 1 FROM TEST_FAILURE WHERE POINT = NEW.NFE_KEY) OR ((NEW.EVENT_STATUS <> '''') AND ' +
      'EXISTS(SELECT 1 FROM TEST_FAILURE WHERE POINT = ''STATUS''))) THEN EXCEPTION E_TEST; END',
    'CREATE TRIGGER TEST_ENTERPRISE FOR ENTERPRISE ACTIVE BEFORE UPDATE POSITION 1 AS BEGIN ' +
      'IF (EXISTS(SELECT 1 FROM TEST_FAILURE WHERE POINT = ''NSU'')) THEN EXCEPTION E_TEST; END'
  );

var
  DatabaseCreated: Boolean = False;
  ParallelWaiting: LongInt = 0;

function DatabaseName: String;
begin
  Result:=TDirectoryUtil.GetAppPath + 'simulation.fdb';
end;

function NFeKey(ANumber: Integer; const AIssuerCNPJ: String = ISSUER_CNPJ): String;
var
  Sum, Weight, I: Integer;
begin
  Result:='35' + FormatDateTime('yymm', Now) + AIssuerCNPJ + '55001' + Format('%.9d', [ANumber]) + '1' + Format('%.8d', [ANumber]);

  Sum:=0;
  Weight:=2;

  for I:=Length(Result) downto 1 do
  begin
    Sum:=Sum + (Ord(Result[I]) - 48) * Weight;
    Inc(Weight);

    if Weight > 9 then
    begin
      Weight:=2;
    end;
  end;

  Sum:=11 - Sum mod 11;

  if Sum > 9 then
  begin
    Sum:=0;
  end;

  Result:=Result + IntToStr(Sum);
end;

function DocumentDate(ADaysAgo: Double): String;
begin
  Result:=FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now - ADaysAgo) + '-03:00';
end;

function FullXML(ANumber: Integer; const AIssuer: String): String;
begin
  Result:='<nfeProc versao="4.00" xmlns="http://www.portalfiscal.inf.br/nfe"><NFe xmlns="http://www.portalfiscal.inf.br/nfe">' +
    '<infNFe versao="4.00" Id="NFe' + NFeKey(ANumber) + '"><ide><cUF>35</cUF><natOp>VENDA DE PRODUÇÃO</natOp><mod>55</mod><dhEmi>' +
    DocumentDate(1) + '</dhEmi><tpNF>1</tpNF></ide><emit><CNPJ>' + ISSUER_CNPJ + '</CNPJ><xNome>' + AIssuer + '</xNome><IE>111</IE></emit>' +
    '<det nItem="1"><prod><xProd>CÔMODA &lt;TESTE&gt; 1/2"</xProd></prod></det>' +
    '<total><ICMSTot><vNF>1234.56</vNF></ICMSTot></total></infNFe></NFe><protNFe versao="4.00"><infProt><tpAmb>2</tpAmb><chNFe>' +
    NFeKey(ANumber) + '</chNFe><cStat>100</cStat></infProt></protNFe></nfeProc>';
end;

function RunQuery(AID: Integer; ARepository: IRepositoryProvider; ASefaz: TSimulatedSefaz; ALogger: ILogger): TManifestResult;
var
  Enterprise: TEnterpriseModel;
  Service: TSimulatedManifestService;
  Config: TFiscalConfig;
begin
  Config:=Default(TFiscalConfig);
  Config.Environment:=feHomologation;
  Config.UF:='SP';
  Config.TimeoutMS:=1000;

  Service:=Nil;
  Enterprise:=ARepository.Enterprise.FindByID(AID);
  try
    Service:=TSimulatedManifestService.Create(Enterprise, ARepository, ALogger, Config);
    Service.Sefaz:=ASefaz;

    Result:=Service.ManifestDistCheck;
  finally
    Service.Free;
    Enterprise.Free;
  end;
end;

{ TParallelQuery }

constructor TParallelQuery.Create(ASefaz: TSimulatedSefaz);
begin
  inherited Create(True);

  FSefaz:=ASefaz;
  FSefaz.BeforeReply:=@WaitForTheOther;
end;

procedure TParallelQuery.WaitForTheOther(Sender: TObject);
var
  I: Integer;
begin
  InterlockedIncrement(ParallelWaiting);

  for I:=1 to 1000 do
  begin
    if ParallelWaiting >= 2 then
    begin
      Break;
    end;

    Sleep(10);
  end;
end;

procedure TParallelQuery.Execute;
var
  Repository: IRepositoryProvider;
  Logger: ILogger;
  ManifestResult: TManifestResult;
begin
  try
    Logger:=TTextFileLogService.Create(TTextFileService.Create);
    Repository:=TRepositoryProvider.Create(TFirebirdFactory.Create(Logger, DatabaseName));

    ManifestResult:=RunQuery(1, Repository, FSefaz, Logger);

    Problem:=ManifestResult.Problem;
    NewNotes:=ManifestResult.NewNotes;
  except
    on E:Exception do
    begin
      Problem:=E.ClassName + ': ' + E.Message;
    end;
  end;
end;

{ TNFeManifestFlowTest }

procedure TNFeManifestFlowTest.Execute(const ASQL: String);
begin
  FConnection.ExecuteDirect(ASQL, FTransaction);
  FTransaction.Commit;
end;

function TNFeManifestFlowTest.Value(const ASQL: String): String;
var
  SQLQuery: TSQLQuery;
begin
  SQLQuery:=TSQLQuery.Create(Nil);
  try
    SQLQuery.DataBase:=FConnection;
    SQLQuery.Transaction:=FTransaction;
    SQLQuery.SQL.Text:=ASQL;
    SQLQuery.Open;

    Result:=SQLQuery.Fields[0].AsString;
  finally
    SQLQuery.Free;
  end;

  FTransaction.Commit;
end;

function TNFeManifestFlowTest.Count(const ASQL: String): Integer;
begin
  Result:=StrToInt(Value('SELECT COUNT(*) FROM ' + ASQL));
end;

function DatabaseAccess: TDatabaseAccess;
var
  Service: ISetupService;
begin
  Service:=TSetupService.Create;

  Result:=Service.StoredAccess;
  Result.DatabaseName:=DatabaseName;
end;

procedure CreateDatabase;
var
  Service: ISetupService;
begin
  Service:=TSetupService.Create;
  Service.CreateDatabase(DatabaseAccess);
end;

procedure TNFeManifestFlowTest.SetUp;
var
  Statement: String;
begin
  FSefaz:=TSimulatedSefaz.Create;
  FLogger:=TTextFileLogService.Create(TTextFileService.Create);

  FConnection:=TIBConnection.Create(Nil);
  FTransaction:=TSQLTransaction.Create(Nil);
  FConnection.Transaction:=FTransaction;
  FConnection.DatabaseName:=DatabaseName;
  FConnection.CharSet:='WIN1252';
  FConnection.Dialect:=3;

  if TDirectoryUtil.HasEmbeddedFirebird then
  begin
    FConnection.UserName:=EMBEDDED_USER;
  end
  else
  begin
    FConnection.HostName:='localhost';
    FConnection.Port:=IB_DEFAULT_PORT;
    FConnection.UserName:=TSecureSettingsUtil.ReadSecret('dbuser');
    FConnection.Password:=TSecureSettingsUtil.ReadSecret('dbpass');
  end;

  if not DatabaseCreated then
  begin
    AssertFalse('there is already a database in the test folder', FileExists(DatabaseName));

    CreateDatabase;
    FConnection.Open;

    for Statement in FAILURE_POINTS do
    begin
      Execute(Statement);
    end;

    TSecureSettingsUtil.WriteSecret('pfx-' + CNPJ_A, TEST_PASSWORD);
    TSecureSettingsUtil.WriteSecret('pfx-' + CNPJ_B, TEST_PASSWORD);

    DatabaseCreated:=True;
  end;

  FConnection.Open;

  Execute('DELETE FROM TEST_FAILURE');
  Execute('DELETE FROM NFE_MANIFEST');
  Execute('DELETE FROM NFE_CANCELLATION');
  Execute('DELETE FROM ENTERPRISE');
  Execute('INSERT INTO ENTERPRISE (ID, LEGAL_NAME, CNPJ, LAST_RETURN_NSU, MAX_RETURN_NSU, UF) VALUES ' +
    '(1, ''EMPRESA A'', ''11.222.333/0001-81'', ''000000000000000'', ''000000000000000'', ''SP'')');
  Execute('INSERT INTO ENTERPRISE (ID, LEGAL_NAME, CNPJ, LAST_RETURN_NSU, MAX_RETURN_NSU, UF) VALUES ' +
    '(2, ''EMPRESA B'', ''99.888.777/0001-00'', ''000000000000000'', ''000000000000000'', ''MG'')');

  FRepository:=TRepositoryProvider.Create(TFirebirdFactory.Create(FLogger, DatabaseName));
end;

procedure TNFeManifestFlowTest.TearDown;
begin
  FRepository:=Nil;
  FLogger:=Nil;

  FTransaction.Free;
  FConnection.Free;
  FSefaz.Free;
end;

procedure TNFeManifestFlowTest.AddSummary(const ACNPJ: String; ANSU, ANumber: Integer; ADaysAgo: Double; const AIssuer: String);
begin
  FSefaz.Add(ACNPJ, ANSU, 'resNFe_v1.01.xsd',
    '<resNFe versao="1.01" xmlns="http://www.portalfiscal.inf.br/nfe"><chNFe>' + NFeKey(ANumber) + '</chNFe><CNPJ>' + ISSUER_CNPJ + '</CNPJ>' +
    '<xNome>' + AIssuer + '</xNome><IE>111</IE><dhEmi>' + DocumentDate(ADaysAgo) + '</dhEmi><tpNF>1</tpNF><vNF>1234.56</vNF>' +
    '<digVal>AAAA</digVal><dhRecbto>' + DocumentDate(ADaysAgo) + '</dhRecbto><nProt>1</nProt><cSitNFe>1</cSitNFe></resNFe>');
end;

procedure TNFeManifestFlowTest.AddFull(const ACNPJ: String; ANSU, ANumber: Integer; const AIssuer: String);
begin
  FSefaz.Add(ACNPJ, ANSU, 'procNFe_v4.00.xsd', FullXML(ANumber, AIssuer));
end;

function TNFeManifestFlowTest.Query(AID: Integer): TManifestResult;
begin
  Result:=RunQuery(AID, FRepository, FSefaz, FLogger);
end;

procedure TNFeManifestFlowTest.Release(AID: Integer);
begin
  Execute('UPDATE ENTERPRISE SET LAST_DATE_TIME = CURRENT_TIMESTAMP - 0.1 WHERE ID = ' + IntToStr(AID));
end;

procedure TNFeManifestFlowTest.ReleaseAcknowledgments;
begin
  Execute('UPDATE NFE_MANIFEST SET ACKNOWLEDGMENT_LAST_TRY = CURRENT_TIMESTAMP - 0.1');
end;

procedure TNFeManifestFlowTest.CheckCancelled(ANumber: Integer; AExpected: Boolean);
begin
  AssertEquals('note ' + IntToStr(ANumber) + ' cancelled', Ord(AExpected),
    Count('NFE_MANIFEST WHERE ID_ENTERPRISE = 1 AND IS_CANCELLED = 1 AND NFE_KEY = ''' + NFeKey(ANumber) + ''''));
end;

procedure TNFeManifestFlowTest.CheckNSU(AID: Integer; const ALast, AMax: String);
begin
  AssertEquals('last NSU', ALast, Value('SELECT LAST_RETURN_NSU FROM ENTERPRISE WHERE ID = ' + IntToStr(AID)));
  AssertEquals('max NSU', AMax, Value('SELECT MAX_RETURN_NSU FROM ENTERPRISE WHERE ID = ' + IntToStr(AID)));
end;

procedure TNFeManifestFlowTest.CheckNothingSaved(const AResult: TManifestResult; const AProblem: String);
begin
  AssertTrue('reports the problem: ' + AResult.Problem, Pos(AProblem, AResult.Problem) > 0);
  AssertEquals('new notes', 0, AResult.NewNotes);
  AssertEquals('notes in the database', 0, Count('NFE_MANIFEST'));
  AssertEquals('acknowledgments sent', 0, FSefaz.Events.Count);
  CheckNSU(1, '000000000000000', '000000000000000');
end;

procedure TNFeManifestFlowTest.ChangeNSU(Sender: TObject);
begin
  Execute('UPDATE ENTERPRISE SET LAST_RETURN_NSU = ''000000000000009'' WHERE ID = 1');
end;

procedure TNFeManifestFlowTest.FailToDisconnect(Sender: TObject);
begin
  (Sender as TIBConnection).BeforeDisconnect:=Nil;

  raise Exception.Create(FAILURE);
end;

procedure TNFeManifestFlowTest.SummaryIsSavedAndAcknowledgmentRegistered;
var
  ManifestResult: TManifestResult;
  Note: TNFeManifestModel;
begin
  AddSummary(CNPJ_A, 7, 1, 1, 'Móveis São João');
  AddSummary(CNPJ_A, 9, 2, 2);

  ManifestResult:=Query(1);

  AssertEquals('', ManifestResult.Problem);
  AssertTrue(ManifestResult.Queried);
  AssertFalse(ManifestResult.HasMore);
  AssertEquals(2, ManifestResult.NewNotes);
  AssertEquals(2, ManifestResult.Registered);
  AssertEquals(0, ManifestResult.Failed);
  CheckNSU(1, '000000000000009', '000000000000009');

  AssertEquals('request', CNPJ_A + '=000000000000000', Trim(FSefaz.Distributions.Text));

  Note:=FRepository.NFeManifest.FindByNFeKey(1, NFeKey(1));
  try
    AssertEquals('MÓVEIS SÃO JOÃO', Note.Issuer);
    AssertEquals('CIÊNCIA DA OPERAÇÃO', Note.EventStatus);
    AssertEquals('', Note.XML);
    AssertEquals(1234.56, Note.TotalValue, 0.001);
    AssertTrue('issue date', Abs(Now - 1 - Note.IssueDate) < 1 / 1440);
  finally
    Note.Free;
  end;
end;

procedure TNFeManifestFlowTest.FullXMLCompletesTheSummary;
var
  ManifestResult: TManifestResult;
begin
  AddSummary(CNPJ_A, 1, 1);
  Query(1);

  AddFull(CNPJ_A, 2, 1);
  Release(1);
  ManifestResult:=Query(1);

  AssertEquals('', ManifestResult.Problem);
  AssertEquals('not a new note', 0, ManifestResult.NewNotes);
  AssertEquals('not duplicated', 1, Count('NFE_MANIFEST'));
  AssertEquals(1, Count('NFE_MANIFEST WHERE OCTET_LENGTH(ORIGINAL_XML) > 0 AND CHAR_LENGTH(EVENT_STATUS) = 19'));
  AssertEquals('only one acknowledgment', 1, FSefaz.Events.Count);
  AssertEquals('asks from the last one', CNPJ_A + '=000000000000001', FSefaz.Distributions[1]);
end;

procedure TNFeManifestFlowTest.FullXMLWithoutSummaryNeedsNoAcknowledgment;
begin
  AddFull(CNPJ_A, 1, 1);

  AssertEquals(1, Query(1).NewNotes);
  AssertEquals(0, FSefaz.Events.Count);
  AssertEquals(1, Count('NFE_MANIFEST WHERE OCTET_LENGTH(ORIGINAL_XML) > 0 AND EVENT_STATUS = '''' AND TOTAL_VALUE = 1234.56'));
end;

procedure TNFeManifestFlowTest.SummaryAndFullXMLTogether;
begin
  AddSummary(CNPJ_A, 1, 1);
  AddFull(CNPJ_A, 2, 1);

  AssertEquals(1, Query(1).NewNotes);
  AssertEquals(1, Count('NFE_MANIFEST WHERE OCTET_LENGTH(ORIGINAL_XML) > 0'));
  AssertEquals('XML already arrived', 0, FSefaz.Events.Count);
end;

procedure TNFeManifestFlowTest.RepeatedSummaryKeepsTheFullXML;
begin
  AddFull(CNPJ_A, 1, 1);
  AddSummary(CNPJ_A, 2, 1);

  AssertEquals(1, Query(1).NewNotes);
  AssertEquals(1, Count('NFE_MANIFEST WHERE OCTET_LENGTH(ORIGINAL_XML) > 0'));
end;

procedure TNFeManifestFlowTest.AddEventSummary(ANSU, ANumber: Integer; const AEvent: String);
begin
  FSefaz.Add(CNPJ_A, ANSU, 'resEvento_v1.01.xsd', '<resEvento versao="1.01" xmlns="http://www.portalfiscal.inf.br/nfe"><cOrgao>35</cOrgao><CNPJ>' +
    ISSUER_CNPJ + '</CNPJ><chNFe>' + NFeKey(ANumber) + '</chNFe><dhEvento>' + DocumentDate(1) + '</dhEvento><tpEvento>' + AEvent + '</tpEvento>' +
    '<nSeqEvento>1</nSeqEvento><xEvento>Evento</xEvento><dhRecbto>' + DocumentDate(1) + '</dhRecbto><nProt>1</nProt></resEvento>');
end;

procedure TNFeManifestFlowTest.AddEvent(ANSU, ANumber: Integer; const AEvent: String; ACStat: Integer);
begin
  FSefaz.Add(CNPJ_A, ANSU, 'procEventoNFe_v1.00.xsd', '<procEventoNFe versao="1.00" xmlns="http://www.portalfiscal.inf.br/nfe"><evento versao="1.00">' +
    '<infEvento Id="ID' + AEvent + NFeKey(ANumber) + '01"><cOrgao>35</cOrgao><tpAmb>2</tpAmb><CNPJ>' + ISSUER_CNPJ + '</CNPJ><chNFe>' + NFeKey(ANumber) +
    '</chNFe><dhEvento>' + DocumentDate(1) + '</dhEvento><tpEvento>' + AEvent + '</tpEvento><nSeqEvento>1</nSeqEvento><verEvento>1.00</verEvento>' +
    '<detEvento versao="1.00"><descEvento>Evento</descEvento></detEvento></infEvento></evento><retEvento versao="1.00"><infEvento><tpAmb>2</tpAmb>' +
    '<cOrgao>35</cOrgao><cStat>' + IntToStr(ACStat) + '</cStat><chNFe>' + NFeKey(ANumber) + '</chNFe><tpEvento>' + AEvent + '</tpEvento></infEvento>' +
    '</retEvento></procEventoNFe>');
end;

procedure TNFeManifestFlowTest.EventsDoNotCreateNotes;
var
  ManifestResult: TManifestResult;
begin
  AddEventSummary(1, 1, '110111');
  AddEvent(2, 1, '110111');

  ManifestResult:=Query(1);

  AssertEquals('', ManifestResult.Problem);
  AssertEquals(0, Count('NFE_MANIFEST'));
  AssertEquals('notice kept once', 1, Count('NFE_CANCELLATION'));
  CheckNSU(1, '000000000000002', '000000000000002');
end;

procedure TNFeManifestFlowTest.CancelledNoteGetsNoAcknowledgment;
begin
  AddSummary(CNPJ_A, 1, 1);
  AddEventSummary(2, 1, '110111');

  AssertEquals('', Query(1).Problem);
  AssertEquals('acknowledgments sent', 0, FSefaz.Events.Count);
  CheckCancelled(1, True);
end;

procedure TNFeManifestFlowTest.CancellationBeforeTheNote;
begin
  AddEvent(1, 1, '110111');
  Query(1);

  AddSummary(CNPJ_A, 2, 1);
  Release(1);

  AssertEquals(1, Query(1).NewNotes);
  AssertEquals(0, FSefaz.Events.Count);
  CheckCancelled(1, True);
end;

procedure TNFeManifestFlowTest.CancellationAfterTheAcknowledgment;
var
  XML: String;
begin
  AddSummary(CNPJ_A, 1, 1);
  AddSummary(CNPJ_A, 2, 2);
  AddFull(CNPJ_A, 3, 1);
  Query(1);
  XML:=SavedXML(1);

  AddEventSummary(4, 1, '110111');
  Release(1);
  Query(1);
  AddEvent(5, 1, '110111');
  AddEvent(6, 1, '110111', 155);
  Release(1);
  AssertEquals('', Query(1).Problem);

  CheckCancelled(1, True);
  CheckCancelled(2, False);
  AssertEquals('still one note', 2, Count('NFE_MANIFEST'));
  AssertTrue('XML kept', (XML <> '') and (XML = SavedXML(1)));
  AssertEquals('acknowledgment of the other one kept', 1, Count('NFE_MANIFEST WHERE EVENT_STATUS <> '''''));
end;

procedure TNFeManifestFlowTest.CancellationBySubstitution;
begin
  AddSummary(CNPJ_A, 1, 1);
  AddSummary(CNPJ_A, 2, 2);
  AddEventSummary(3, 1, '110112');
  AddEvent(4, 2, '110112');
  Query(1);

  CheckCancelled(1, True);
  CheckCancelled(2, True);
  AssertEquals(0, FSefaz.Events.Count);
end;

procedure TNFeManifestFlowTest.CancelledSituationInTheNote;
begin
  FSefaz.Add(CNPJ_A, 1, 'resNFe_v1.01.xsd',
    '<resNFe versao="1.01" xmlns="http://www.portalfiscal.inf.br/nfe"><chNFe>' + NFeKey(1) + '</chNFe><CNPJ>' + ISSUER_CNPJ + '</CNPJ>' +
    '<xNome>FORNECEDOR</xNome><dhEmi>' + DocumentDate(1) + '</dhEmi><tpNF>1</tpNF><vNF>1.00</vNF><cSitNFe>3</cSitNFe></resNFe>');
  Query(1);

  CheckCancelled(1, True);
  AssertEquals(0, FSefaz.Events.Count);
end;

procedure TNFeManifestFlowTest.OtherEventsDoNotCancel;
begin
  AddSummary(CNPJ_A, 1, 1);
  AddSummary(CNPJ_A, 2, 2);
  AddEventSummary(3, 1, '110110');
  AddEventSummary(4, 1, '210210');
  AddEvent(5, 1, '110110');
  AddEvent(6, 1, '110130');
  AddEvent(7, 1, '110111', 501);

  AddSummary(CNPJ_B, 1, 2);
  FSefaz.Add(CNPJ_B, 2, 'resEvento_v1.01.xsd', '<resEvento versao="1.01" xmlns="http://www.portalfiscal.inf.br/nfe"><chNFe>' + NFeKey(2) +
    '</chNFe><dhEvento>' + DocumentDate(1) + '</dhEvento><tpEvento>110111</tpEvento></resEvento>');

  AssertEquals('', Query(1).Problem);
  AssertEquals('', Query(2).Problem);

  CheckCancelled(1, False);
  CheckCancelled(2, False);
  AssertEquals('in enterprise B', 1, Count('NFE_MANIFEST WHERE ID_ENTERPRISE = 2 AND IS_CANCELLED = 1'));
  AssertEquals('acknowledgments of A', 2, FSefaz.Events.Count);
end;

procedure TNFeManifestFlowTest.FailureUndoesTheCancellation;
begin
  AddEventSummary(1, 1, '110111');
  AddSummary(CNPJ_A, 2, 2);
  Execute('INSERT INTO TEST_FAILURE VALUES (''' + NFeKey(2) + ''')');

  Query(1);
  AssertEquals(0, Count('NFE_CANCELLATION'));

  Execute('DELETE FROM TEST_FAILURE');
  Query(1);
  AssertEquals(1, Count('NFE_CANCELLATION'));
end;

procedure TNFeManifestFlowTest.RefusedAcknowledgmentIsNotSentAgain;
var
  ManifestResult: TManifestResult;
begin
  AddSummary(CNPJ_A, 1, 1);
  FSefaz.EventCStat:=596;

  ManifestResult:=Query(1);
  AssertEquals('no acknowledgment', 0, ManifestResult.Registered);
  AssertEquals('refused', 1, ManifestResult.Refused);
  AssertEquals('596 - Situacao do evento', ManifestResult.AcknowledgmentReason);

  ReleaseAcknowledgments;
  Query(1);
  ReleaseAcknowledgments;
  Query(1);

  AssertEquals('sent', 1, FSefaz.Events.Count);
  AssertEquals(1, Count('NFE_MANIFEST WHERE ACKNOWLEDGMENT_ATTEMPTS = 1 AND ACKNOWLEDGMENT_REFUSED = 1 AND ACKNOWLEDGMENT_REASON = ''596 - Situacao do evento'''));
end;

procedure TNFeManifestFlowTest.UnknownRefusalStopsAtTheThird;
var
  I: Integer;
begin
  AddSummary(CNPJ_A, 1, 1);

  FSefaz.EventCStat:=108;
  Query(1);
  FSefaz.EventCStat:=578;

  for I:=1 to 6 do
  begin
    ReleaseAcknowledgments;
    Query(1);
  end;

  AssertEquals('sent', 4, FSefaz.Events.Count);
  AssertEquals(1, Count('NFE_MANIFEST WHERE ACKNOWLEDGMENT_ATTEMPTS = 4 AND ACKNOWLEDGMENT_REFUSALS = 3 AND ACKNOWLEDGMENT_REFUSED = 1'));
end;

procedure TNFeManifestFlowTest.OldTextXMLIsStillRead;
begin
  AddSummary(CNPJ_A, 1, 1);
  Query(1);
  Execute('UPDATE NFE_MANIFEST SET FULL_XML = ''<nfeProc>old</nfeProc>'', EVENT_STATUS = ''''');

  AssertEquals('<nfeProc>old</nfeProc>', SavedXML(1));

  AddFull(CNPJ_A, 2, 1);
  Release(1);
  ReleaseAcknowledgments;
  Query(1);

  AssertEquals('does not replace what it has', '<nfeProc>old</nfeProc>', SavedXML(1));
  AssertEquals('has XML: no acknowledgment', 1, FSefaz.Events.Count);
end;

procedure TNFeManifestFlowTest.CheckOpenTransactions(const AName: String; AExpected: Integer);
begin
  AssertEquals('open transactions after ' + AName, AExpected, Count(
    'MON$TRANSACTIONS T JOIN MON$ATTACHMENTS A ON A.MON$ATTACHMENT_ID = T.MON$ATTACHMENT_ID ' +
    'WHERE T.MON$ATTACHMENT_ID <> CURRENT_CONNECTION AND A.MON$USER = ''SYSDBA'' AND A.MON$SYSTEM_FLAG = 0'));
end;

procedure TNFeManifestFlowTest.CheckUpdate(const AName: String; AVersion: Integer; const AChanges: array of String);
var
  Service: ISetupService;
  Access: TDatabaseAccess;
  Connection: TIBConnection;
  Transaction: TSQLTransaction;
  Script: TSQLScript;
  Resource: TResourceStream;
  Repository: IRepositoryProvider;
  Notes: TNFeManifestList;
  Note: TNFeManifestModel;
  Backup, Change: String;
begin
  Service:=TSetupService.Create;
  Access:=DatabaseAccess;
  Access.DatabaseName:=TDirectoryUtil.GetAppPath + AName + '.fdb';

  Connection:=TIBConnection.Create(Nil);
  Transaction:=TSQLTransaction.Create(Nil);
  Script:=TSQLScript.Create(Nil);
  Resource:=TResourceStream.Create(HInstance, 'DATABASE_VERSION_' + IntToStr(AVersion), RT_RCDATA);
  try
    Connection.HostName:=FConnection.HostName;
    Connection.Port:=FConnection.Port;
    Connection.UserName:=FConnection.UserName;
    Connection.Password:=FConnection.Password;
    Connection.CharSet:='WIN1252';
    Connection.DatabaseName:=Access.DatabaseName;
    Transaction.DataBase:=Connection;
    Connection.CreateDB;
    Connection.Open;

    Script.DataBase:=Connection;
    Script.Transaction:=Transaction;
    Script.UseSetTerm:=True;
    Script.UseCommit:=True;
    Script.CommentsInSQL:=False;
    Script.Script.LoadFromStream(Resource);
    Script.Script.Add('INSERT INTO ENTERPRISE (ID, LEGAL_NAME, CNPJ, LAST_RETURN_NSU) VALUES (1, ''EMPRESA A'', ''1'', ''000000000000077'');');
    Script.Script.Add('INSERT INTO NFE_MANIFEST (ID_ENTERPRISE, NFE_KEY, FULL_XML, TOTAL_VALUE, EVENT_STATUS) VALUES (1, ''A'', ''<nfeProc/>'', 1, ''OK'');');
    Script.Script.Add('INSERT INTO NFE_MANIFEST (ID_ENTERPRISE, NFE_KEY, TOTAL_VALUE) VALUES (1, ''B'', 2);');
    Script.Script.Add('COMMIT;');

    for Change in AChanges do
    begin
      Script.Script.Add(Change + ';');
      Script.Script.Add('COMMIT;');
    end;

    Script.Execute;
  finally
    Resource.Free;
    Script.Free;
    Transaction.Free;
    Connection.Free;
  end;

  AssertEquals('version before', AVersion, Service.CheckDatabase(Access).Version);

  Backup:=Service.UpdateDatabase(Access);

  AssertEquals('version after', 4, Service.CheckDatabase(Access).Version);
  AssertEquals('second time: nothing to do', '', Service.UpdateDatabase(Access));

  Repository:=TRepositoryProvider.Create(TFirebirdFactory.Create(FLogger, Access.DatabaseName));
  Note:=Repository.NFeManifest.FindByNFeKey(1, 'A');
  try
    AssertEquals('<nfeProc/>', Note.XML);

    Note.OriginalXML:='<x/>';
    Repository.StartTransaction;
    Repository.NFeManifest.Update(Note);
    Repository.Commit;
  finally
    Note.Free;
  end;

  Notes:=Repository.NFeManifest.FindSummaryByEnterprise(1);
  try
    AssertEquals(2, Notes.Count);
    AssertTrue('first note has the XML', Notes[0].HasXML);
    AssertEquals('XML is not in the summary', '', Notes[0].XML);
    AssertEquals('OK', Notes[0].EventStatus);
    AssertEquals(0, Notes[0].AcknowledgmentAttempts);
    AssertFalse('second note has no XML', Notes[1].HasXML);

    if Length(AChanges) = 0 then
    begin
      AssertEquals(0, Notes[1].AcknowledgmentAttempts);
    end
    else
    begin
      AssertEquals('attempts', 4, Notes[1].AcknowledgmentAttempts);
      AssertEquals('refusals', 3, Notes[1].AcknowledgmentRefusals);
      AssertEquals('refused', 1, Notes[1].AcknowledgmentRefused);
      AssertEquals('last try', EncodeDate(2026, 12, 24), Notes[1].AcknowledgmentLastTry, 0.00001);
      AssertEquals('reason', '596 - Prazo não aceito', Notes[1].AcknowledgmentReason);
    end;

  finally
    Notes.Free;
  end;

  if not Access.Embedded then
  begin
    AssertTrue('backup on the server: ' + Backup, Pos('-before-version-4-', Backup) > 0);
    AssertTrue('backup file', FileExists(Backup));

    Exit;
  end;

  Access.DatabaseName:=Backup;
  AssertEquals('version of the backup', AVersion, Service.CheckDatabase(Access).Version);
  AssertEquals('notes of the backup', 2, Service.CheckDatabase(Access).Notes);
end;

procedure TNFeManifestFlowTest.UpdateFromVersion2;
begin
  CheckUpdate('version2', 2, []);
end;

procedure TNFeManifestFlowTest.UpdateFromVersion3;
begin
  CheckUpdate('version3', 3, [VERSION_3_VALUES]);
end;

procedure TNFeManifestFlowTest.InterruptedUpdateContinues;
begin
  CheckUpdate('version3-interrupted', 3, [VERSION_3_VALUES,
    'ALTER TABLE NFE_MANIFEST ALTER COLUMN CIENCIA_ATTEMPTS TO ACKNOWLEDGMENT_ATTEMPTS']);
end;

function TNFeManifestFlowTest.Sign(const AXML: String): String;
var
  ACBrNFe: TACBrNFe;
begin
  ACBrNFe:=TACBrNFe.Create(Nil);
  try
    ACBrNFe.Configuracoes.Geral.SSLLib:=libOpenSSL;
    ACBrNFe.Configuracoes.Geral.SSLXmlSignLib:=xsLibXml2;
    ACBrNFe.Configuracoes.Certificados.ArquivoPFX:=TDirectoryUtil.GetCertificatePath + CNPJ_A + '.pfx';
    ACBrNFe.Configuracoes.Certificados.Senha:=TEST_PASSWORD;

    Result:=ACBrNFe.SSL.Assinar(AXML, 'NFe', 'infNFe');
  finally
    ACBrNFe.Free;
  end;
end;

function TNFeManifestFlowTest.SignatureProblem(const AXML: String): String;
var
  ACBrNFe: TACBrNFe;
begin
  Result:='';

  ACBrNFe:=TACBrNFe.Create(Nil);
  try
    ACBrNFe.Configuracoes.Geral.SSLLib:=libOpenSSL;
    ACBrNFe.Configuracoes.Geral.SSLXmlSignLib:=xsLibXml2;

    if not ACBrNFe.SSL.VerificarAssinatura(AXML, Result, 'infNFe') and (Result = '') then
    begin
      Result:='invalid signature';
    end;
  finally
    ACBrNFe.Free;
  end;
end;

function TNFeManifestFlowTest.SavedXML(ANumber: Integer): String;
var
  Note: TNFeManifestModel;
begin
  Note:=FRepository.NFeManifest.FindByNFeKey(1, NFeKey(ANumber));
  try
    Result:=Note.XML;
  finally
    Note.Free;
  end;
end;

procedure TNFeManifestFlowTest.SignatureSurvivesTheDatabase;
var
  XML, Note, Signed: String;
begin
  XML:=FullXML(1, 'FORNECEDOR ≥ Ω → 😀');
  Note:=Copy(XML, Pos('<NFe ', XML), Pos('</NFe>', XML) + 6 - Pos('<NFe ', XML));
  Signed:=Sign(Note);
  Signed:=Copy(Signed, Pos('<NFe', Signed), MaxInt);
  XML:='<?xml version="1.0"  encoding="UTF-8"?>' + #10 + StringReplace(XML, Note, Signed, []) + #10;

  AssertEquals('signature of the sent XML', '', SignatureProblem(XML));

  FSefaz.Add(CNPJ_A, 1, 'procNFe_v4.00.xsd', XML);
  AssertEquals('', Query(1).Problem);

  AssertEquals('signature of the saved XML', '', SignatureProblem(SavedXML(1)));
  AssertTrue('same bytes', XML = SavedXML(1));
end;

procedure TNFeManifestFlowTest.NoDocumentsWaitsOneHour;
var
  ManifestResult: TManifestResult;
begin
  ManifestResult:=Query(1);

  AssertEquals('', ManifestResult.Problem);
  AssertTrue(ManifestResult.Queried);
  AssertTrue('waits 1 hour', Abs(ManifestResult.NextQuery - IncHour(Now)) < 1 / 1440);

  ManifestResult:=Query(1);

  AssertFalse('does not query before the time', ManifestResult.Queried);
  AssertEquals(1, FSefaz.Distributions.Count);
end;

procedure TNFeManifestFlowTest.SeveralPages;
var
  ManifestResult: TManifestResult;
  I: Integer;
begin
  for I:=1 to 120 do
  begin
    AddFull(CNPJ_A, I, I);
  end;

  ManifestResult:=Query(1);
  AssertEquals(50, ManifestResult.NewNotes);
  AssertTrue(ManifestResult.HasMore);
  AssertEquals('no wait', 0, ManifestResult.NextQuery, 0);
  CheckNSU(1, '000000000000050', '000000000000120');

  ManifestResult:=Query(1);
  AssertEquals(50, ManifestResult.NewNotes);
  CheckNSU(1, '000000000000100', '000000000000120');

  ManifestResult:=Query(1);
  AssertEquals(20, ManifestResult.NewNotes);
  AssertFalse(ManifestResult.HasMore);
  AssertTrue('waits at the end', ManifestResult.NextQuery > 0);
  CheckNSU(1, '000000000000120', '000000000000120');

  AssertEquals('all', 120, Count('NFE_MANIFEST'));
  AssertEquals('no repeats', '120', Value('SELECT COUNT(DISTINCT NFE_KEY) FROM NFE_MANIFEST'));
end;

procedure TNFeManifestFlowTest.Rejection593SavesNothing;
var
  ManifestResult: TManifestResult;
begin
  AddSummary(CNPJ_A, 1, 1);
  FSefaz.NextReply:=srRejection;
  FSefaz.RejectionCode:=593;
  FSefaz.RejectionText:='CNPJ-Base consultado difere do CNPJ-Base do Certificado Digital';

  ManifestResult:=Query(1);

  CheckNothingSaved(ManifestResult, 'Rejeição 593: CNPJ-Base');
  AssertEquals('no wait', 0, ManifestResult.NextQuery, 0);

  AssertEquals('once fixed, queries again', 1, Query(1).NewNotes);
end;

procedure TNFeManifestFlowTest.Rejection656Waits;
var
  ManifestResult: TManifestResult;
begin
  AddSummary(CNPJ_A, 1, 1);
  FSefaz.NextReply:=srRejection;
  FSefaz.RejectionCode:=656;
  FSefaz.RejectionText:='Consumo Indevido';

  ManifestResult:=Query(1);

  CheckNothingSaved(ManifestResult, 'Rejeição 656: Consumo Indevido');
  AssertTrue('waits', ManifestResult.NextQuery > IncMinute(Now, 58));
  AssertFalse('does not insist', Query(1).Queried);

  Release(1);
  AssertEquals('after the wait', 1, Query(1).NewNotes);
end;

procedure TNFeManifestFlowTest.Rejection656WithPendingDocumentsWaits;
var
  ManifestResult: TManifestResult;
  I: Integer;
begin
  for I:=1 to 60 do
  begin
    AddFull(CNPJ_A, I, I);
  end;

  Query(1);

  FSefaz.NextReply:=srRejection;
  FSefaz.RejectionCode:=656;
  ManifestResult:=Query(1);

  AssertTrue('waits', ManifestResult.NextQuery > IncMinute(Now, 58));
  AssertFalse('does not insist', Query(1).Queried);
  CheckNSU(1, '000000000000050', '000000000000060');

  Release(1);
  AssertEquals('continues from where it stopped', 10, Query(1).NewNotes);
end;

procedure TNFeManifestFlowTest.InvalidRepliesSaveNothing;
var
  Reply: TSimulatedReply;
begin
  AddSummary(CNPJ_A, 1, 1);
  AddSummary(CNPJ_A, 2, 2);

  for Reply in [srTimeout, srEmpty, srHTML, srCutXML, srCutDocument] do
  begin
    FSefaz.NextReply:=Reply;

    CheckNothingSaved(Query(1), 'SEFAZ');
  end;

  AssertEquals('the next query recovers everything', 2, Query(1).NewNotes);
end;

procedure TNFeManifestFlowTest.NoteWithoutKeySavesNothing;
begin
  AddSummary(CNPJ_A, 1, 1);
  FSefaz.Add(CNPJ_A, 2, 'resNFe_v1.01.xsd', '<resNFe versao="1.01" xmlns="http://www.portalfiscal.inf.br/nfe"><xNome>X</xNome><cSitNFe>1</cSitNFe></resNFe>');

  CheckNothingSaved(Query(1), 'NSU');
end;

procedure TNFeManifestFlowTest.FailureOnANoteUndoesTheBatch;
begin
  AddSummary(CNPJ_A, 1, 1);
  AddSummary(CNPJ_A, 2, 2);
  AddSummary(CNPJ_A, 3, 3);
  Execute('INSERT INTO TEST_FAILURE VALUES (''' + NFeKey(3) + ''')');

  CheckNothingSaved(Query(1), 'o NSU não avançou');

  Execute('DELETE FROM TEST_FAILURE');
  AssertEquals('the next query recovers everything', 3, Query(1).NewNotes);
end;

procedure TNFeManifestFlowTest.FailureOnTheNSUUndoesTheBatch;
begin
  AddSummary(CNPJ_A, 1, 1);
  Execute('INSERT INTO TEST_FAILURE VALUES (''NSU'')');

  CheckNothingSaved(Query(1), 'o NSU não avançou');
end;

procedure TNFeManifestFlowTest.NSUChangedByAnotherQuery;
var
  ManifestResult: TManifestResult;
begin
  AddSummary(CNPJ_A, 1, 1);
  FSefaz.BeforeReply:=@ChangeNSU;

  ManifestResult:=Query(1);

  AssertTrue(ManifestResult.Problem, Pos('alterado por outra consulta', ManifestResult.Problem) > 0);
  AssertEquals(0, Count('NFE_MANIFEST'));
  CheckNSU(1, '000000000000009', '000000000000000');
end;

procedure TNFeManifestFlowTest.AcknowledgmentRejectedIsTriedAgain;
var
  ManifestResult: TManifestResult;
begin
  AddSummary(CNPJ_A, 1, 1);
  FSefaz.EventCStat:=578;

  ManifestResult:=Query(1);

  AssertEquals(1, ManifestResult.NewNotes);
  AssertEquals(1, ManifestResult.Refused);
  AssertEquals(0, ManifestResult.Registered);
  AssertEquals('the note stays, without acknowledgment', 1, Count('NFE_MANIFEST WHERE EVENT_STATUS = '''''));
  CheckNSU(1, '000000000000001', '000000000000001');

  FSefaz.EventCStat:=135;
  AssertEquals('waits 1 hour', 0, Query(1).Registered);
  ReleaseAcknowledgments;
  ManifestResult:=Query(1);

  AssertFalse('without querying notes', ManifestResult.Queried);
  AssertEquals(1, ManifestResult.Registered);
  AssertEquals(0, Count('NFE_MANIFEST WHERE EVENT_STATUS = '''''));

  Query(1);
  AssertEquals('does not resend the accepted one', 2, FSefaz.Events.Count);
end;

procedure TNFeManifestFlowTest.AcknowledgmentBatchRejected;
begin
  AddSummary(CNPJ_A, 1, 1);
  FSefaz.BatchCStat:=215;
  FSefaz.EventCStat:=0;

  AssertEquals(1, Query(1).Failed);
  AssertEquals(1, Count('NFE_MANIFEST WHERE EVENT_STATUS = '''''));
end;

procedure TNFeManifestFlowTest.AcknowledgmentWithoutReply;
var
  ManifestResult: TManifestResult;
begin
  AddSummary(CNPJ_A, 1, 1);
  AddSummary(CNPJ_A, 2, 2);
  FSefaz.EventReply:=srTimeout;

  ManifestResult:=Query(1);

  AssertEquals(2, ManifestResult.NewNotes);
  AssertEquals('stops at the first', 1, ManifestResult.Failed);
  AssertEquals(1, FSefaz.Events.Count);
  AssertEquals(2, Count('NFE_MANIFEST WHERE EVENT_STATUS = '''''));

  FSefaz.EventReply:=srNormal;
  AssertEquals('the one not sent does not wait', 1, Query(1).Registered);
  AssertEquals('the failed one waits 1 hour', 0, Query(1).Registered);
  ReleaseAcknowledgments;
  AssertEquals(1, Query(1).Registered);
end;

procedure TNFeManifestFlowTest.CheckBlockedService(ABatchCStat, AEventCStat: Integer);
var
  ManifestResult: TManifestResult;
begin
  FSefaz.BatchCStat:=ABatchCStat;
  FSefaz.EventCStat:=AEventCStat;
  FSefaz.Events.Clear;

  ReleaseAcknowledgments;
  ManifestResult:=Query(1);

  AssertEquals(Format('requests, batch %d, event %d', [ABatchCStat, AEventCStat]), 1, FSefaz.Events.Count);
  AssertEquals(1, ManifestResult.Failed);
  AssertEquals(0, ManifestResult.Refused);
  AssertEquals(3, Count('NFE_MANIFEST WHERE EVENT_STATUS = '''''));
end;

procedure TNFeManifestFlowTest.AcknowledgmentsStopWhenTheServiceIsBlocked;
begin
  AddSummary(CNPJ_A, 1, 1);
  AddSummary(CNPJ_A, 2, 2);
  AddSummary(CNPJ_A, 3, 3);

  CheckBlockedService(656, 0);
  CheckBlockedService(108, 0);
  CheckBlockedService(109, 0);
  CheckBlockedService(128, 656);

  FSefaz.EventCStat:=135;
  ReleaseAcknowledgments;
  AssertEquals('once released, sends all of them', 3, Query(1).Registered);
end;

procedure TNFeManifestFlowTest.AcknowledgmentsContinueAfterOneRefusal;
begin
  AddSummary(CNPJ_A, 1, 1);
  AddSummary(CNPJ_A, 2, 2);
  AddSummary(CNPJ_A, 3, 3);
  FSefaz.BatchCStat:=215;
  FSefaz.EventCStat:=0;

  AssertEquals(3, Query(1).Failed);

  ReleaseAcknowledgments;
  FSefaz.BatchCStat:=128;
  FSefaz.EventCStat:=578;

  AssertEquals(3, Query(1).Refused);
  AssertEquals(6, FSefaz.Events.Count);
end;

procedure TNFeManifestFlowTest.AcknowledgmentAlreadyRegistered;
begin
  AddSummary(CNPJ_A, 1, 1);
  FSefaz.EventCStat:=573;

  AssertEquals(1, Query(1).Registered);
  AssertEquals(0, Count('NFE_MANIFEST WHERE EVENT_STATUS = '''''));
end;

procedure TNFeManifestFlowTest.AcknowledgmentAcceptedButNotSaved;
begin
  AddSummary(CNPJ_A, 1, 1);
  Execute('INSERT INTO TEST_FAILURE VALUES (''STATUS'')');

  AssertEquals(1, Query(1).Failed);
  AssertEquals(1, Count('NFE_MANIFEST WHERE EVENT_STATUS = '''''));

  Execute('DELETE FROM TEST_FAILURE');
  FSefaz.EventCStat:=573;

  AssertEquals(1, Query(1).Registered);
  AssertEquals(0, Count('NFE_MANIFEST WHERE EVENT_STATUS = '''''));
end;

procedure TNFeManifestFlowTest.OldNoteIsTriedOnce;
begin
  AddSummary(CNPJ_A, 1, 1, 30);
  FSefaz.EventCStat:=108;

  AssertEquals(1, Query(1).Failed);
  ReleaseAcknowledgments;
  AssertEquals('does not insist', 0, Query(1).Failed);
  AssertEquals(1, FSefaz.Events.Count);
end;

procedure TNFeManifestFlowTest.TwoQueriesAtTheSameTimeDoNotRepeatNotes;
var
  OtherSefaz: TSimulatedSefaz;
  First, Second: TParallelQuery;
  I: Integer;
begin
  OtherSefaz:=TSimulatedSefaz.Create;
  First:=TParallelQuery.Create(FSefaz);
  Second:=TParallelQuery.Create(OtherSefaz);
  try
    for I:=1 to 50 do
    begin
      AddFull(CNPJ_A, I, I);
      OtherSefaz.Add(CNPJ_A, I, 'procNFe_v4.00.xsd', FullXML(I, 'FORNECEDOR FICTICIO'));
    end;

    TDirectoryUtil.GetNFePath(True);
    TDirectoryUtil.GetErrPath;

    ParallelWaiting:=0;

    First.Start;
    Second.Start;
    First.WaitFor;
    Second.WaitFor;

    AssertEquals('the two asked at the same time. ' + First.Problem + ' / ' + Second.Problem, 2, ParallelWaiting);
    AssertEquals('each note once. ' + First.Problem + ' / ' + Second.Problem, 50, Count('NFE_MANIFEST'));
    AssertEquals(50, First.NewNotes + Second.NewNotes);
    AssertTrue('only one is refused: ' + First.Problem + ' / ' + Second.Problem,
      Pos('alterado por outra consulta', First.Problem + Second.Problem) > 0);
    AssertTrue((First.Problem = '') or (Second.Problem = ''));
  finally
    Second.Free;
    First.Free;
    OtherSefaz.Free;
  end;
end;

procedure TNFeManifestFlowTest.TwoEnterprisesDoNotMix;
begin
  AddSummary(CNPJ_A, 5, 1);
  AddSummary(CNPJ_B, 8, 1);
  AddSummary(CNPJ_B, 9, 2);

  AssertEquals(1, Query(1).NewNotes);
  CheckNSU(1, '000000000000005', '000000000000005');
  CheckNSU(2, '000000000000000', '000000000000000');
  AssertEquals(0, Count('NFE_MANIFEST WHERE ID_ENTERPRISE = 2'));
  AssertEquals('acknowledgment of A', CNPJ_A + '=' + NFeKey(1), Trim(FSefaz.Events.Text));

  AssertEquals('the wait of A does not hold B', 2, Query(2).NewNotes);
  CheckNSU(1, '000000000000005', '000000000000005');
  CheckNSU(2, '000000000000009', '000000000000009');
  AssertEquals(1, Count('NFE_MANIFEST WHERE ID_ENTERPRISE = 1'));
  AssertEquals(2, Count('NFE_MANIFEST WHERE ID_ENTERPRISE = 2'));
  AssertEquals(CNPJ_B + '=' + NFeKey(1), FSefaz.Events[1]);
  AssertEquals(CNPJ_B + '=' + NFeKey(2), FSefaz.Events[2]);
  AssertEquals(CNPJ_B + '=000000000000000', FSefaz.Distributions[1]);
end;

procedure TNFeManifestFlowTest.CertificateOfAnotherEnterprise;
var
  Message: String;
begin
  AddSummary(CNPJ_A, 1, 1);
  Message:='';

  RenameFile(TDirectoryUtil.GetCertificatePath + CNPJ_A + '.pfx', TDirectoryUtil.GetCertificatePath + 'a.guardado');
  RenameFile(TDirectoryUtil.GetCertificatePath + CNPJ_B + '.pfx', TDirectoryUtil.GetCertificatePath + CNPJ_A + '.pfx');
  try
    try
      Query(1);
    except
      on E:Exception do
      begin
        Message:=E.Message;
      end;
    end;
  finally
    RenameFile(TDirectoryUtil.GetCertificatePath + CNPJ_A + '.pfx', TDirectoryUtil.GetCertificatePath + CNPJ_B + '.pfx');
    RenameFile(TDirectoryUtil.GetCertificatePath + 'a.guardado', TDirectoryUtil.GetCertificatePath + CNPJ_A + '.pfx');
  end;

  AssertTrue('blocks: ' + Message, Message <> '');
  AssertEquals('nothing was sent', 0, FSefaz.URLs.Count);
end;

procedure TNFeManifestFlowTest.MissingPfxFileBlocksOnlyWhoUsesIt;
var
  Certificate: ICertificateService;
  Enterprise: TEnterpriseModel;
  Config: TFiscalConfig;
begin
  Config:=Default(TFiscalConfig);
  Config.Environment:=feHomologation;
  Config.PfxPath:='C:\nao-existe\a.pfx';

  Certificate:=TCertificateService.Create;
  Enterprise:=FRepository.Enterprise.FindByID(1);
  try
    AssertEquals('own certificate', '', Certificate.Locate(Enterprise, Config).Problem);

    Enterprise.CNPJ:='11.222.333/0002-62';
    AssertEquals('without its own', 'O certificado indicado em PfxFile não foi encontrado.', Certificate.Locate(Enterprise, Config).Problem);
  finally
    Enterprise.Free;
  end;
end;

procedure TNFeManifestFlowTest.SessionUsesTheDefaultDatabase;
var
  Expected: String;
begin
  Expected:='';

  if TDirectoryUtil.HasEmbeddedFirebird then
  begin
    Expected:=TDirectoryUtil.GetDataPath + 'database.fdb';
  end;

  AssertEquals(Expected, TSecureSettingsUtil.ReadFiscalSession.DatabaseName);
end;

procedure TNFeManifestFlowTest.InactiveEnterprise;
var
  Blocked: Boolean;
begin
  Execute('UPDATE ENTERPRISE SET IS_ACTIVE = 0 WHERE ID = 1');
  Blocked:=False;

  try
    Query(1);
  except
    Blocked:=True;
  end;

  AssertTrue(Blocked);
  AssertEquals(0, FSefaz.URLs.Count);
end;

procedure TNFeManifestFlowTest.SpecialCharacters;
var
  ManifestResult: TManifestResult;
  Note: TNFeManifestModel;
begin
  AddSummary(CNPJ_A, 1, 1, 1, StringReplace(StringOfChar('x', 60), 'x', 'Ç', [rfReplaceAll]));
  AddSummary(CNPJ_A, 2, 2, 1, 'IRMÃOS &amp; CIA');
  AddFull(CNPJ_A, 3, 3, 'GREGO Ω 😀 ≥');

  ManifestResult:=Query(1);

  AssertEquals('', ManifestResult.Problem);
  AssertEquals(3, ManifestResult.NewNotes);
  AssertEquals('60', Value('SELECT CHAR_LENGTH(ISSUER) FROM NFE_MANIFEST WHERE NFE_KEY = ''' + NFeKey(1) + ''''));

  Note:=FRepository.NFeManifest.FindByNFeKey(1, NFeKey(2));
  try
    AssertEquals('IRMÃOS & CIA', Note.Issuer);
  finally
    Note.Free;
  end;
end;

procedure TNFeManifestFlowTest.FullXMLIsNotChanged;
var
  Note: TNFeManifestModel;
  Expected: String;
begin
  AddFull(CNPJ_A, 3, 3, 'PADARIA PÃO &amp; CIA');

  Expected:=FullXML(3, 'PADARIA PÃO &amp; CIA');
  Expected:=Copy(Expected, Pos('<infNFe', Expected), MaxInt);

  Query(1);

  Note:=FRepository.NFeManifest.FindByNFeKey(1, NFeKey(3));
  try
    AssertTrue('same text: ' + Note.XML, Pos(Expected, Note.XML) > 0);
  finally
    Note.Free;
  end;
end;

procedure TNFeManifestFlowTest.AlphanumericIssuer;
const
  ALPHANUMERIC_CNPJ = '12ABC34501DE35';
var
  ManifestResult: TManifestResult;
  Key: String;
begin
  Key:=NFeKey(1, ALPHANUMERIC_CNPJ);

  FSefaz.Add(CNPJ_A, 1, 'resNFe_v1.01.xsd',
    '<resNFe versao="1.01" xmlns="http://www.portalfiscal.inf.br/nfe"><chNFe>' + Key + '</chNFe><CNPJ>' + ALPHANUMERIC_CNPJ + '</CNPJ>' +
    '<xNome>FORNECEDOR ALFA</xNome><dhEmi>' + DocumentDate(1) + '</dhEmi><tpNF>1</tpNF><vNF>10.00</vNF><cSitNFe>1</cSitNFe></resNFe>');

  ManifestResult:=Query(1);

  AssertEquals('', ManifestResult.Problem);
  AssertEquals(1, Count('NFE_MANIFEST WHERE NFE_KEY = ''' + Key + ''''));
  AssertEquals('acknowledgment sent', CNPJ_A + '=' + Key, Trim(FSefaz.Events.Text));
  AssertEquals(1, ManifestResult.Registered);
end;

procedure TNFeManifestFlowTest.OnlyHomologationAddresses;
var
  URL: String;
begin
  AddSummary(CNPJ_A, 1, 1);
  Query(1);

  AssertEquals('distribution and acknowledgment', 2, FSefaz.URLs.Count);

  for URL in FSefaz.URLs do
  begin
    AssertTrue(URL, Pos('://hom', URL) > 0);
  end;
end;

procedure TNFeManifestFlowTest.SummaryDoesNotBringTheXML;
var
  Notes: TNFeManifestList;
  Note: TNFeManifestModel;
begin
  AddSummary(CNPJ_A, 1, 1);
  AddFull(CNPJ_A, 2, 2);
  Query(1);

  Notes:=FRepository.NFeManifest.FindSummaryByEnterprise(1);
  try
    AssertEquals(2, Notes.Count);

    AssertEquals(NFeKey(1), Notes[0].NFeKey);
    AssertFalse('summary', Notes[0].HasXML);

    AssertEquals(NFeKey(2), Notes[1].NFeKey);
    AssertTrue('full', Notes[1].HasXML);
    AssertEquals('', Notes[1].XML);

    Note:=FRepository.NFeManifest.FindByID(Notes[1].ID);
    try
      AssertTrue('by ID', Note.HasXML);
      AssertEquals(SavedXML(2), Note.XML);
    finally
      Note.Free;
    end;
  finally
    Notes.Free;
  end;
end;

procedure TNFeManifestFlowTest.ReadingLeavesNoOpenTransaction;
begin
  AddFull(CNPJ_A, 1, 1);
  Query(1);
  CheckOpenTransactions('the query', 0);

  FRepository.Enterprise.HasRegistrationFields;
  CheckOpenTransactions('HasRegistrationFields', 0);

  FRepository.Enterprise.FindByID(1).Free;
  CheckOpenTransactions('FindByID of the enterprise', 0);

  FRepository.Enterprise.FindByID(99).Free;
  CheckOpenTransactions('FindByID without the enterprise', 0);

  FRepository.Enterprise.FindAll.Free;
  CheckOpenTransactions('FindAll', 0);

  FRepository.NFeManifest.FindSummaryByEnterprise(1).Free;
  CheckOpenTransactions('FindSummaryByEnterprise', 0);

  FRepository.NFeManifest.FindByNFeKey(1, NFeKey(1)).Free;
  CheckOpenTransactions('FindByNFeKey', 0);

  FRepository.NFeManifest.FindByID(1).Free;
  CheckOpenTransactions('FindByID of the note', 0);

  FRepository.NFeManifest.CountByEnterprise(1);
  CheckOpenTransactions('CountByEnterprise', 0);

  FRepository.NFeManifest.IsCancelled(1, NFeKey(1));
  CheckOpenTransactions('IsCancelled', 0);
end;

procedure TNFeManifestFlowTest.ReadingKeepsTheStartedTransaction;
begin
  FRepository.StartTransaction;
  FRepository.Enterprise.UpdateActive(1, False);
  FRepository.Enterprise.FindAll.Free;
  CheckOpenTransactions('reading in the middle', 1);
  FRepository.Rollback;

  AssertEquals('the change was undone', 0, Count('ENTERPRISE WHERE IS_ACTIVE = 0'));
  CheckOpenTransactions('Rollback', 0);
end;

procedure TNFeManifestFlowTest.DisconnectErrorGoesToTheLog;
var
  Service: IFirebirdConnectionService;
  Files: TStringList;
  Text, Name: String;
begin
  Service:=TFirebirdConnectionService.Create(FLogger, DatabaseName);
  Service.Connect;
  Service.Connection.BeforeDisconnect:=@FailToDisconnect;
  Service:=Nil;

  Text:='';
  Files:=FindAllFiles(TDirectoryUtil.GetErrPath, '*.txt', False);
  try
    for Name in Files do
    begin
      Text:=Text + ReadFileToString(Name);
    end;
  finally
    Files.Free;
  end;

  AssertTrue('error in the log', Pos('[DISCONNECT] ' + FAILURE, Text) > 0);
end;

procedure TNFeManifestFlowTest.InsertDoesNotLoseMemory;
const
  QUANTITY = 300;
var
  Enterprise: TEnterpriseModel;
  Before: PtrUInt;
  I: Integer;
begin
  Execute('SET GENERATOR GEN_ENTERPRISE_ID TO 1000');

  Enterprise:=FRepository.Enterprise.FindByID(1);
  try
    FRepository.StartTransaction;
    try
      Before:=0;

      for I:=0 to QUANTITY do
      begin
        Enterprise.CNPJ:=IntToStr(I);
        FRepository.Enterprise.Insert(Enterprise);

        if I = 0 then
        begin
          Before:=GetFPCHeapStatus.CurrHeapUsed;
        end;
      end;

      AssertTrue('memory kept after the inserts', Int64(GetFPCHeapStatus.CurrHeapUsed) - Int64(Before) < QUANTITY * 8);
    finally
      FRepository.Rollback;
    end;
  finally
    Enterprise.Free;
  end;
end;

initialization
  RegisterTest(TNFeManifestFlowTest);

end.
