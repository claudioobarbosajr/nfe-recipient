unit UNFeManifestRulesTest;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, UNFeManifestRules;

type

  { TNFeManifestRulesTest }

  TNFeManifestRulesTest = class(TTestCase)
  private
    FNow: TDateTime;

    function Reply(ACStat: Integer; const ALast, AMax: String; AComplete: Boolean = True): TDistributionReply;
    procedure CheckTime(const AMessage: String; AExpected, AActual: TDateTime);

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
    procedure CienciaSelection;
    procedure CienciaReturn;
    procedure CancellationEvents;
    procedure StatusText;
    procedure Messages;
  end;

implementation

const
  HOUR = 1 / 24;
  MINUTE = HOUR / 60;

function TNFeManifestRulesTest.Reply(ACStat: Integer; const ALast, AMax: String; AComplete: Boolean): TDistributionReply;
begin
  Result.CStat:=ACStat;
  Result.LastNSU:=ALast;
  Result.MaxNSU:=AMax;
  Result.Complete:=AComplete;
end;

procedure TNFeManifestRulesTest.CheckTime(const AMessage: String; AExpected, AActual: TDateTime);
begin
  AssertEquals(AMessage, Double(AExpected), Double(AActual), 1 / 86400);
end;

procedure TNFeManifestRulesTest.SetUp;
begin
  FNow:=EncodeDate(2026, 12, 24) + EncodeTime(9, 0, 0, 0);
end;

procedure TNFeManifestRulesTest.Rejection593KeepsNSU4114;
var
  Plan: TDistributionPlan;
begin
  Plan:=PlanDistribution('4114', '4114', Reply(593, '0', '0', False), FNow);
  AssertFalse('não grava o NSU', Plan.SaveNSU);
  AssertFalse('não altera a data', Plan.SaveDateTime);

  Plan:=PlanDistribution('4114', '4114', Reply(593, '000000000000000', '000000000000000', True), FNow);
  AssertFalse('não grava nem com retorno completo', Plan.SaveNSU);
end;

procedure TNFeManifestRulesTest.Rejection656KeepsNSUAndWaits;
var
  Plan: TDistributionPlan;
begin
  Plan:=PlanDistribution('4114', '4114', Reply(656, '0', '0', False), FNow);
  AssertFalse('não grava o NSU', Plan.SaveNSU);
  AssertTrue('grava a espera', Plan.SaveDateTime);
  CheckTime('libera em 1 hora', FNow + HOUR, NextQueryAt('4114', '4114', Plan.LastDateTime, FNow + MINUTE));
  CheckTime('liberado', 0, NextQueryAt('4114', '4114', Plan.LastDateTime, FNow + HOUR + MINUTE));
end;

procedure TNFeManifestRulesTest.Rejection656WithPendingDocumentsWaits;
var
  Plan: TDistributionPlan;
begin
  Plan:=PlanDistribution('4114', '5000', Reply(656, '4114', '0', False), FNow);
  AssertFalse('não grava o NSU', Plan.SaveNSU);
  AssertTrue('grava a espera', Plan.SaveDateTime);
  CheckTime('espera logo após', FNow + HOUR, NextQueryAt('4114', '5000', Plan.LastDateTime, FNow));
  CheckTime('espera aos 59 minutos', FNow + HOUR, NextQueryAt('4114', '5000', Plan.LastDateTime, FNow + 59 * MINUTE));
  CheckTime('liberado', 0, NextQueryAt('4114', '5000', Plan.LastDateTime, FNow + 61 * MINUTE));
end;

procedure TNFeManifestRulesTest.Rejection656OnFirstQueryWaits;
var
  Plan: TDistributionPlan;
begin
  Plan:=PlanDistribution('', '', Reply(656, '', '', False), FNow);
  AssertFalse(Plan.SaveNSU);
  CheckTime('espera', FNow + HOUR, NextQueryAt('', '', Plan.LastDateTime, FNow));
end;

procedure TNFeManifestRulesTest.DocumentsFoundAdvances;
begin
  AssertTrue(PlanDistribution('4114', '4114', Reply(138, '4164', '5000'), FNow).SaveNSU);
  AssertTrue('mesmo NSU', PlanDistribution('4114', '4114', Reply(137, '4114', '4114'), FNow).SaveNSU);
end;

procedure TNFeManifestRulesTest.PaddedNSUIsComparedAsNumber;
begin
  AssertTrue(PlanDistribution('4114', '4114', Reply(138, '000000000004115', '000000000004115'), FNow).SaveNSU);
  AssertFalse(PlanDistribution('4114', '4114', Reply(138, '000000000000999', '000000000004115'), FNow).SaveNSU);
  AssertFalse(HasMoreDocuments('4114', '000000000004114'));
end;

procedure TNFeManifestRulesTest.SmallerNSUIsRefused;
begin
  AssertFalse(PlanDistribution('4114', '4114', Reply(138, '4113', '5000'), FNow).SaveNSU);
end;

procedure TNFeManifestRulesTest.InvalidNSUIsRefused;
begin
  AssertFalse('vazio', PlanDistribution('4114', '4114', Reply(138, '', '5000'), FNow).SaveNSU);
  AssertFalse('texto', PlanDistribution('4114', '4114', Reply(138, '41x5', '5000'), FNow).SaveNSU);
  AssertFalse('máximo vazio', PlanDistribution('4114', '4114', Reply(138, '4115', ''), FNow).SaveNSU);
  AssertFalse('gravado ilegível', PlanDistribution('abc', '4114', Reply(138, '4115', '5000'), FNow).SaveNSU);
end;

procedure TNFeManifestRulesTest.FirstQueryAccepts;
begin
  AssertTrue(PlanDistribution('', '', Reply(138, '50', '4114'), FNow).SaveNSU);
end;

procedure TNFeManifestRulesTest.IncompleteReplyKeepsNSU;
var
  Plan: TDistributionPlan;
begin
  Plan:=PlanDistribution('4114', '5000', Reply(138, '4164', '5000', False), FNow);
  AssertFalse('lista pela metade', Plan.SaveNSU);
  AssertFalse(Plan.SaveDateTime);
end;

procedure TNFeManifestRulesTest.NoResponseChangesNothing;
var
  Plan: TDistributionPlan;
begin
  Plan:=PlanDistribution('4114', '4114', Reply(0, '', '', False), FNow);
  AssertFalse(Plan.SaveNSU);
  AssertFalse(Plan.SaveDateTime);
end;

procedure TNFeManifestRulesTest.EndOfQueueWaitsOneHour;
var
  Plan: TDistributionPlan;
begin
  Plan:=PlanDistribution('4100', '4114', Reply(138, '4114', '4114'), FNow);
  AssertTrue(Plan.SaveNSU);
  CheckTime('espera', FNow + HOUR, NextQueryAt('4114', '4114', Plan.LastDateTime, FNow));
  CheckTime('liberado', 0, NextQueryAt('4114', '4114', Plan.LastDateTime, FNow + HOUR + MINUTE));
end;

procedure TNFeManifestRulesTest.NoDocumentsAlwaysWaits;
var
  Plan: TDistributionPlan;
begin
  Plan:=PlanDistribution('4114', '4114', Reply(137, '4114', '4200'), FNow);
  AssertTrue(Plan.SaveNSU);
  CheckTime('espera', FNow + HOUR, NextQueryAt('4114', '4200', Plan.LastDateTime, FNow));
end;

procedure TNFeManifestRulesTest.NoDocumentsWithSmallerNSUWaitsWithoutSaving;
var
  Plan: TDistributionPlan;
begin
  Plan:=PlanDistribution('4114', '4114', Reply(137, '0', '0'), FNow);
  AssertFalse(Plan.SaveNSU);
  AssertTrue(Plan.SaveDateTime);
  CheckTime('espera', FNow + HOUR, NextQueryAt('4114', '4114', Plan.LastDateTime, FNow));
end;

procedure TNFeManifestRulesTest.PendingDocumentsDoNotWait;
var
  Plan: TDistributionPlan;
begin
  Plan:=PlanDistribution('4114', '4114', Reply(138, '4164', '5000'), FNow);
  CheckTime('sem espera', 0, NextQueryAt('4164', '5000', Plan.LastDateTime, FNow));
end;

procedure TNFeManifestRulesTest.NeverQueriedDoesNotWait;
begin
  CheckTime('sem data', 0, NextQueryAt('', '', 0, FNow));
  CheckTime('sem data, fila no fim', 0, NextQueryAt('0', '0', 0, FNow));
end;

procedure TNFeManifestRulesTest.WrongClockDoesNotBlock;
begin
  CheckTime('fila no fim', 0, NextQueryAt('4114', '4114', FNow + 30, FNow));
  CheckTime('com pendentes', 0, NextQueryAt('4114', '5000', FNow + 30, FNow));
end;

procedure TNFeManifestRulesTest.CienciaSelection;

  function State(ADaysAgo: Double; AHoursSinceTry: Double = 1000): TCienciaState;
  begin
    Result:=Default(TCienciaState);
    Result.IssueDate:=FNow - ADaysAgo;
    Result.LastTry:=FNow - AHoursSinceTry * HOUR;
  end;

var
  Note: TCienciaState;
begin
  AssertTrue('recente', NeedsCiencia(State(1), FNow));
  AssertTrue('exatos 10 dias', NeedsCiencia(State(10), FNow));
  AssertFalse('mais de 10 dias', NeedsCiencia(State(10 + MINUTE), FNow));
  AssertFalse('tentada há 59 minutos', NeedsCiencia(State(1, 59 / 60), FNow));
  AssertTrue('tentada há 1 hora', NeedsCiencia(State(1, 1.001), FNow));
  AssertTrue('relógio alterado', NeedsCiencia(State(1, -2), FNow));

  Note:=State(30);
  Note.IsNew:=True;
  AssertTrue('antiga que chegou agora', NeedsCiencia(Note, FNow));

  Note:=State(1);
  Note.HasXML:=True;
  AssertFalse('com XML', NeedsCiencia(Note, FNow));

  Note:=State(1);
  Note.IsRegistered:=True;
  AssertFalse('já registrada', NeedsCiencia(Note, FNow));

  Note:=State(1);
  Note.IsCancelled:=True;
  Note.IsNew:=True;
  AssertFalse('cancelada', NeedsCiencia(Note, FNow));

  Note:=State(1);
  Note.IsRefused:=True;
  AssertFalse('recusada', NeedsCiencia(Note, FNow));
end;

procedure TNFeManifestRulesTest.CienciaReturn;
var
  CStat: Integer;
begin
  // 573: duplicidade.
  for CStat in [135, 136] do
  begin
    AssertTrue(CienciaOutcome(128, CStat) = coRegistered);
  end;

  AssertTrue('duplicidade', CienciaOutcome(128, 573) = coRegistered);
  AssertTrue('fora do prazo', CienciaOutcome(128, 596) = coRefusedForGood);
  AssertTrue('nota cancelada', CienciaOutcome(128, 650) = coRefusedForGood);
  AssertTrue('já manifestada', CienciaOutcome(128, 655) = coRefusedForGood);
  AssertTrue('motivo desconhecido', CienciaOutcome(128, 578) = coRefused);
  AssertTrue('serviço parado', CienciaOutcome(128, 108) = coFailed);
  AssertTrue('consumo indevido', CienciaOutcome(128, 656) = coFailed);
  AssertTrue('sem retorno do evento', CienciaOutcome(128, 0) = coFailed);
  AssertTrue('lote recusado', CienciaOutcome(656, 135) = coFailed);
  AssertTrue('sem resposta', CienciaOutcome(0, 0) = coFailed);
end;

procedure TNFeManifestRulesTest.CancellationEvents;
begin
  AssertTrue('cancelamento', IsCancellation('110111', 135));
  AssertTrue('por substituição', IsCancellation('110112', 136));
  AssertTrue('fora do prazo', IsCancellation('110111', 155));
  AssertFalse('recusado', IsCancellation('110111', 501));
  AssertFalse('sem resposta', IsCancellation('110111', 0));
  AssertFalse('carta de correção', IsCancellation('110110', 135));
  AssertFalse('ciência', IsCancellation('210210', 135));
  AssertFalse('evento desconhecido', IsCancellation('-99999', 135));
end;

procedure TNFeManifestRulesTest.StatusText;
begin
  AssertEquals('', EventStatusText('', False, ''));
  AssertEquals('CIÊNCIA DA OPERAÇÃO', EventStatusText('CIÊNCIA DA OPERAÇÃO', False, ''));
  AssertEquals('CIÊNCIA NÃO ENVIADA: 108 - Parado', EventStatusText('', False, '108 - Parado'));
  AssertEquals('CIÊNCIA RECUSADA: 596 - Prazo', EventStatusText('', True, '596 - Prazo'));
end;

procedure TNFeManifestRulesTest.Messages;
var
  R: TManifestResult;
begin
  R:=Default(TManifestResult);
  R.Queried:=True;
  R.NewNotes:=3;
  R.Registered:=2;
  AssertEquals('Consulta concluída.', ResultTitle(R));
  AssertEquals('Notas novas: 3. Ciências registradas: 2. Falhas: 0.', ResultDetail(R));

  R.Failed:=1;
  AssertEquals('Há ciências que falharam.', ResultTitle(R));
  R.CienciaReason:='108 - Parado';
  AssertTrue(Pos('Falhas: 1.' + LineEnding + 'Ciência: 108 - Parado', ResultDetail(R)) > 0);

  R:=Default(TManifestResult);
  R.Queried:=True;
  R.Refused:=2;
  AssertEquals('Há ciências recusadas.', ResultTitle(R));
  AssertTrue(Pos('Falhas: 0. Recusadas: 2.', ResultDetail(R)) > 0);

  R:=Default(TManifestResult);
  R.NextQuery:=FNow + 30 / 86400;
  AssertEquals('Aguarde para consultar notas.', ResultTitle(R));
  AssertTrue('arredonda para cima', Pos('09:01 de 24/12', ResultDetail(R)) > 0);

  R.Problem:='Rejeição 593: motivo';
  AssertEquals('Consulta não concluída.', ResultTitle(R));
  AssertTrue(Pos('Rejeição 593: motivo', ResultDetail(R)) > 0);
end;

initialization
  RegisterTest(TNFeManifestRulesTest);

end.
