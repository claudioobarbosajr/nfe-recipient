unit UNFeManifestRules;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

const
  CSTAT_NO_DOCUMENTS = 137;
  CSTAT_DOCUMENTS_FOUND = 138;
  CSTAT_EXCESSIVE_USE = 656;

  QUERY_INTERVAL = 1 / 24;
  CLOCK_TOLERANCE = 5 / (24 * 60);
  CIENCIA_MAX_AGE_DAYS = 10;

  CIENCIA_MAX_REFUSALS = 3;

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
    CienciaReason: String;
    NextQuery: TDateTime;
    Problem: String;
  end;

  TCienciaState = record
    HasXML: Boolean;
    IsCancelled: Boolean;
    IsRegistered: Boolean;
    IsRefused: Boolean;
    IsNew: Boolean;
    IssueDate: TDateTime;
    LastTry: TDateTime;
  end;

  TCienciaOutcome = (coRegistered, coFailed, coRefused, coRefusedForGood);

function TryParseNSU(const AText: String; out AValue: Int64): Boolean;

function HasMoreDocuments(const ALastNSU, AMaxNSU: String): Boolean;

function PlanDistribution(const AStoredLastNSU, AStoredMaxNSU: String; const AReply: TDistributionReply; ANow: TDateTime): TDistributionPlan;

function NextQueryAt(const ALastNSU, AMaxNSU: String; ALastDateTime, ANow: TDateTime): TDateTime;

function NeedsCiencia(const AState: TCienciaState; ANow: TDateTime): Boolean;

function CienciaOutcome(ABatchCStat, AEventCStat: Integer): TCienciaOutcome;

function IsCancellation(const AEventCode: String; ACStat: Integer): Boolean;

function EventStatusText(const AEventStatus: String; ARefused: Boolean; const AReason: String): String;

function ResultTitle(const AResult: TManifestResult): String;
function ResultDetail(const AResult: TManifestResult): String;

implementation

function TryParseNSU(const AText: String; out AValue: Int64): Boolean;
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

function HasMoreDocuments(const ALastNSU, AMaxNSU: String): Boolean;
var
  Last, Max: Int64;
begin
  Result:=not (TryParseNSU(ALastNSU, Last) and TryParseNSU(AMaxNSU, Max) and (Last >= Max));
end;

function CanSaveNSU(const AStoredLastNSU: String; const AReply: TDistributionReply): Boolean;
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
    Exit(True);
  end;

  Result:=TryParseNSU(AStoredLastNSU, Stored) and (Last >= Stored);
end;

function PlanDistribution(const AStoredLastNSU, AStoredMaxNSU: String; const AReply: TDistributionReply; ANow: TDateTime): TDistributionPlan;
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

function NextQueryAt(const ALastNSU, AMaxNSU: String; ALastDateTime, ANow: TDateTime): TDateTime;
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

function NeedsCiencia(const AState: TCienciaState; ANow: TDateTime): Boolean;
begin
  Result:=not (AState.HasXML or AState.IsCancelled or AState.IsRegistered or AState.IsRefused);

  if not Result then
  begin
    Exit;
  end;

  if (AState.LastTry <= ANow + CLOCK_TOLERANCE) and (ANow - AState.LastTry < QUERY_INTERVAL) then
  begin
    Exit(False);
  end;

  Result:=AState.IsNew or (ANow - AState.IssueDate <= CIENCIA_MAX_AGE_DAYS);
end;

function CienciaOutcome(ABatchCStat, AEventCStat: Integer): TCienciaOutcome;
begin
  if (ABatchCStat <> 128) or (AEventCStat = 0) then
  begin
    Exit(coFailed);
  end;

  case AEventCStat of
    // 135 e 136: evento registrado; 573: já registrado antes (duplicidade).
    135, 136, 573: Result:=coRegistered;

    // Serviço parado, consumo indevido e erro não catalogado.
    108, 109, CSTAT_EXCESSIVE_USE, 999: Result:=coFailed;

    // Fora do prazo; nota cancelada ou denegada; já há manifestação final.
    596, 650, 655: Result:=coRefusedForGood;
  else
    Result:=coRefused;
  end;
end;

function IsCancellation(const AEventCode: String; ACStat: Integer): Boolean;
begin
  // 110111: cancelamento; 110112: cancelamento por substituição.
  // 155: cancelamento aceito fora do prazo.
  Result:=((AEventCode = '110111') or (AEventCode = '110112')) and
    ((ACStat = 135) or (ACStat = 136) or (ACStat = 155));
end;

function EventStatusText(const AEventStatus: String; ARefused: Boolean; const AReason: String): String;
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

function ResultTitle(const AResult: TManifestResult): String;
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

function FormatRelease(AValue: TDateTime): String;
const
  MINUTE = 1 / (24 * 60);
begin
  Result:=FormatDateTime('hh":"nn" de "dd"/"mm', AValue + MINUTE);
end;

function ResultDetail(const AResult: TManifestResult): String;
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

  if AResult.CienciaReason <> '' then
  begin
    Result:=Result + LineEnding + 'Ciência: ' + AResult.CienciaReason;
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
