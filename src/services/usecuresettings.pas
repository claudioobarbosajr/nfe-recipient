unit USecureSettings;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, UFiscalRules, USetupRules;

type
  ESettings = class(Exception);

function ReadSecret(const Name: String): String;
procedure WriteSecret(const Name, Value: String);
function HasSecret(const Name: String): Boolean;
function SecretState(const Name: String): TSecretState;
procedure KeepSecretCopy(const Name: String);

function ReadFiscalConfig: TFiscalConfig; overload;
function ReadFiscalConfig(const AFileName: String): TFiscalConfig; overload;

function ReadFiscalConfigFor(AEnvironment: TFiscalEnvironment): TFiscalConfig;

function ReadFiscalSession: TFiscalSession; overload;
function ReadFiscalSession(const AFiscalFile, AConnectionFile: String): TFiscalSession; overload;
function ReadFiscalSessionFor(const AConfig: TFiscalConfig): TFiscalSession;

implementation

uses
  Windows, Classes, IniFiles, UDirectoryUtil, UQueryModeRules;

type
  TBlob = record
    Size: DWORD;
    Data: PByte;
  end;

function CryptUnprotectData(var Input: TBlob; Description, Entropy, Reserved,
  Prompt: Pointer; Flags: DWORD; out Output: TBlob): BOOL; stdcall; external
  'crypt32.dll' name 'CryptUnprotectData';

function CryptProtectData(var Input: TBlob; Description, Entropy, Reserved,
  Prompt: Pointer; Flags: DWORD; out Output: TBlob): BOOL; stdcall; external
  'crypt32.dll' name 'CryptProtectData';

function Root: String;
begin
  Result:=TDirectoryUtil.GetDataPath;
end;

function ReadSecret(const Name: String): String;
var
  Stream: TMemoryStream;
  Input, Output: TBlob;
  Prefix: String;
begin
  Stream:=TMemoryStream.Create;

  try
    try
      if (Name='') or (ExtractFileName(Name)<>Name) then
        raise ESettings.Create('Identificador inválido.');

      Stream.LoadFromFile(Root+Name+'.dpapi');

      if (Stream.Size=0) or (Stream.Size>65536) then
        raise ESettings.Create('Formato inválido.');

      Input.Size:=Stream.Size;
      Input.Data:=Stream.Memory;

      if not CryptUnprotectData(Input, nil, nil, nil, nil, 1, Output) then
        raise ESettings.Create('Proteção inválida.');

      try
        Prefix:='ManifestoNFe/'+Name+'/';

        if (Output.Size<=Length(Prefix)) or
            not CompareMem(Output.Data, PChar(Prefix), Length(Prefix)) then
          raise ESettings.Create('Credencial incompatível.');

        SetString(Result, PChar(Output.Data+Length(Prefix)), Output.Size-Length(Prefix));
      finally
        FillChar(Output.Data^, Output.Size, 0);
        LocalFree(HLOCAL(Output.Data));
      end;
    except
      raise ESettings.Create('Credencial protegida ausente ou inválida: '+Name+'.');
    end;
  finally
    Stream.Free;
  end;
end;

procedure WriteSecret(const Name, Value: String);
var
  Stream: TFileStream;
  Input, Output: TBlob;
  Plain, FileName: String;
begin
  if (Name='') or (ExtractFileName(Name)<>Name) or (Value='') then
    raise ESettings.Create('Credencial inválida.');

  Plain:='ManifestoNFe/'+Name+'/'+Value;
  UniqueString(Plain);
  try
    Input.Size:=Length(Plain);
    Input.Data:=PByte(PChar(Plain));

    if not CryptProtectData(Input, nil, nil, nil, nil, 1, Output) then
      raise ESettings.Create('Não foi possível proteger a senha.');
  finally
    FillChar(PChar(Plain)^, Length(Plain), 0);
  end;

  FileName:=Root+Name+'.dpapi';
  try
    Stream:=TFileStream.Create(FileName+'.novo.dpapi', fmCreate);
    try
      Stream.WriteBuffer(Output.Data^, Output.Size);
    finally
      Stream.Free;
    end;
  finally
    LocalFree(HLOCAL(Output.Data));
  end;

  if not MoveFileExW(PWideChar(UnicodeString(FileName+'.novo.dpapi')), PWideChar(UnicodeString(FileName)),
    MOVEFILE_REPLACE_EXISTING) then
    raise ESettings.Create('Não foi possível gravar a senha protegida.');
end;

function HasSecret(const Name: String): Boolean;
begin
  Result:=FileExists(Root+Name+'.dpapi');
end;

function SecretState(const Name: String): TSecretState;
begin
  if not HasSecret(Name) then
    Exit(ssMissing);

  try
    ReadSecret(Name);

    Result:=ssReady;
  except
    Result:=ssUnreadable;
  end;
end;

procedure KeepSecretCopy(const Name: String);
var
  Copy: String;
begin
  Copy:=Root+Name+'-'+FormatDateTime('yyyymmdd-hhnnss-zzz', Now)+'.anterior.dpapi';

  if not RenameFile(Root+Name+'.dpapi', Copy) then
    raise ESettings.Create('Não foi possível guardar a senha anterior.');
end;

function ReadFiscalConfig: TFiscalConfig;
begin
  Result:=ReadFiscalConfig(Root+'fiscal.ini');
end;

function ReadFiscalValues(const AFileName: String): TFiscalValues;
var
  Ini: TMemIniFile;
begin
  Result:=Default(TFiscalValues);
  Result.FileFound:=FileExists(AFileName);

  if not Result.FileFound then
  begin
    Exit;
  end;

  Ini:=TMemIniFile.Create(AFileName);
  try
    Result.Enabled:=Ini.ReadString('Fiscal', 'Habilitado', '');
    Result.Environment:=Ini.ReadString('Fiscal', 'Ambiente', '');
    Result.UF:=Ini.ReadString('Fiscal', 'UF', '');
    Result.TimeoutMS:=Ini.ReadString('Fiscal', 'TimeoutMS', '');
    Result.PfxPath:=Ini.ReadString('Fiscal', 'ArquivoPFX', '');
  finally
    Ini.Free;
  end;
end;

function CheckFiscalValues(const AValues: TFiscalValues): TFiscalConfig;
begin
  Result:=ParseFiscalConfig(AValues);

  if (Result.Environment<>feDisabled) and (Result.PfxPath<>'') and not FileExists(Result.PfxPath) then
  begin
    Result:=Default(TFiscalConfig);
    Result.Problem:='O certificado indicado em ArquivoPFX não foi encontrado.';
  end;
end;

function ReadFiscalConfig(const AFileName: String): TFiscalConfig;
begin
  try
    Result:=CheckFiscalValues(ReadFiscalValues(AFileName));
  except
    on E:Exception do
    begin
      Result:=Default(TFiscalConfig);
      Result.Problem:='Não foi possível ler o fiscal.ini.';
    end;
  end;
end;

function ReadFiscalConfigFor(AEnvironment: TFiscalEnvironment): TFiscalConfig;
var
  Values: TFiscalValues;
begin
  Values:=ReadFiscalValues(Root+'fiscal.ini');
  Values.FileFound:=True;
  Values.Enabled:='SIM';
  Values.Environment:=EnvironmentValue(AEnvironment);

  Result:=CheckFiscalValues(Values);
end;

function IsLocalFile(const AHost, AFileName: String): Boolean;
begin
  Result:=IsLocalHost(AHost) and
    (Length(AFileName)>3) and (Copy(AFileName, 2, 2)=':\') and
    FileExists(AFileName);
end;

function GetFileID(const AFileName: String; out AInfo: TByHandleFileInformation): Boolean;
var
  Handle: THandle;
begin
  AInfo:=Default(TByHandleFileInformation);

  // Acesso 0: lê só a identificação, mesmo com o banco em uso.
  Handle:=CreateFileW(PWideChar(UnicodeString(AFileName)), 0,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, 0, 0);

  if Handle=INVALID_HANDLE_VALUE then
    Exit(False);

  try
    Result:=GetFileInformationByHandle(Handle, AInfo);
  finally
    CloseHandle(Handle);
  end;
end;

function IsSameFile(const AFileName1, AFileName2: String): Boolean;
var
  Info1, Info2: TByHandleFileInformation;
begin
  if not (GetFileID(AFileName1, Info1) and GetFileID(AFileName2, Info2)) then
    Exit(True);

  Result:=(Info1.dwVolumeSerialNumber=Info2.dwVolumeSerialNumber) and
    (Info1.nFileIndexHigh=Info2.nFileIndexHigh) and
    (Info1.nFileIndexLow=Info2.nFileIndexLow);
end;

function ReadFiscalSession: TFiscalSession;
begin
  Result:=ReadFiscalSession(Root+'fiscal.ini', Root+'firebirdconnection.ini');
end;

function PlanFiscalSession(const AConfig: TFiscalConfig; const AConnectionFile: String): TFiscalSession;
var
  Ini: TMemIniFile;
  Host, Production, Homologation: String;
  Check: TDatabaseCheck;
begin
  Ini:=TMemIniFile.Create(AConnectionFile);
  try
    Host:=Trim(Ini.ReadString('Config', 'HostName', ''));
    Production:=Trim(Ini.ReadString('Config', 'DatabaseName', ''));
    Homologation:=Trim(Ini.ReadString('Config', 'DatabaseNameHomologacao', ''));
  finally
    Ini.Free;
  end;

  Production:=ResolveDatabaseName(Host, Production, ExtractFilePath(AConnectionFile));
  Homologation:=ResolveDatabaseName(Host, Homologation, ExtractFilePath(AConnectionFile));

  Check.ProductionFound:=IsLocalFile(Host, Production);
  Check.HomologationFound:=IsLocalFile(Host, Homologation);
  Check.SameFile:=Check.ProductionFound and Check.HomologationFound and IsSameFile(Production, Homologation);

  Result:=PlanSession(AConfig, Production, Homologation, Check);
end;

function ReadFiscalSession(const AFiscalFile, AConnectionFile: String): TFiscalSession;
begin
  Result:=PlanFiscalSession(ReadFiscalConfig(AFiscalFile), AConnectionFile);
end;

function ReadFiscalSessionFor(const AConfig: TFiscalConfig): TFiscalSession;
begin
  Result:=PlanFiscalSession(AConfig, Root+'firebirdconnection.ini');
end;

end.
