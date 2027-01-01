unit USimulatedSefaz;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Contnrs, ACBrNFe, UNFeManifestService;

type

  TSimulatedReply = (srNormal, srTimeout, srEmpty, srHTML, srCutXML, srCutDocument, srRejection);

  TSimulatedDocument = class
  public
    CNPJ: String;
    NSU: Integer;
    Schema: String;
    XML: String;
  end;

  { TSimulatedSefaz }

  TSimulatedSefaz = class
  private
    FDocuments: TObjectList;

    function Distribution(const ARequest: String): String;
    function Event(const ARequest: String): String;

  public
    NextReply: TSimulatedReply;
    RejectionCode: Integer;
    RejectionText: String;

    // Status of the batch and of the acknowledgment event; 0 in the event: batch without event.
    EventReply: TSimulatedReply;
    BatchCStat: Integer;
    EventCStat: Integer;

    BeforeReply: TNotifyEvent;

    Distributions: TStringList;
    Events: TStringList;
    URLs: TStringList;

    constructor Create;
    destructor Destroy; override;

    procedure Add(const ACNPJ: String; ANSU: Integer; const ASchema, AXML: String);

    procedure Transmit(const Dados, URL, SoapAction, MimeType: String; var Resposta: String; var HTTPResultCode, InternalErrorCode: Integer);

  end;

  { TSimulatedManifestService }

  TSimulatedManifestService = class(TNFeManifestService)
  protected
    function CreateACBrNFe: TACBrNFe; override;

  public
    Sefaz: TSimulatedSefaz;

  end;

function TagValue(const AXML, ATag: String): String;

implementation

uses
  StrUtils, synacode, ACBrCompress;

const
  PAGE_SIZE = 50;
  NAMESPACE = 'xmlns="http://www.portalfiscal.inf.br/nfe"';

function TagValue(const AXML, ATag: String): String;
var
  First, Last: Integer;
begin
  Result:='';

  First:=Pos('<' + ATag + '>', AXML);
  Last:=Pos('</' + ATag + '>', AXML);

  if (First > 0) and (Last > First) then
  begin
    First:=First + Length(ATag) + 2;
    Result:=Copy(AXML, First, Last - First);
  end;
end;

function Envelope(const AResultTag, AXML: String): String;
begin
  Result:='<?xml version="1.0" encoding="utf-8"?><soap:Envelope xmlns:soap="http://www.w3.org/2003/05/soap-envelope"><soap:Body>' +
    '<' + AResultTag + '>' + AXML + '</' + AResultTag + '></soap:Body></soap:Envelope>';
end;

{ TSimulatedManifestService }

function TSimulatedManifestService.CreateACBrNFe: TACBrNFe;
begin
  Result:=inherited CreateACBrNFe;

  Result.OnTransmit:=@Sefaz.Transmit;

  // Second barrier: without the event, the connection would go to a closed port.
  Result.Configuracoes.WebServices.ProxyHost:='127.0.0.1';
  Result.Configuracoes.WebServices.ProxyPort:='1';
end;

{ TSimulatedSefaz }

constructor TSimulatedSefaz.Create;
begin
  inherited Create;

  FDocuments:=TObjectList.Create(True);
  Distributions:=TStringList.Create;
  Events:=TStringList.Create;
  URLs:=TStringList.Create;

  BatchCStat:=128;
  EventCStat:=135;
end;

destructor TSimulatedSefaz.Destroy;
begin
  URLs.Free;
  Events.Free;
  Distributions.Free;
  FDocuments.Free;

  inherited Destroy;
end;

procedure TSimulatedSefaz.Add(const ACNPJ: String; ANSU: Integer; const ASchema, AXML: String);
var
  Document: TSimulatedDocument;
begin
  Document:=TSimulatedDocument.Create;
  Document.CNPJ:=ACNPJ;
  Document.NSU:=ANSU;
  Document.Schema:=ASchema;
  Document.XML:=AXML;

  FDocuments.Add(Document);
end;

function TSimulatedSefaz.Distribution(const ARequest: String): String;
var
  Document: TSimulatedDocument;
  CNPJ, Batch, Zip: String;
  Asked, Last, Max, Count, CStat, I: Integer;
  Reason: String;
  Reply: TSimulatedReply;
begin
  Reply:=NextReply;
  NextReply:=srNormal;

  CNPJ:=TagValue(ARequest, 'CNPJ');
  Asked:=StrToInt(TagValue(ARequest, 'ultNSU'));

  Distributions.Add(CNPJ + '=' + TagValue(ARequest, 'ultNSU'));

  Batch:='';
  Last:=Asked;
  Max:=Asked;
  Count:=0;

  for I:=0 to FDocuments.Count-1 do
  begin
    Document:=TSimulatedDocument(FDocuments[I]);

    if (Document.CNPJ <> CNPJ) or (Document.NSU <= Asked) then
    begin
      Continue;
    end;

    Max:=Document.NSU;

    if Count = PAGE_SIZE then
    begin
      Continue;
    end;

    Inc(Count);
    Last:=Document.NSU;
    Zip:=GZipCompress(Document.XML);

    if (Reply = srCutDocument) and (Count = 2) then
    begin
      Zip:=Copy(Zip, 1, Length(Zip) div 2);
    end;

    Batch:=Batch + Format('<docZip NSU="%.15d" schema="%s">%s</docZip>', [Document.NSU, Document.Schema, EncodeBase64(Zip)]);
  end;

  CStat:=138;
  Reason:='Documento(s) localizado(s)';

  if Count = 0 then
  begin
    CStat:=137;
    Reason:='Nenhum documento localizado';
  end;

  if Reply = srRejection then
  begin
    CStat:=RejectionCode;
    Reason:=RejectionText;
    Batch:='';
    Last:=Asked;
    Max:=0;
  end;

  if Batch <> '' then
  begin
    Batch:='<loteDistDFeInt>' + Batch + '</loteDistDFeInt>';
  end;

  Result:='<retDistDFeInt versao="1.01" ' + NAMESPACE + '><tpAmb>2</tpAmb><verAplic>TESTE</verAplic>' +
    Format('<cStat>%d</cStat><xMotivo>%s</xMotivo><dhResp>%s-03:00</dhResp><ultNSU>%.15d</ultNSU><maxNSU>%.15d</maxNSU>', [
      CStat, Reason, FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now), Last, Max]) + Batch + '</retDistDFeInt>';

  if Reply = srCutXML then
  begin
    Result:=Copy(Result, 1, Length(Result) div 2);
  end;

  Result:=Envelope('nfeDistDFeInteresseResult', Result);

  case Reply of
    srEmpty: Result:='';
    srHTML: Result:='<html><body>503 Service Unavailable</body></html>';
    srTimeout: Result:='TIMEOUT';
  end;
end;

function TSimulatedSefaz.Event(const ARequest: String): String;
var
  Key: String;
begin
  Key:=TagValue(ARequest, 'chNFe');

  Events.Add(TagValue(ARequest, 'CNPJ') + '=' + Key);

  if EventReply = srTimeout then
  begin
    Exit('TIMEOUT');
  end;

  Result:='<retEnvEvento versao="1.00" ' + NAMESPACE + '><idLote>1</idLote><tpAmb>2</tpAmb><verAplic>TESTE</verAplic><cOrgao>91</cOrgao>' +
    Format('<cStat>%d</cStat><xMotivo>Situacao do lote</xMotivo>', [BatchCStat]);

  if EventCStat <> 0 then
  begin
    Result:=Result + '<retEvento versao="1.00"><infEvento><tpAmb>2</tpAmb><verAplic>TESTE</verAplic><cOrgao>91</cOrgao>' +
      Format('<cStat>%d</cStat><xMotivo>Situacao do evento</xMotivo><chNFe>%s</chNFe>', [EventCStat, Key]) +
      '<tpEvento>210210</tpEvento><xEvento>Ciencia da Operacao</xEvento><nSeqEvento>1</nSeqEvento>' +
      '<dhRegEvento>' + FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now) + '-03:00</dhRegEvento></infEvento></retEvento>';
  end;

  Result:=Envelope('nfeRecepcaoEventoNFResult', Result + '</retEnvEvento>');
end;

procedure TSimulatedSefaz.Transmit(const Dados, URL, SoapAction, MimeType: String; var Resposta: String; var HTTPResultCode,
  InternalErrorCode: Integer);
begin
  URLs.Add(URL);

  if Pos('<distDFeInt', Dados) > 0 then
  begin
    if Assigned(BeforeReply) then
    begin
      BeforeReply(Self);
    end;

    Resposta:=Distribution(Dados);
  end
  else if Pos('<envEvento', Dados) > 0 then
  begin
    Resposta:=Event(Dados);
  end
  else
  begin
    raise Exception.Create('Pedido inesperado: ' + SoapAction);
  end;

  HTTPResultCode:=200;

  if Resposta = 'TIMEOUT' then
  begin
    Resposta:='';
    HTTPResultCode:=0;
    InternalErrorCode:=10060;
  end;
end;

end.
