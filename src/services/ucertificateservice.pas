unit UCertificateService;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, ACBrDFeSSL, UEnterpriseModel, UEnterpriseRules, UFiscalRules;

type

  TCertificateSource = record
    Kind: TCertificateKind;
    FileName: String;
    SecretName: String;
    Problem: String;
  end;

  { ICertificateService }

  ICertificateService = interface
    ['{5B1C2A0E-7B0B-4E0C-9C55-3C6E2B9A7D14}']

    function Locate(AEnterprise: TEnterpriseModel; const AConfig: TFiscalConfig): TCertificateSource;

    function Read(const AFileName, APassword: String): TCertificateInfo;
    function ReadFrom(ASSL: TDFeSSL): TCertificateInfo;
    function ReadSource(const ASource: TCertificateSource): TCertificateInfo;

    procedure Store(const ACNPJ, AFileName, APassword: String);

  end;

  { TCertificateService }

  TCertificateService = class(TInterfacedObject, ICertificateService)
  private
    function GetFileName(const ACNPJ, ASuffix: String): String;

  public
    function Locate(AEnterprise: TEnterpriseModel; const AConfig: TFiscalConfig): TCertificateSource;

    function Read(const AFileName, APassword: String): TCertificateInfo;
    function ReadFrom(ASSL: TDFeSSL): TCertificateInfo;
    function ReadSource(const ASource: TCertificateSource): TCertificateInfo;

    procedure Store(const ACNPJ, AFileName, APassword: String);

  end;

implementation

uses
  LazFileUtils, FileUtil, UDirectoryUtil, USecureSettings;

{ TCertificateService }

function TCertificateService.GetFileName(const ACNPJ, ASuffix: String): String;
begin
  Result:=TDirectoryUtil.GetCertificatePath + NormalizeCNPJ(ACNPJ) + ASuffix + '.pfx';
end;

function TCertificateService.Locate(AEnterprise: TEnterpriseModel; const AConfig: TFiscalConfig): TCertificateSource;
begin
  Result:=Default(TCertificateSource);
  Result.FileName:=GetFileName(AEnterprise.CNPJ, '');
  Result.SecretName:=CertificateSecretName(AEnterprise.CNPJ);

  Result.Kind:=ChooseCertificate(
    AEnterprise.ID,
    FileExists(Result.FileName),
    HasSecret(Result.SecretName),
    Result.Problem
  );

  if Result.Kind = ckLegacy then
  begin
    Result.SecretName:=LEGACY_SECRET;
    Result.FileName:=AConfig.PfxPath;

    if Result.FileName = '' then
    begin
      Result.FileName:=TDirectoryUtil.GetDataPath + 'certificado.pfx';
    end;
  end;
end;

function TCertificateService.ReadFrom(ASSL: TDFeSSL): TCertificateInfo;
begin
  Result:=Default(TCertificateInfo);

  try
    ASSL.CarregarCertificado;
  except
    on E:Exception do
    begin
      Result.Problem:='Não foi possível abrir o certificado: senha incorreta ou arquivo inválido.';

      if Pos('bibliotecas do OpenSSL', E.Message) > 0 then
      begin
        Result.Problem:='As bibliotecas do OpenSSL não foram encontradas na pasta do programa.';
      end;

      Exit;
    end;
  end;

  Result.Loaded:=True;
  Result.CNPJ:=ASSL.CertCNPJ;
  Result.ValidFrom:=ASSL.DadosCertificado.DataInicioValidade;
  Result.ValidUntil:=ASSL.CertDataVenc;

  try
    Result.HasPrivateKey:=ASSL.CalcHash(AnsiString('teste'), dgstSHA256, outBase64, True) <> '';
  except
    Result.HasPrivateKey:=False;
  end;
end;

function TCertificateService.Read(const AFileName, APassword: String): TCertificateInfo;
var
  SSL: TDFeSSL;
begin
  Result:=Default(TCertificateInfo);

  if not FileExists(AFileName) then
  begin
    Result.Problem:='O arquivo do certificado não foi encontrado.';

    Exit;
  end;

  SSL:=TDFeSSL.Create;
  try
    SSL.SSLCryptLib:=cryOpenSSL;
    SSL.ArquivoPFX:=AFileName;
    SSL.Senha:=APassword;

    Result:=ReadFrom(SSL);
  finally
    SSL.Free;
  end;
end;

function TCertificateService.ReadSource(const ASource: TCertificateSource): TCertificateInfo;
begin
  Result:=Default(TCertificateInfo);
  Result.Problem:=ASource.Problem;

  if Result.Problem <> '' then
  begin
    Exit;
  end;

  try
    Result:=Read(ASource.FileName, ReadSecret(ASource.SecretName));
  except
    on E:ESettings do
    begin
      Result.Problem:=E.Message;
    end;
  end;
end;

procedure TCertificateService.Store(const ACNPJ, AFileName, APassword: String);
var
  Target, Incoming, Previous: String;
  HadPrevious, Moved: Boolean;
begin
  Target:=GetFileName(ACNPJ, '');
  Incoming:=GetFileName(ACNPJ, '.novo');
  Previous:=GetFileName(ACNPJ, '.anterior');

  if not CopyFile(AFileName, Incoming, [cffOverwriteFile]) then
  begin
    raise Exception.Create('Não foi possível copiar o certificado para a pasta do programa.');
  end;

  HadPrevious:=FileExists(Target);
  Moved:=False;
  try
    if HadPrevious then
    begin
      DeleteFile(Previous);

      if not RenameFile(Target, Previous) then
      begin
        raise Exception.Create('O certificado atual está em uso e não pôde ser trocado.');
      end;
    end;

    Moved:=True;

    if not RenameFile(Incoming, Target) then
    begin
      raise Exception.Create('Não foi possível gravar o certificado.');
    end;

    WriteSecret(CertificateSecretName(ACNPJ), APassword);
  except
    DeleteFile(Incoming);

    if Moved then
    begin
      DeleteFile(Target);

      if HadPrevious then
      begin
        RenameFile(Previous, Target);
      end;
    end;

    raise;
  end;

  DeleteFile(Previous);
end;

end.
