unit UNFeManifestUtil;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

const
  CSTAT_NO_DOCUMENTS = 137;
  CSTAT_DOCUMENTS_FOUND = 138;
  CSTAT_EXCESSIVE_USE = 656;

  CSTAT_BATCH_PROCESSED = 128;
  CSTAT_EVENT_REGISTERED = 135;
  CSTAT_EVENT_NOT_LINKED = 136;
  CSTAT_LATE_CANCELLATION = 155;
  CSTAT_DUPLICATE_EVENT = 573;

  CSTAT_SERVICE_PAUSED = 108;
  CSTAT_SERVICE_STOPPED = 109;
  CSTAT_UNKNOWN_ERROR = 999;

  CSTAT_EVENT_PAST_DEADLINE = 596;
  CSTAT_NOTE_CANCELLED = 650;
  CSTAT_ALREADY_MANIFESTED = 655;

  EVENT_CANCELLATION = '110111';
  EVENT_REPLACEMENT_CANCELLATION = '110112';

  QUERY_INTERVAL = 1 / 24;
  CLOCK_TOLERANCE = 5 / (24 * 60);
  ACKNOWLEDGMENT_MAX_AGE_DAYS = 10;

  ACKNOWLEDGMENT_MAX_REFUSALS = 3;

type

  TDistributionReply = record
    CStat: Integer;
    Complete: Boolean;
    LastNSU: String;
    MaxNSU: String;
  end;

  TDistributionPlan = record
    SaveNSU: Boolean;
    SaveDateTime: Boolean;
    LastDateTime: TDateTime;
  end;

  TManifestResult = record
    Queried: Boolean;
    HasMore: Boolean;
    NewNotes: Integer;
    Registered: Integer;
    Failed: Integer;
    Refused: Integer;
    AcknowledgmentReason: String;
    NextQuery: TDateTime;
    Problem: String;
  end;

  TAcknowledgmentState = record
    HasXML: Boolean;
    IsCancelled: Boolean;
    IsRegistered: Boolean;
    IsRefused: Boolean;
    IsNew: Boolean;
    IssueDate: TDateTime;
    LastTry: TDateTime;
  end;

  TAcknowledgmentOutcome = (aoRegistered, aoFailed, aoRefused, aoRefusedForGood);

  { TNFeManifestUtil }

  TNFeManifestUtil = class
  private
    class function CanSaveNSU(const AStoredLastNSU: String; const AReply: TDistributionReply): Boolean;
    class function FormatRelease(const AValue: TDateTime): String;
  public
    class function TryParseNSU(const AText: String; out AValue: Int64): Boolean;

    class function HasMoreDocuments(const ALastNSU, AMaxNSU: String): Boolean;

    class function PlanDistribution(const AStoredLastNSU, AStoredMaxNSU: String; const AReply: TDistributionReply; const ANow: TDateTime): TDistributionPlan;

    class function NextQueryAt(const ALastNSU, AMaxNSU: String; const ALastDateTime, ANow: TDateTime): TDateTime;

    class function NeedsAcknowledgment(const AState: TAcknowledgmentState; const ANow: TDateTime): Boolean;

    class function AcknowledgmentOutcome(ABatchCStat, AEventCStat: Integer): TAcknowledgmentOutcome;

    class function IsServiceBlocked(ACStat: Integer): Boolean;

    class function IsCancellation(const AEventCode: String; ACStat: Integer): Boolean;

    class function EventStatusText(const AEventStatus: String; ARefused: Boolean; const AReason: String): String;

    class function ResultTitle(const AResult: TManifestResult): String;
    class function ResultDetail(const AResult: TManifestResult): String;
  end;

implementation

{ TNFeManifestUtil }

class function TNFeManifestUtil.CanSaveNSU(const AStoredLastNSU: String; const AReply: TDistributionReply): Boolean;
var
  Stored, Last, Max: Int64;
begin
  Result:=False;

  if not AReply.Complete then
  begin
    Exit;
  end;

  if not (AReply.CStat in [CSTAT_NO_DOCUMENTS, CSTAT_DOCUMENTS_FOUND]) then
  begin
    Exit;
  end;

  if not (TryParseNSU(AReply.LastNSU, Last) and TryParseNSU(AReply.MaxNSU, Max)) then
  begin
    Exit;
  end;

  if Trim(AStoredLastNSU) = '' then
  begin
    Result:=True;

    Exit;
  end;

  Result:=TryParseNSU(AStoredLastNSU, Stored) and (Last >= Stored);
end;

class function TNFeManifestUtil.FormatRelease(const AValue: TDateTime): String;
const
  MINUTE = 1 / (24 * 60);
begin
  Result:=FormatDateTime('hh":"nn" de "dd"/"mm', AValue + MINUTE);
end;

class function TNFeManifestUtil.TryParseNSU(const AText: String; out AValue: Int64): Boolean;
var
  Text: String;
  C: Char;
begin
  AValue:=0;
  Result:=False;

  Text:=Trim(AText);

  if (Text = '') or (Length(Text) > 18) then
  begin
    Exit;
  end;

  for C in Text do
  begin
    if not (C in ['0'..'9']) then
    begin
      Exit;
    end;
  end;

  Result:=TryStrToInt64(Text, AValue);
end;

class function TNFeManifestUtil.HasMoreDocuments(const ALastNSU, AMaxNSU: String): Boolean;
var
  Last, Max: Int64;
begin
  Result:=not (TryParseNSU(ALastNSU, Last) and TryParseNSU(AMaxNSU, Max) and (Last >= Max));
end;

class function TNFeManifestUtil.PlanDistribution(const AStoredLastNSU, AStoredMaxNSU: String; const AReply: TDistributionReply; const ANow: TDateTime): TDistributionPlan;
var
  More, Wait: Boolean;
begin
  Result.SaveNSU:=CanSaveNSU(AStoredLastNSU, AReply);

  if Result.SaveNSU then
  begin
    More:=HasMoreDocuments(AReply.LastNSU, AReply.MaxNSU);
  end
  else
  begin
    More:=HasMoreDocuments(AStoredLastNSU, AStoredMaxNSU);
  end;

  Wait:=(AReply.CStat = CSTAT_EXCESSIVE_USE) or
    (AReply.Complete and (AReply.CStat = CSTAT_NO_DOCUMENTS));

  Result.SaveDateTime:=Result.SaveNSU or Wait;
  Result.LastDateTime:=ANow;

  if Wait and More then
  begin
    Result.LastDateTime:=ANow + QUERY_INTERVAL;
  end;
end;

class function TNFeManifestUtil.NextQueryAt(const ALastNSU, AMaxNSU: String; const ALastDateTime, ANow: TDateTime): TDateTime;
begin
  Result:=ALastDateTime;

  if not HasMoreDocuments(ALastNSU, AMaxNSU) then
  begin
    Result:=Result + QUERY_INTERVAL;
  end;

  if (Result <= ANow) or (Result > ANow + QUERY_INTERVAL + CLOCK_TOLERANCE) then
  begin
    Result:=0;
  end;
end;

class function TNFeManifestUtil.NeedsAcknowledgment(const AState: TAcknowledgmentState; const ANow: TDateTime): Boolean;
begin
  Result:=not (AState.HasXML or AState.IsCancelled or AState.IsRegistered or AState.IsRefused);

  if not Result then
  begin
    Exit;
  end;

  if (AState.LastTry <= ANow + CLOCK_TOLERANCE) and (ANow - AState.LastTry < QUERY_INTERVAL) then
  begin
    Result:=False;

    Exit;
  end;

  Result:=AState.IsNew or (ANow - AState.IssueDate <= ACKNOWLEDGMENT_MAX_AGE_DAYS);
end;

class function TNFeManifestUtil.AcknowledgmentOutcome(ABatchCStat, AEventCStat: Integer): TAcknowledgmentOutcome;
begin
  if (ABatchCStat <> CSTAT_BATCH_PROCESSED) or (AEventCStat = 0) then
  begin
    Result:=aoFailed;

    Exit;
  end;

  case AEventCStat of
    CSTAT_EVENT_REGISTERED, CSTAT_EVENT_NOT_LINKED, CSTAT_DUPLICATE_EVENT: Result:=aoRegistered;

    CSTAT_SERVICE_PAUSED, CSTAT_SERVICE_STOPPED, CSTAT_EXCESSIVE_USE, CSTAT_UNKNOWN_ERROR: Result:=aoFailed;

    CSTAT_EVENT_PAST_DEADLINE, CSTAT_NOTE_CANCELLED, CSTAT_ALREADY_MANIFESTED: Result:=aoRefusedForGood;
  else
    Result:=aoRefused;
  end;
end;

class function TNFeManifestUtil.IsServiceBlocked(ACStat: Integer): Boolean;
begin
  Result:=(ACStat = CSTAT_EXCESSIVE_USE) or (ACStat = CSTAT_SERVICE_PAUSED) or (ACStat = CSTAT_SERVICE_STOPPED);
end;

class function TNFeManifestUtil.IsCancellation(const AEventCode: String; ACStat: Integer): Boolean;
begin
  Result:=((AEventCode = EVENT_CANCELLATION) or (AEventCode = EVENT_REPLACEMENT_CANCELLATION)) and
    ((ACStat = CSTAT_EVENT_REGISTERED) or (ACStat = CSTAT_EVENT_NOT_LINKED) or (ACStat = CSTAT_LATE_CANCELLATION));
end;

class function TNFeManifestUtil.EventStatusText(const AEventStatus: String; ARefused: Boolean; const AReason: String): String;
begin
  Result:=AEventStatus;

  if (Trim(AEventStatus) = '') and (AReason <> '') then
  begin
    Result:='CIÊNCIA NÃO ENVIADA: ' + AReason;

    if ARefused then
    begin
      Result:='CIÊNCIA RECUSADA: ' + AReason;
    end;
  end;
end;

class function TNFeManifestUtil.ResultTitle(const AResult: TManifestResult): String;
begin
  if AResult.Problem <> '' then
  begin
    Result:='Consulta não concluída.';
  end
  else if AResult.Failed > 0 then
  begin
    Result:='Há ciências que falharam.';
  end
  else if AResult.Refused > 0 then
  begin
    Result:='Há ciências recusadas.';
  end
  else if not AResult.Queried then
  begin
    Result:='Aguarde para consultar notas.';
  end
  else
  begin
    Result:='Consulta concluída.';
  end;
end;

class function TNFeManifestUtil.ResultDetail(const AResult: TManifestResult): String;
begin
  Result:=Format('Notas novas: %d. Ciências registradas: %d. Falhas: %d.', [
    AResult.NewNotes,
    AResult.Registered,
    AResult.Failed
  ]);

  if AResult.Refused > 0 then
  begin
    Result:=Result + Format(' Recusadas: %d.', [AResult.Refused]);
  end;

  if AResult.AcknowledgmentReason <> '' then
  begin
    Result:=Result + LineEnding + 'Ciência: ' + AResult.AcknowledgmentReason;
  end;

  if AResult.NextQuery > 0 then
  begin
    Result:=Result + LineEnding + 'Próxima consulta de notas a partir das ' + FormatRelease(AResult.NextQuery) + '.';
  end
  else if AResult.Queried and AResult.HasMore and (AResult.Problem = '') then
  begin
    Result:=Result + LineEnding + 'Ainda há documentos na SEFAZ: consulte novamente.';
  end;

  if AResult.Problem <> '' then
  begin
    Result:=Result + LineEnding + AResult.Problem;
  end;
end;

end.
