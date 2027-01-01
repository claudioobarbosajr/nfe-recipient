unit UNFeManifestUtilTest;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, UNFeManifestUtil;

type

  { TNFeManifestUtilTest }

  TNFeManifestUtilTest = class(TTestCase)
  private
    FNow: TDateTime;

    function Reply(ACStat: Integer; const ALast, AMax: String; AComplete: Boolean = True): TDistributionReply;
    procedure CheckTime(const AMessage: String; const AExpected, AActual: TDateTime);

  protected
    procedure SetUp; override;

  published
    procedure Rejection593KeepsNSU4114;
    procedure Rejection656KeepsNSUAndWaits;
    procedure Rejection656WithPendingDocumentsWaits;
    procedure Rejection656OnFirstQueryWaits;
    procedure DocumentsFoundAdvances;
    procedure PaddedNSUIsComparedAsNumber;
    procedure SmallerNSUIsRefused;
    procedure InvalidNSUIsRefused;
    procedure FirstQueryAccepts;
    procedure IncompleteReplyKeepsNSU;
    procedure NoResponseChangesNothing;
    procedure EndOfQueueWaitsOneHour;
    procedure NoDocumentsAlwaysWaits;
    procedure NoDocumentsWithSmallerNSUWaitsWithoutSaving;
    procedure PendingDocumentsDoNotWait;
    procedure NeverQueriedDoesNotWait;
    procedure WrongClockDoesNotBlock;
    procedure AcknowledgmentSelection;
    procedure AcknowledgmentReturn;
    procedure BlockedService;
    procedure CancellationEvents;
    procedure StatusText;
    procedure Messages;
  end;

implementation

const
  HOUR = 1 / 24;
  MINUTE = HOUR / 60;

function TNFeManifestUtilTest.Reply(ACStat: Integer; const ALast, AMax: String; AComplete: Boolean): TDistributionReply;
begin
  Result.CStat:=ACStat;
  Result.LastNSU:=ALast;
  Result.MaxNSU:=AMax;
  Result.Complete:=AComplete;
end;

procedure TNFeManifestUtilTest.CheckTime(const AMessage: String; const AExpected, AActual: TDateTime);
begin
  AssertEquals(AMessage, Double(AExpected), Double(AActual), 1 / 86400);
end;

procedure TNFeManifestUtilTest.SetUp;
begin
  FNow:=EncodeDate(2026, 12, 24) + EncodeTime(9, 0, 0, 0);
end;

procedure TNFeManifestUtilTest.Rejection593KeepsNSU4114;
var
  Plan: TDistributionPlan;
begin
  Plan:=TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(593, '0', '0', False), FNow);
  AssertFalse('does not save the NSU', Plan.SaveNSU);
  AssertFalse('does not change the date', Plan.SaveDateTime);

  Plan:=TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(593, '000000000000000', '000000000000000', True), FNow);
  AssertFalse('does not save even with a full reply', Plan.SaveNSU);
end;

procedure TNFeManifestUtilTest.Rejection656KeepsNSUAndWaits;
var
  Plan: TDistributionPlan;
begin
  Plan:=TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(656, '0', '0', False), FNow);
  AssertFalse('does not save the NSU', Plan.SaveNSU);
  AssertTrue('saves the wait', Plan.SaveDateTime);
  CheckTime('libera em 1 hora', FNow + HOUR, TNFeManifestUtil.NextQueryAt('4114', '4114', Plan.LastDateTime, FNow + MINUTE));
  CheckTime('liberado', 0, TNFeManifestUtil.NextQueryAt('4114', '4114', Plan.LastDateTime, FNow + HOUR + MINUTE));
end;

procedure TNFeManifestUtilTest.Rejection656WithPendingDocumentsWaits;
var
  Plan: TDistributionPlan;
begin
  Plan:=TNFeManifestUtil.PlanDistribution('4114', '5000', Reply(656, '4114', '0', False), FNow);
  AssertFalse('does not save the NSU', Plan.SaveNSU);
  AssertTrue('saves the wait', Plan.SaveDateTime);
  CheckTime('espera logo após', FNow + HOUR, TNFeManifestUtil.NextQueryAt('4114', '5000', Plan.LastDateTime, FNow));
  CheckTime('espera aos 59 minutos', FNow + HOUR, TNFeManifestUtil.NextQueryAt('4114', '5000', Plan.LastDateTime, FNow + 59 * MINUTE));
  CheckTime('liberado', 0, TNFeManifestUtil.NextQueryAt('4114', '5000', Plan.LastDateTime, FNow + 61 * MINUTE));
end;

procedure TNFeManifestUtilTest.Rejection656OnFirstQueryWaits;
var
  Plan: TDistributionPlan;
begin
  Plan:=TNFeManifestUtil.PlanDistribution('', '', Reply(656, '', '', False), FNow);
  AssertFalse(Plan.SaveNSU);
  CheckTime('espera', FNow + HOUR, TNFeManifestUtil.NextQueryAt('', '', Plan.LastDateTime, FNow));
end;

procedure TNFeManifestUtilTest.DocumentsFoundAdvances;
begin
  AssertTrue(TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(138, '4164', '5000'), FNow).SaveNSU);
  AssertTrue('same NSU', TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(137, '4114', '4114'), FNow).SaveNSU);
end;

procedure TNFeManifestUtilTest.PaddedNSUIsComparedAsNumber;
begin
  AssertTrue(TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(138, '000000000004115', '000000000004115'), FNow).SaveNSU);
  AssertFalse(TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(138, '000000000000999', '000000000004115'), FNow).SaveNSU);
  AssertFalse(TNFeManifestUtil.HasMoreDocuments('4114', '000000000004114'));
end;

procedure TNFeManifestUtilTest.SmallerNSUIsRefused;
begin
  AssertFalse(TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(138, '4113', '5000'), FNow).SaveNSU);
end;

procedure TNFeManifestUtilTest.InvalidNSUIsRefused;
begin
  AssertFalse('empty', TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(138, '', '5000'), FNow).SaveNSU);
  AssertFalse('text', TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(138, '41x5', '5000'), FNow).SaveNSU);
  AssertFalse('empty maximum', TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(138, '4115', ''), FNow).SaveNSU);
  AssertFalse('unreadable saved value', TNFeManifestUtil.PlanDistribution('abc', '4114', Reply(138, '4115', '5000'), FNow).SaveNSU);
end;

procedure TNFeManifestUtilTest.FirstQueryAccepts;
begin
  AssertTrue(TNFeManifestUtil.PlanDistribution('', '', Reply(138, '50', '4114'), FNow).SaveNSU);
end;

procedure TNFeManifestUtilTest.IncompleteReplyKeepsNSU;
var
  Plan: TDistributionPlan;
begin
  Plan:=TNFeManifestUtil.PlanDistribution('4114', '5000', Reply(138, '4164', '5000', False), FNow);
  AssertFalse('half a list', Plan.SaveNSU);
  AssertFalse(Plan.SaveDateTime);
end;

procedure TNFeManifestUtilTest.NoResponseChangesNothing;
var
  Plan: TDistributionPlan;
begin
  Plan:=TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(0, '', '', False), FNow);
  AssertFalse(Plan.SaveNSU);
  AssertFalse(Plan.SaveDateTime);
end;

procedure TNFeManifestUtilTest.EndOfQueueWaitsOneHour;
var
  Plan: TDistributionPlan;
begin
  Plan:=TNFeManifestUtil.PlanDistribution('4100', '4114', Reply(138, '4114', '4114'), FNow);
  AssertTrue(Plan.SaveNSU);
  CheckTime('espera', FNow + HOUR, TNFeManifestUtil.NextQueryAt('4114', '4114', Plan.LastDateTime, FNow));
  CheckTime('liberado', 0, TNFeManifestUtil.NextQueryAt('4114', '4114', Plan.LastDateTime, FNow + HOUR + MINUTE));
end;

procedure TNFeManifestUtilTest.NoDocumentsAlwaysWaits;
var
  Plan: TDistributionPlan;
begin
  Plan:=TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(137, '4114', '4200'), FNow);
  AssertTrue(Plan.SaveNSU);
  CheckTime('espera', FNow + HOUR, TNFeManifestUtil.NextQueryAt('4114', '4200', Plan.LastDateTime, FNow));
end;

procedure TNFeManifestUtilTest.NoDocumentsWithSmallerNSUWaitsWithoutSaving;
var
  Plan: TDistributionPlan;
begin
  Plan:=TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(137, '0', '0'), FNow);
  AssertFalse(Plan.SaveNSU);
  AssertTrue(Plan.SaveDateTime);
  CheckTime('espera', FNow + HOUR, TNFeManifestUtil.NextQueryAt('4114', '4114', Plan.LastDateTime, FNow));
end;

procedure TNFeManifestUtilTest.PendingDocumentsDoNotWait;
var
  Plan: TDistributionPlan;
begin
  Plan:=TNFeManifestUtil.PlanDistribution('4114', '4114', Reply(138, '4164', '5000'), FNow);
  CheckTime('sem espera', 0, TNFeManifestUtil.NextQueryAt('4164', '5000', Plan.LastDateTime, FNow));
end;

procedure TNFeManifestUtilTest.NeverQueriedDoesNotWait;
begin
  CheckTime('sem data', 0, TNFeManifestUtil.NextQueryAt('', '', 0, FNow));
  CheckTime('sem data, fila no fim', 0, TNFeManifestUtil.NextQueryAt('0', '0', 0, FNow));
end;

procedure TNFeManifestUtilTest.WrongClockDoesNotBlock;
begin
  CheckTime('fila no fim', 0, TNFeManifestUtil.NextQueryAt('4114', '4114', FNow + 30, FNow));
  CheckTime('com pendentes', 0, TNFeManifestUtil.NextQueryAt('4114', '5000', FNow + 30, FNow));
end;

procedure TNFeManifestUtilTest.AcknowledgmentSelection;

  function State(ADaysAgo: Double; AHoursSinceTry: Double = 1000): TAcknowledgmentState;
  begin
    Result:=Default(TAcknowledgmentState);
    Result.IssueDate:=FNow - ADaysAgo;
    Result.LastTry:=FNow - AHoursSinceTry * HOUR;
  end;

var
  Note: TAcknowledgmentState;
begin
  AssertTrue('recent', TNFeManifestUtil.NeedsAcknowledgment(State(1), FNow));
  AssertTrue('exactly 10 days', TNFeManifestUtil.NeedsAcknowledgment(State(10), FNow));
  AssertFalse('more than 10 days', TNFeManifestUtil.NeedsAcknowledgment(State(10 + MINUTE), FNow));
  AssertFalse('tried 59 minutes ago', TNFeManifestUtil.NeedsAcknowledgment(State(1, 59 / 60), FNow));
  AssertTrue('tried 1 hour ago', TNFeManifestUtil.NeedsAcknowledgment(State(1, 1.001), FNow));
  AssertTrue('clock changed', TNFeManifestUtil.NeedsAcknowledgment(State(1, -2), FNow));

  Note:=State(30);
  Note.IsNew:=True;
  AssertTrue('old note that arrived now', TNFeManifestUtil.NeedsAcknowledgment(Note, FNow));

  Note:=State(1);
  Note.HasXML:=True;
  AssertFalse('with XML', TNFeManifestUtil.NeedsAcknowledgment(Note, FNow));

  Note:=State(1);
  Note.IsRegistered:=True;
  AssertFalse('already registered', TNFeManifestUtil.NeedsAcknowledgment(Note, FNow));

  Note:=State(1);
  Note.IsCancelled:=True;
  Note.IsNew:=True;
  AssertFalse('cancelled', TNFeManifestUtil.NeedsAcknowledgment(Note, FNow));

  Note:=State(1);
  Note.IsRefused:=True;
  AssertFalse('refused', TNFeManifestUtil.NeedsAcknowledgment(Note, FNow));
end;

procedure TNFeManifestUtilTest.AcknowledgmentReturn;
var
  CStat: Integer;
begin
  // 573: duplicate.
  for CStat in [135, 136] do
  begin
    AssertTrue(TNFeManifestUtil.AcknowledgmentOutcome(128, CStat) = aoRegistered);
  end;

  AssertTrue('duplicate', TNFeManifestUtil.AcknowledgmentOutcome(128, 573) = aoRegistered);
  AssertTrue('past the deadline', TNFeManifestUtil.AcknowledgmentOutcome(128, 596) = aoRefusedForGood);
  AssertTrue('cancelled note', TNFeManifestUtil.AcknowledgmentOutcome(128, 650) = aoRefusedForGood);
  AssertTrue('already manifested', TNFeManifestUtil.AcknowledgmentOutcome(128, 655) = aoRefusedForGood);
  AssertTrue('unknown reason', TNFeManifestUtil.AcknowledgmentOutcome(128, 578) = aoRefused);
  AssertTrue('service down', TNFeManifestUtil.AcknowledgmentOutcome(128, 108) = aoFailed);
  AssertTrue('excessive use', TNFeManifestUtil.AcknowledgmentOutcome(128, 656) = aoFailed);
  AssertTrue('no event reply', TNFeManifestUtil.AcknowledgmentOutcome(128, 0) = aoFailed);
  AssertTrue('batch refused', TNFeManifestUtil.AcknowledgmentOutcome(656, 135) = aoFailed);
  AssertTrue('no reply', TNFeManifestUtil.AcknowledgmentOutcome(0, 0) = aoFailed);
end;

procedure TNFeManifestUtilTest.BlockedService;
begin
  AssertTrue('excessive use', TNFeManifestUtil.IsServiceBlocked(656));
  AssertTrue('paused', TNFeManifestUtil.IsServiceBlocked(108));
  AssertTrue('stopped', TNFeManifestUtil.IsServiceBlocked(109));
  AssertFalse('processed', TNFeManifestUtil.IsServiceBlocked(128));
  AssertFalse('refusal of one note', TNFeManifestUtil.IsServiceBlocked(215));
  AssertFalse('no reply', TNFeManifestUtil.IsServiceBlocked(0));
end;

procedure TNFeManifestUtilTest.CancellationEvents;
begin
  AssertTrue('cancellation', TNFeManifestUtil.IsCancellation('110111', 135));
  AssertTrue('by substitution', TNFeManifestUtil.IsCancellation('110112', 136));
  AssertTrue('past the deadline', TNFeManifestUtil.IsCancellation('110111', 155));
  AssertFalse('refused', TNFeManifestUtil.IsCancellation('110111', 501));
  AssertFalse('no reply', TNFeManifestUtil.IsCancellation('110111', 0));
  AssertFalse('correction letter', TNFeManifestUtil.IsCancellation('110110', 135));
  AssertFalse('acknowledgment', TNFeManifestUtil.IsCancellation('210210', 135));
  AssertFalse('unknown event', TNFeManifestUtil.IsCancellation('-99999', 135));
end;

procedure TNFeManifestUtilTest.StatusText;
begin
  AssertEquals('', TNFeManifestUtil.EventStatusText('', False, ''));
  AssertEquals('CIÊNCIA DA OPERAÇÃO', TNFeManifestUtil.EventStatusText('CIÊNCIA DA OPERAÇÃO', False, ''));
  AssertEquals('CIÊNCIA NÃO ENVIADA: 108 - Parado', TNFeManifestUtil.EventStatusText('', False, '108 - Parado'));
  AssertEquals('CIÊNCIA RECUSADA: 596 - Prazo', TNFeManifestUtil.EventStatusText('', True, '596 - Prazo'));
end;

procedure TNFeManifestUtilTest.Messages;
var
  R: TManifestResult;
begin
  R:=Default(TManifestResult);
  R.Queried:=True;
  R.NewNotes:=3;
  R.Registered:=2;
  AssertEquals('Consulta concluída.', TNFeManifestUtil.ResultTitle(R));
  AssertEquals('Notas novas: 3. Ciências registradas: 2. Falhas: 0.', TNFeManifestUtil.ResultDetail(R));

  R.Failed:=1;
  AssertEquals('Há ciências que falharam.', TNFeManifestUtil.ResultTitle(R));
  R.AcknowledgmentReason:='108 - Parado';
  AssertTrue(Pos('Falhas: 1.' + LineEnding + 'Ciência: 108 - Parado', TNFeManifestUtil.ResultDetail(R)) > 0);

  R:=Default(TManifestResult);
  R.Queried:=True;
  R.Refused:=2;
  AssertEquals('Há ciências recusadas.', TNFeManifestUtil.ResultTitle(R));
  AssertTrue(Pos('Falhas: 0. Recusadas: 2.', TNFeManifestUtil.ResultDetail(R)) > 0);

  R:=Default(TManifestResult);
  R.NextQuery:=FNow + 30 / 86400;
  AssertEquals('Aguarde para consultar notas.', TNFeManifestUtil.ResultTitle(R));
  AssertTrue('rounds up', Pos('09:01 de 24/12', TNFeManifestUtil.ResultDetail(R)) > 0);

  R.Problem:='Rejeição 593: motivo';
  AssertEquals('Consulta não concluída.', TNFeManifestUtil.ResultTitle(R));
  AssertTrue(Pos('Rejeição 593: motivo', TNFeManifestUtil.ResultDetail(R)) > 0);
end;

initialization
  RegisterTest(TNFeManifestUtilTest);

end.
