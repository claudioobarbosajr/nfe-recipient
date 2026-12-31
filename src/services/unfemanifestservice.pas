unit UNFeManifestService;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, TypInfo, UDirectoryUtil, ULogService, UEnterpriseModel, ACBrNFe, ACBrBase, ACBrDFe.Conversao, ACBrDFeSSL,
    ACBrDFeComum.RetDistDFeInt, UIRepositoryProvider, UNFeManifestRules, UFiscalRules, UEnterpriseRules, UCertificateService;

type

  { INFeManifestService }

  INFeManifestService = interface
    ['{2A8CE5F6-6453-477B-8FB3-C17292C8C9FA}']

    function ManifestDistCheck: TManifestResult;

  end;

  { TNFeManifestService }

  TNFeManifestService = class(TInterfacedObject, INFeManifestService)
  private
    FRepository: IRepositoryProvider;
    FEnterprise: TEnterpriseModel;
    FLogger: ILogger;
    FConfig: TFiscalConfig;
    FCertificate: ICertificateService;

    procedure LoadSettings(AACBrNFe: TACBrNFe);
    procedure CheckCertificate(AACBrNFe: TACBrNFe);

    procedure QueryDistribution(AACBrNFe: TACBrNFe; ANewKeys: TStrings; var AResult: TManifestResult);
    procedure SaveDistribution(AReturn: TRetDistDFeInt; const APlan: TDistributionPlan; ANewKeys: TStrings);
    procedure SaveNote(AItem: TdocZipCollectionItem; ANewKeys: TStrings);
    function SaveCancellation(AItem: TdocZipCollectionItem): Boolean;

    procedure SendCiencias(AACBrNFe: TACBrNFe; ANewKeys: TStrings; var AResult: TManifestResult);
    function SendCiencia(AACBrNFe: TACBrNFe; const ANFeKey: String; out AReason: String): TCienciaOutcome;
    procedure SaveCiencia(const ANFeKey: String; AOutcome: TCienciaOutcome; const AReason: String);

  protected
    function CreateACBrNFe: TACBrNFe; virtual;

  public
    constructor Create(AEnterprise: TEnterpriseModel; ARepository: IRepositoryProvider; ALogger: ILogger; const AConfig: TFiscalConfig);
    destructor Destroy; override;

    function ManifestDistCheck: TManifestResult;

  end;

implementation

uses
  LazUTF8, synacode, ACBrUtil.FilesIO, UNFeManifestModel, USecureSettings;

const
  EVENT_STATUS_CIENCIA = 'CIÊNCIA DA OPERAÇÃO';

  REASON_LENGTH = 255;

{ TNFeManifestService }

function TNFeManifestService.CreateACBrNFe: TACBrNFe;
begin
  Result:=TACBrNFe.Create(Nil);
end;

procedure TNFeManifestService.CheckCertificate(AACBrNFe: TACBrNFe);
var
  Problem: String;
begin
  Problem:=CertificateProblem(FCertificate.ReadFrom(AACBrNFe.SSL), FEnterprise.CNPJ, Now);

  if Problem <> '' then
  begin
    raise Exception.Create(Problem);
  end;
end;

procedure TNFeManifestService.LoadSettings(AACBrNFe: TACBrNFe);
var
  Ambiente: TACBrTipoAmbiente;
  Source: TCertificateSource;
begin
  case FConfig.Environment of
    feHomologation: Ambiente:=taHomologacao;
    feProduction: Ambiente:=taProducao;
  else
    raise Exception.Create('Consulta desativada no fiscal.ini.');
  end;

  AACBrNFe.Configuracoes.WebServices.Ambiente:=Ambiente;

  AACBrNFe.Configuracoes.WebServices.UF:=EffectiveUF(FEnterprise.UF, FConfig.UF);

  with AACBrNFe.Configuracoes.Geral do
  begin
    SSLLib:=libOpenSSL;
    SSLCryptLib:=cryOpenSSL;
    SSLHttpLib:=httpOpenSSL;
    SSLXmlSignLib:=xsLibXml2;
  end;

  {with AACBrNFe.Configuracoes.Geral do
  begin
    SSLLib := libWinCrypt;
    SSLCryptLib := cryWinCrypt;
    SSLHttpLib := httpWinHttp;
    SSLXmlSignLib := xsLibXml2;
  end;}

  //AACBrNFe.Configuracoes.Certificados.NumeroSerie:='5A5FB3E1104E8AF3';

  Source:=FCertificate.Locate(FEnterprise, FConfig);

  if Source.Problem <> '' then
  begin
    raise Exception.Create(Source.Problem);
  end;

  AACBrNFe.Configuracoes.Certificados.ArquivoPFX:=Source.FileName;
  AACBrNFe.Configuracoes.Certificados.Senha:=ReadSecret(Source.SecretName);

  AACBrNFe.Configuracoes.WebServices.TimeOut:=FConfig.TimeoutMS;

  AACBrNFe.Configuracoes.Arquivos.PathSalvar:=TDirectoryUtil.GetNFePath(FConfig.Environment = feHomologation) + NormalizeCNPJ(FEnterprise.CNPJ) + PathDelim;

  AACBrNFe.Configuracoes.Arquivos.SepararPorModelo:=True;
  AACBrNFe.Configuracoes.Arquivos.SepararPorAno:=True;
  AACBrNFe.Configuracoes.Arquivos.SepararPorMes:=True;
  AACBrNFe.Configuracoes.Arquivos.Salvar:=True;
end;

constructor TNFeManifestService.Create(AEnterprise: TEnterpriseModel; ARepository: IRepositoryProvider; ALogger: ILogger; const AConfig: TFiscalConfig);
begin
  inherited Create;

  FEnterprise:=AEnterprise;
  FRepository:=ARepository;
  FLogger:=ALogger;
  FConfig:=AConfig;
  FCertificate:=TCertificateService.Create;
end;

destructor TNFeManifestService.Destroy;
begin
  inherited Destroy;
end;

function TNFeManifestService.ManifestDistCheck: TManifestResult;
var
  ACBrNFe: TACBrNFe;
  NewKeys: TStringList;
begin
  Result:=Default(TManifestResult);

  if not Assigned(FEnterprise) then
  begin
    raise Exception.Create('Empresa não cadastrada.');
  end;

  if FEnterprise.IsActive <> 1 then
  begin
    raise Exception.Create('A empresa está desativada.');
  end;

  if not IsValidCNPJ(FEnterprise.CNPJ) then
  begin
    raise Exception.Create('O CNPJ da empresa é inválido. Corrija-o em Empresas.');
  end;

  NewKeys:=TStringList.Create;
  ACBrNFe:=CreateACBrNFe;
  try
    LoadSettings(ACBrNFe);
    CheckCertificate(ACBrNFe);

    if NextQueryAt(FEnterprise.LastReturnNSU, FEnterprise.MaxReturnNSU, FEnterprise.LastDateTime, Now) = 0 then
    begin
      QueryDistribution(ACBrNFe, NewKeys, Result);
    end;

    Result.NextQuery:=NextQueryAt(FEnterprise.LastReturnNSU, FEnterprise.MaxReturnNSU, FEnterprise.LastDateTime, Now);
    Result.HasMore:=HasMoreDocuments(FEnterprise.LastReturnNSU, FEnterprise.MaxReturnNSU);

    SendCiencias(ACBrNFe, NewKeys, Result);
  finally
    ACBrNFe.Free;
    NewKeys.Free;
  end;
end;

procedure TNFeManifestService.QueryDistribution(AACBrNFe: TACBrNFe; ANewKeys: TStrings; var AResult: TManifestResult);
var
  Return: TRetDistDFeInt;
  Reply: TDistributionReply;
  Plan: TDistributionPlan;
  ErrorMessage: String;
begin
  AResult.Queried:=True;

  ErrorMessage:='';
  Reply:=Default(TDistributionReply);
  Reply.Complete:=True;

  try
    AACBrNFe.DistribuicaoDFePorUltNSU(
      AACBrNFe.Configuracoes.WebServices.UFCodigo,
      NormalizeCNPJ(FEnterprise.CNPJ),
      FEnterprise.LastReturnNSU
    );
  except
    on E:Exception do
    begin
      Reply.Complete:=False;
      ErrorMessage:=E.Message;
    end;
  end;

  Return:=AACBrNFe.WebServices.DistribuicaoDFe.retDistDFeInt;

  if Assigned(Return) then
  begin
    Reply.CStat:=Return.cStat;
    Reply.LastNSU:=Return.ultNSU;
    Reply.MaxNSU:=Return.maxNSU;
  end;

  Plan:=PlanDistribution(FEnterprise.LastReturnNSU, FEnterprise.MaxReturnNSU, Reply, Now);

  if not Plan.SaveNSU then
  begin
    if Reply.CStat = 0 then
    begin
      AResult.Problem:='Sem resposta válida da SEFAZ: ' + ErrorMessage;
    end
    else if Reply.CStat in [CSTAT_NO_DOCUMENTS, CSTAT_DOCUMENTS_FOUND] then
    begin
      AResult.Problem:='Retorno da SEFAZ incompleto ou com NSU inválido; nada foi gravado. ' + ErrorMessage;
    end
    else
    begin
      AResult.Problem:=Format('Rejeição %d: %s', [Reply.CStat, Return.xMotivo]);
    end;

    FLogger.Save(tlError, Format(
      'Distribuição não gravada. cStat=%d; motivo=%s; ultNSU devolvido=%s; maxNSU devolvido=%s; NSU mantido=%s; erro=%s', [
      Reply.CStat,
      AResult.Problem,
      Reply.LastNSU,
      Reply.MaxNSU,
      FEnterprise.LastReturnNSU,
      ErrorMessage
    ]));
  end;

  if not Plan.SaveDateTime then
  begin
    Exit;
  end;

  try
    SaveDistribution(Return, Plan, ANewKeys);

    AResult.NewNotes:=ANewKeys.Count;
  except
    on E:Exception do
    begin
      ANewKeys.Clear;

      AResult.Problem:='Erro ao gravar a consulta; o NSU não avançou. ' + E.Message;

      FLogger.Save(tlError, AResult.Problem);
    end;
  end;
end;

procedure TNFeManifestService.SaveDistribution(AReturn: TRetDistDFeInt; const APlan: TDistributionPlan; ANewKeys: TStrings);
var
  Current: TEnterpriseModel;
  I: Integer;
begin
  Current:=Nil;

  FRepository.StartTransaction;
  try
    try
      Current:=FRepository.Enterprise.FindByID(FEnterprise.ID);

      if not Assigned(Current) or (Current.LastReturnNSU <> FEnterprise.LastReturnNSU) then
      begin
        raise Exception.Create('O NSU foi alterado por outra consulta.');
      end;

      if APlan.SaveNSU then
      begin
        for I:=0 to AReturn.docZip.Count-1 do
        begin
          if not SaveCancellation(AReturn.docZip.Items[I]) then
          begin
            SaveNote(AReturn.docZip.Items[I], ANewKeys);
          end;
        end;

        Current.LastReturnNSU:=AReturn.ultNSU;
        Current.MaxReturnNSU :=AReturn.maxNSU;
      end;

      Current.LastDateTime:=APlan.LastDateTime;

      FRepository.Enterprise.Update(Current);

      FRepository.Commit;
    except
      FRepository.Rollback;

      raise;
    end;

    FEnterprise.LastReturnNSU:=Current.LastReturnNSU;
    FEnterprise.MaxReturnNSU :=Current.MaxReturnNSU;
    FEnterprise.LastDateTime :=Current.LastDateTime;
  finally
    Current.Free;
  end;
end;

function TNFeManifestService.SaveCancellation(AItem: TdocZipCollectionItem): Boolean;
var
  NFeKey: String;
begin
  NFeKey:='';

  // O resumo só existe para evento aceito; o evento completo traz a situação.
  if IsCancellation(TpEventoToStr(AItem.resEvento.tpEvento), 135) then
  begin
    NFeKey:=Trim(AItem.resEvento.chDFe);
  end
  else if IsCancellation(TpEventoToStr(AItem.procEvento.tpEvento), AItem.procEvento.RetinfEvento.cStat) then
  begin
    NFeKey:=Trim(AItem.procEvento.chDFe);
  end;

  Result:=NFeKey <> '';

  if Result then
  begin
    FRepository.NFeManifest.Cancel(FEnterprise.ID, NFeKey);
  end;
end;

procedure TNFeManifestService.SaveNote(AItem: TdocZipCollectionItem; ANewKeys: TStrings);
var
  NFeManifest: TNFeManifestModel;
  NFeKey: String;
  OriginalXML: String;
begin
  NFeKey:=Trim(AItem.resDFe.chDFe);

  if NFeKey = '' then
  begin
    if AItem.schema in [schresNFe, schprocNFe] then
    begin
      raise Exception.Create('NF-e sem chave no NSU ' + AItem.NSU + '.');
    end;

    Exit;
  end;

  OriginalXML:='';

  if Pos('<nfeProc', AItem.XML) > 0 then
  begin
    OriginalXML:=UnZip(DecodeBase64(AItem.InfZip));
  end;

  NFeManifest:=FRepository.NFeManifest.FindByNFeKey(FEnterprise.ID, NFeKey);
  try
    if not Assigned(NFeManifest) then
    begin
      NFeManifest:=TNFeManifestModel.Create;

      NFeManifest.IDEnterprise:=FEnterprise.ID;
      NFeManifest.NFeKey      :=NFeKey;
      NFeManifest.SchemaXML   :='4.00';
      NFeManifest.IssueDate   :=AItem.resDFe.dhEmi;
      NFeManifest.Issuer      :=UTF8UpperCase(AItem.resDFe.xNome);
      NFeManifest.TotalValue  :=AItem.resDFe.vNF;
      NFeManifest.EventStatus :='';
      NFeManifest.OriginalXML :=OriginalXML;
      NFeManifest.IsCancelled :=Ord(FRepository.NFeManifest.IsCancelled(FEnterprise.ID, NFeKey));

      FRepository.NFeManifest.Insert(NFeManifest);

      ANewKeys.Add(NFeKey);
    end
    else if (Trim(NFeManifest.XML) = '') and (OriginalXML <> '') then
    begin
      NFeManifest.OriginalXML:=OriginalXML;

      FRepository.NFeManifest.Update(NFeManifest);
    end;
  finally
    NFeManifest.Free;
  end;

  if AItem.resDFe.cSitDFe = snCancelado then
  begin
    FRepository.NFeManifest.Cancel(FEnterprise.ID, NFeKey);
  end;
end;

procedure TNFeManifestService.SendCiencias(AACBrNFe: TACBrNFe; ANewKeys: TStrings; var AResult: TManifestResult);
var
  Notes: TNFeManifestList;
  Note: TNFeManifestModel;
  State: TCienciaState;
  Keys: TStringList;
  Reason: String;
  Reference: TDateTime;
  I: Integer;
begin
  Keys:=TStringList.Create;
  try
    Reference:=Now;

    Notes:=FRepository.NFeManifest.FindByEnterprise(FEnterprise.ID);
    try
      for I:=0 to Notes.Count-1 do
      begin
        Note:=Notes[I];

        State.HasXML      :=Trim(Note.XML) <> '';
        State.IsCancelled :=Note.IsCancelled = 1;
        State.IsRegistered:=Trim(Note.EventStatus) <> '';
        State.IsRefused   :=Note.CienciaRefused = 1;
        State.IsNew       :=ANewKeys.IndexOf(Trim(Note.NFeKey)) >= 0;
        State.IssueDate   :=Note.IssueDate;
        State.LastTry     :=Note.CienciaLastTry;

        if NeedsCiencia(State, Reference) then
        begin
          Keys.Add(Trim(Note.NFeKey));
        end;
      end;
    finally
      Notes.Free;
    end;

    for I:=0 to Keys.Count-1 do
    begin
      case SendCiencia(AACBrNFe, Keys[I], Reason) of
        coRegistered: Inc(AResult.Registered);
        coFailed: Inc(AResult.Failed);
      else
        Inc(AResult.Refused);
      end;

      if Reason <> '' then
      begin
        AResult.CienciaReason:=Reason;
      end;
    end;
  finally
    Keys.Free;
  end;
end;

function TNFeManifestService.SendCiencia(AACBrNFe: TACBrNFe; const ANFeKey: String; out AReason: String): TCienciaOutcome;
var
  BatchCStat, EventCStat: Integer;
begin
  Result:=coFailed;
  AReason:='';

  try
    AACBrNFe.EventoNFe.Evento.Clear;

    with AACBrNFe.EventoNFe.Evento.New do
    begin
      InfEvento.tpAmb      :=AACBrNFe.Configuracoes.WebServices.Ambiente;
      InfEvento.cOrgao     :=91;
      InfEvento.CNPJ       :=NormalizeCNPJ(FEnterprise.CNPJ);
      InfEvento.chNFe      :=ANFeKey;
      InfEvento.dhEvento   :=Now;
      InfEvento.tpEvento   :=teManifDestCiencia;
      InfEvento.nSeqEvento :=1;
    end;

    AACBrNFe.EnviarEvento(1);

    BatchCStat:=AACBrNFe.WebServices.EnvEvento.cStat;
    EventCStat:=0;
    AReason:=Format('%d - %s', [BatchCStat, AACBrNFe.WebServices.EnvEvento.xMotivo]);

    if AACBrNFe.WebServices.EnvEvento.EventoRetorno.retEvento.Count > 0 then
    begin
      with AACBrNFe.WebServices.EnvEvento.EventoRetorno.retEvento.Items[0].RetInfEvento do
      begin
        EventCStat:=cStat;
        AReason:=Format('%d - %s', [cStat, xMotivo]);
      end;
    end;

    Result:=CienciaOutcome(BatchCStat, EventCStat);

    if Result = coRegistered then
    begin
      AReason:='';
    end
    else
    begin
      FLogger.Save(tlError, Format(
        'Ciência recusada. chave=%s; cStat do lote=%d; cStat do evento=%d; motivo=%s', [
        ANFeKey,
        BatchCStat,
        EventCStat,
        AReason
      ]));
    end;
  except
    on E:Exception do
    begin
      AReason:=E.Message;

      FLogger.Save(tlError, Format(
        'Ciência não enviada. chave=%s; cStat do lote=%d; erro=%s', [
        ANFeKey,
        AACBrNFe.WebServices.EnvEvento.cStat,
        E.Message
      ]));
    end;
  end;

  AReason:=UTF8Copy(StringReplace(StringReplace(AReason, #13, '', [rfReplaceAll]), #10, ' ', [rfReplaceAll]), 1, REASON_LENGTH);

  try
    SaveCiencia(ANFeKey, Result, AReason);
  except
    on E:Exception do
    begin
      FLogger.Save(tlError, Format(
        'Resultado da ciência não gravado. chave=%s; aceita=%s; erro=%s', [
        ANFeKey,
        BoolToStr(Result = coRegistered, 'sim', 'não'),
        E.Message
      ]));

      Result:=coFailed;
      AReason:='O resultado não foi gravado no banco.';
    end;
  end;
end;

procedure TNFeManifestService.SaveCiencia(const ANFeKey: String; AOutcome: TCienciaOutcome; const AReason: String);
var
  NFeManifest: TNFeManifestModel;
begin
  NFeManifest:=Nil;

  FRepository.StartTransaction;
  try
    try
      NFeManifest:=FRepository.NFeManifest.FindByNFeKey(FEnterprise.ID, ANFeKey);

      if not Assigned(NFeManifest) then
      begin
        raise Exception.Create('Nota não encontrada.');
      end;

      NFeManifest.CienciaAttempts:=NFeManifest.CienciaAttempts + 1;
      NFeManifest.CienciaLastTry:=Now;
      NFeManifest.CienciaReason:=AReason;

      if AOutcome = coRegistered then
      begin
        NFeManifest.EventStatus:=EVENT_STATUS_CIENCIA;
      end
      else if AOutcome in [coRefused, coRefusedForGood] then
      begin
        NFeManifest.CienciaRefusals:=NFeManifest.CienciaRefusals + 1;
        NFeManifest.CienciaRefused:=Ord((AOutcome = coRefusedForGood) or (NFeManifest.CienciaRefusals >= CIENCIA_MAX_REFUSALS));
      end;

      FRepository.NFeManifest.Update(NFeManifest);

      FRepository.Commit;
    except
      FRepository.Rollback;

      raise;
    end;
  finally
    NFeManifest.Free;
  end;
end;

end.
