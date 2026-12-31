unit UNFeManifestFlowTest;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, LCLType, fpcunit, testregistry, SQLDB, SQLScript, IBConnection, USimulatedSefaz, UFirebirdFactory, UIRepositoryProvider,
    ULogService, UNFeManifestRules;

type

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
    procedure ReleaseCiencias;
    procedure CheckCancelled(ANumber: Integer; AExpected: Boolean);

    procedure CheckNSU(AID: Integer; const ALast, AMax: String);
    procedure CheckNothingSaved(const AResult: TManifestResult; const AProblem: String);
    procedure ChangeNSU(Sender: TObject);

  protected
    procedure SetUp; override;
    procedure TearDown; override;

  published
    procedure SummaryIsSavedAndCienciaRegistered;
    procedure FullXMLCompletesTheSummary;
    procedure FullXMLWithoutSummaryNeedsNoCiencia;
    procedure SummaryAndFullXMLTogether;
    procedure RepeatedSummaryKeepsTheFullXML;
    procedure EventsDoNotCreateNotes;
    procedure CancelledNoteGetsNoCiencia;
    procedure CancellationBeforeTheNote;
    procedure CancellationAfterTheCiencia;
    procedure CancellationBySubstitution;
    procedure CancelledSituationInTheNote;
    procedure OtherEventsDoNotCancel;
    procedure FailureUndoesTheCancellation;
    procedure RefusedCienciaIsNotSentAgain;
    procedure UnknownRefusalStopsAtTheThird;
    procedure OldTextXMLIsStillRead;
    procedure UpdateFromVersion2;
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
    procedure CienciaRejectedIsTriedAgain;
    procedure CienciaBatchRejected;
    procedure CienciaWithoutReply;
    procedure CienciaAlreadyRegistered;
    procedure CienciaAcceptedButNotSaved;
    procedure OldNoteIsTriedOnce;
    procedure TwoEnterprisesDoNotMix;
    procedure CertificateOfAnotherEnterprise;
    procedure InactiveEnterprise;
    procedure SpecialCharacters;
    procedure FullXMLIsNotChanged;
    procedure AlphanumericIssuer;
    procedure OnlyHomologationAddresses;

  end;

implementation

uses
  DateUtils, ACBrNFe, ACBrDFeSSL, UEnterpriseModel, UFiscalRules, UNFeManifestModel, UTextFileService, USecureSettings, UDirectoryUtil,
    UFirebirdConnectionService, USetupRules, USetupService;

const
  CNPJ_A = '11222333000181';
  CNPJ_B = '99888777000100';

  ISSUER_CNPJ = '11222333000262';

  TEST_PASSWORD = 'teste-ficticio';

  FAILURE = 'falha simulada';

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

function DatabaseName: String;
begin
  Result:=TDirectoryUtil.GetAppPath + 'simulacao.fdb';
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
    FConnection.UserName:=ReadSecret('dbuser');
    FConnection.Password:=ReadSecret('dbpass');
  end;

  if not DatabaseCreated then
  begin
    AssertFalse('já existe um banco na pasta do teste', FileExists(DatabaseName));

    CreateDatabase;
    FConnection.Open;

    for Statement in FAILURE_POINTS do
    begin
      Execute(Statement);
    end;

    WriteSecret('pfx-' + CNPJ_A, TEST_PASSWORD);
    WriteSecret('pfx-' + CNPJ_B, TEST_PASSWORD);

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
  Enterprise:=FRepository.Enterprise.FindByID(AID);
  try
    Service:=TSimulatedManifestService.Create(Enterprise, FRepository, FLogger, Config);
    Service.Sefaz:=FSefaz;

    Result:=Service.ManifestDistCheck;
  finally
    Service.Free;
    Enterprise.Free;
  end;
end;

procedure TNFeManifestFlowTest.Release(AID: Integer);
begin
  Execute('UPDATE ENTERPRISE SET LAST_DATE_TIME = CURRENT_TIMESTAMP - 0.1 WHERE ID = ' + IntToStr(AID));
end;

procedure TNFeManifestFlowTest.ReleaseCiencias;
begin
  Execute('UPDATE NFE_MANIFEST SET CIENCIA_LAST_TRY = CURRENT_TIMESTAMP - 0.1');
end;

procedure TNFeManifestFlowTest.CheckCancelled(ANumber: Integer; AExpected: Boolean);
begin
  AssertEquals('nota ' + IntToStr(ANumber) + ' cancelada', Ord(AExpected),
    Count('NFE_MANIFEST WHERE ID_ENTERPRISE = 1 AND IS_CANCELLED = 1 AND NFE_KEY = ''' + NFeKey(ANumber) + ''''));
end;

procedure TNFeManifestFlowTest.CheckNSU(AID: Integer; const ALast, AMax: String);
begin
  AssertEquals('último NSU', ALast, Value('SELECT LAST_RETURN_NSU FROM ENTERPRISE WHERE ID = ' + IntToStr(AID)));
  AssertEquals('maior NSU', AMax, Value('SELECT MAX_RETURN_NSU FROM ENTERPRISE WHERE ID = ' + IntToStr(AID)));
end;

procedure TNFeManifestFlowTest.CheckNothingSaved(const AResult: TManifestResult; const AProblem: String);
begin
  AssertTrue('avisa o problema: ' + AResult.Problem, Pos(AProblem, AResult.Problem) > 0);
  AssertEquals('notas novas', 0, AResult.NewNotes);
  AssertEquals('notas no banco', 0, Count('NFE_MANIFEST'));
  AssertEquals('ciências enviadas', 0, FSefaz.Events.Count);
  CheckNSU(1, '000000000000000', '000000000000000');
end;

procedure TNFeManifestFlowTest.ChangeNSU(Sender: TObject);
begin
  Execute('UPDATE ENTERPRISE SET LAST_RETURN_NSU = ''000000000000009'' WHERE ID = 1');
end;

procedure TNFeManifestFlowTest.SummaryIsSavedAndCienciaRegistered;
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

  AssertEquals('pedido', CNPJ_A + '=000000000000000', Trim(FSefaz.Distributions.Text));

  Note:=FRepository.NFeManifest.FindByNFeKey(1, NFeKey(1));
  try
    AssertEquals('MÓVEIS SÃO JOÃO', Note.Issuer);
    AssertEquals('CIÊNCIA DA OPERAÇÃO', Note.EventStatus);
    AssertEquals('', Note.XML);
    AssertEquals(1234.56, Note.TotalValue, 0.001);
    AssertTrue('emissão', Abs(Now - 1 - Note.IssueDate) < 1 / 1440);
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
  AssertEquals('não é nota nova', 0, ManifestResult.NewNotes);
  AssertEquals('sem duplicar', 1, Count('NFE_MANIFEST'));
  AssertEquals(1, Count('NFE_MANIFEST WHERE OCTET_LENGTH(ORIGINAL_XML) > 0 AND CHAR_LENGTH(EVENT_STATUS) = 19'));
  AssertEquals('uma ciência só', 1, FSefaz.Events.Count);
  AssertEquals('pede a partir do último', CNPJ_A + '=000000000000001', FSefaz.Distributions[1]);
end;

procedure TNFeManifestFlowTest.FullXMLWithoutSummaryNeedsNoCiencia;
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
  AssertEquals('XML já chegou', 0, FSefaz.Events.Count);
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
  AssertEquals('aviso guardado uma vez', 1, Count('NFE_CANCELLATION'));
  CheckNSU(1, '000000000000002', '000000000000002');
end;

procedure TNFeManifestFlowTest.CancelledNoteGetsNoCiencia;
begin
  AddSummary(CNPJ_A, 1, 1);
  AddEventSummary(2, 1, '110111');

  AssertEquals('', Query(1).Problem);
  AssertEquals('ciências enviadas', 0, FSefaz.Events.Count);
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

procedure TNFeManifestFlowTest.CancellationAfterTheCiencia;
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
  AssertEquals('continua uma nota', 2, Count('NFE_MANIFEST'));
  AssertTrue('XML mantido', (XML <> '') and (XML = SavedXML(1)));
  AssertEquals('ciência da outra mantida', 1, Count('NFE_MANIFEST WHERE EVENT_STATUS <> '''''));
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
  AssertEquals('na empresa B', 1, Count('NFE_MANIFEST WHERE ID_ENTERPRISE = 2 AND IS_CANCELLED = 1'));
  AssertEquals('ciências da A', 2, FSefaz.Events.Count);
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

procedure TNFeManifestFlowTest.RefusedCienciaIsNotSentAgain;
var
  ManifestResult: TManifestResult;
begin
  AddSummary(CNPJ_A, 1, 1);
  FSefaz.EventCStat:=596;

  ManifestResult:=Query(1);
  AssertEquals('sem ciência', 0, ManifestResult.Registered);
  AssertEquals('recusada', 1, ManifestResult.Refused);
  AssertEquals('596 - Situacao do evento', ManifestResult.CienciaReason);

  ReleaseCiencias;
  Query(1);
  ReleaseCiencias;
  Query(1);

  AssertEquals('envios', 1, FSefaz.Events.Count);
  AssertEquals(1, Count('NFE_MANIFEST WHERE CIENCIA_ATTEMPTS = 1 AND CIENCIA_REFUSED = 1 AND CIENCIA_REASON = ''596 - Situacao do evento'''));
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
    ReleaseCiencias;
    Query(1);
  end;

  AssertEquals('envios', 4, FSefaz.Events.Count);
  AssertEquals(1, Count('NFE_MANIFEST WHERE CIENCIA_ATTEMPTS = 4 AND CIENCIA_REFUSALS = 3 AND CIENCIA_REFUSED = 1'));
end;

procedure TNFeManifestFlowTest.OldTextXMLIsStillRead;
begin
  AddSummary(CNPJ_A, 1, 1);
  Query(1);
  Execute('UPDATE NFE_MANIFEST SET FULL_XML = ''<nfeProc>antigo</nfeProc>'', EVENT_STATUS = ''''');

  AssertEquals('<nfeProc>antigo</nfeProc>', SavedXML(1));

  AddFull(CNPJ_A, 2, 1);
  Release(1);
  ReleaseCiencias;
  Query(1);

  AssertEquals('não troca o que já tem', '<nfeProc>antigo</nfeProc>', SavedXML(1));
  AssertEquals('já tem XML: sem ciência', 1, FSefaz.Events.Count);
end;

procedure TNFeManifestFlowTest.UpdateFromVersion2;
var
  Service: ISetupService;
  Access: TDatabaseAccess;
  Connection: TIBConnection;
  Transaction: TSQLTransaction;
  Script: TSQLScript;
  Resource: TResourceStream;
  Repository: IRepositoryProvider;
  Notes: TNFeManifestList;
  Backup, Problem: String;
begin
  Service:=TSetupService.Create;
  Access:=DatabaseAccess;
  Access.DatabaseName:=TDirectoryUtil.GetAppPath + 'versao2.fdb';

  Connection:=TIBConnection.Create(Nil);
  Transaction:=TSQLTransaction.Create(Nil);
  Script:=TSQLScript.Create(Nil);
  Resource:=TResourceStream.Create(HInstance, 'BANCO_VERSAO_2', RT_RCDATA);
  try
    Connection.HostName:=FConnection.HostName;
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
    Script.Execute;
  finally
    Resource.Free;
    Script.Free;
    Transaction.Free;
    Connection.Free;
  end;

  AssertEquals('versão antes', 2, Service.CheckDatabase(Access).Version);

  Backup:='';
  Problem:='';
  try
    Backup:=Service.UpdateDatabase(Access);
  except
    on E:Exception do
    begin
      Problem:=E.Message;
    end;
  end;

  if not Access.Embedded then
  begin
    AssertTrue('com servidor, só avisa: ' + Problem, Pos('atualizar-banco.sql', Problem) > 0);
    AssertEquals('nada muda', 2, Service.CheckDatabase(Access).Version);

    Exit;
  end;

  AssertEquals('', Problem);
  AssertEquals('versão depois', 3, Service.CheckDatabase(Access).Version);
  AssertEquals('segunda vez: nada a fazer', '', Service.UpdateDatabase(Access));

  Repository:=TRepositoryProvider.Create(TFirebirdFactory.Create(FLogger, Access.DatabaseName));
  Notes:=Repository.NFeManifest.FindByEnterprise(1);
  try
    AssertEquals(2, Notes.Count);
    AssertEquals('<nfeProc/>', Notes[0].XML);
    AssertEquals('OK', Notes[0].EventStatus);
    AssertEquals('', Notes[1].XML);
    AssertEquals(0, Notes[1].CienciaAttempts);

    Notes[1].OriginalXML:='<x/>';
    Repository.StartTransaction;
    Repository.NFeManifest.Update(Notes[1]);
    Repository.Commit;
  finally
    Notes.Free;
  end;

  Access.DatabaseName:=Backup;
  AssertEquals('versão da cópia', 2, Service.CheckDatabase(Access).Version);
  AssertEquals('notas da cópia', 2, Service.CheckDatabase(Access).Notes);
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
      Result:='assinatura inválida';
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

  AssertEquals('assinatura do XML enviado', '', SignatureProblem(XML));

  FSefaz.Add(CNPJ_A, 1, 'procNFe_v4.00.xsd', XML);
  AssertEquals('', Query(1).Problem);

  AssertEquals('assinatura do XML gravado', '', SignatureProblem(SavedXML(1)));
  AssertTrue('mesmos bytes', XML = SavedXML(1));
end;

procedure TNFeManifestFlowTest.NoDocumentsWaitsOneHour;
var
  ManifestResult: TManifestResult;
begin
  ManifestResult:=Query(1);

  AssertEquals('', ManifestResult.Problem);
  AssertTrue(ManifestResult.Queried);
  AssertTrue('espera 1 hora', Abs(ManifestResult.NextQuery - IncHour(Now)) < 1 / 1440);

  ManifestResult:=Query(1);

  AssertFalse('não consulta antes da hora', ManifestResult.Queried);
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
  AssertEquals('sem espera', 0, ManifestResult.NextQuery, 0);
  CheckNSU(1, '000000000000050', '000000000000120');

  ManifestResult:=Query(1);
  AssertEquals(50, ManifestResult.NewNotes);
  CheckNSU(1, '000000000000100', '000000000000120');

  ManifestResult:=Query(1);
  AssertEquals(20, ManifestResult.NewNotes);
  AssertFalse(ManifestResult.HasMore);
  AssertTrue('espera no fim', ManifestResult.NextQuery > 0);
  CheckNSU(1, '000000000000120', '000000000000120');

  AssertEquals('todas', 120, Count('NFE_MANIFEST'));
  AssertEquals('sem repetir', '120', Value('SELECT COUNT(DISTINCT NFE_KEY) FROM NFE_MANIFEST'));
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
  AssertEquals('sem espera', 0, ManifestResult.NextQuery, 0);

  AssertEquals('corrigido, consulta de novo', 1, Query(1).NewNotes);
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
  AssertTrue('espera', ManifestResult.NextQuery > IncMinute(Now, 58));
  AssertFalse('não insiste', Query(1).Queried);

  Release(1);
  AssertEquals('depois da espera', 1, Query(1).NewNotes);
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

  AssertTrue('espera', ManifestResult.NextQuery > IncMinute(Now, 58));
  AssertFalse('não insiste', Query(1).Queried);
  CheckNSU(1, '000000000000050', '000000000000060');

  Release(1);
  AssertEquals('continua de onde parou', 10, Query(1).NewNotes);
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

  AssertEquals('a consulta seguinte recupera tudo', 2, Query(1).NewNotes);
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
  AssertEquals('a consulta seguinte recupera tudo', 3, Query(1).NewNotes);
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

procedure TNFeManifestFlowTest.CienciaRejectedIsTriedAgain;
var
  ManifestResult: TManifestResult;
begin
  AddSummary(CNPJ_A, 1, 1);
  FSefaz.EventCStat:=578;

  ManifestResult:=Query(1);

  AssertEquals(1, ManifestResult.NewNotes);
  AssertEquals(1, ManifestResult.Refused);
  AssertEquals(0, ManifestResult.Registered);
  AssertEquals('a nota fica, sem ciência', 1, Count('NFE_MANIFEST WHERE EVENT_STATUS = '''''));
  CheckNSU(1, '000000000000001', '000000000000001');

  FSefaz.EventCStat:=135;
  AssertEquals('espera 1 hora', 0, Query(1).Registered);
  ReleaseCiencias;
  ManifestResult:=Query(1);

  AssertFalse('sem consultar notas', ManifestResult.Queried);
  AssertEquals(1, ManifestResult.Registered);
  AssertEquals(0, Count('NFE_MANIFEST WHERE EVENT_STATUS = '''''));

  Query(1);
  AssertEquals('não reenvia a aceita', 2, FSefaz.Events.Count);
end;

procedure TNFeManifestFlowTest.CienciaBatchRejected;
begin
  AddSummary(CNPJ_A, 1, 1);
  FSefaz.BatchCStat:=215;
  FSefaz.EventCStat:=0;

  AssertEquals(1, Query(1).Failed);
  AssertEquals(1, Count('NFE_MANIFEST WHERE EVENT_STATUS = '''''));
end;

procedure TNFeManifestFlowTest.CienciaWithoutReply;
var
  ManifestResult: TManifestResult;
begin
  AddSummary(CNPJ_A, 1, 1);
  AddSummary(CNPJ_A, 2, 2);
  FSefaz.EventReply:=srTimeout;

  ManifestResult:=Query(1);

  AssertEquals(2, ManifestResult.NewNotes);
  AssertEquals(2, ManifestResult.Failed);
  AssertEquals(2, Count('NFE_MANIFEST WHERE EVENT_STATUS = '''''));

  FSefaz.EventReply:=srNormal;
  AssertEquals('espera 1 hora', 0, Query(1).Registered);
  ReleaseCiencias;
  AssertEquals(2, Query(1).Registered);
end;

procedure TNFeManifestFlowTest.CienciaAlreadyRegistered;
begin
  AddSummary(CNPJ_A, 1, 1);
  FSefaz.EventCStat:=573;

  AssertEquals(1, Query(1).Registered);
  AssertEquals(0, Count('NFE_MANIFEST WHERE EVENT_STATUS = '''''));
end;

procedure TNFeManifestFlowTest.CienciaAcceptedButNotSaved;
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
  ReleaseCiencias;
  AssertEquals('não insiste', 0, Query(1).Failed);
  AssertEquals(1, FSefaz.Events.Count);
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
  AssertEquals('ciência da A', CNPJ_A + '=' + NFeKey(1), Trim(FSefaz.Events.Text));

  AssertEquals('a espera da A não segura a B', 2, Query(2).NewNotes);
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

  AssertTrue('bloqueia: ' + Message, Message <> '');
  AssertEquals('nada foi enviado', 0, FSefaz.URLs.Count);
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
    AssertTrue('texto igual: ' + Note.XML, Pos(Expected, Note.XML) > 0);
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
  AssertEquals('ciência enviada', CNPJ_A + '=' + Key, Trim(FSefaz.Events.Text));
  AssertEquals(1, ManifestResult.Registered);
end;

procedure TNFeManifestFlowTest.OnlyHomologationAddresses;
var
  URL: String;
begin
  AddSummary(CNPJ_A, 1, 1);
  Query(1);

  AssertEquals('distribuição e ciência', 2, FSefaz.URLs.Count);

  for URL in FSefaz.URLs do
  begin
    AssertTrue(URL, Pos('://hom', URL) > 0);
  end;
end;

initialization
  RegisterTest(TNFeManifestFlowTest);

end.
