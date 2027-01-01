unit USecureSettingsUtil;

{$mode ObjFPC}{$H+}

interface

uses
  Windows, Classes, SysUtils, IniFiles, UFiscalUtil, USetupUtil;

const
  SECRET_PREFIX = 'NFeRecipient/';
  SECRET_DESCRIPTION = 'NFeRecipient/computer';

  CRYPTPROTECT_UI_FORBIDDEN = 1;
  CRYPTPROTECT_LOCAL_MACHINE = 4;

type

  ESettings = class(Exception);

  TBlob = record
    Size: DWORD;
    Data: PByte;
  end;

  { TSecureSettingsUtil }

  TSecureSettingsUtil = class
  private
    class function Root: String;
    class function HasPrefix(const ABlob: TBlob; const APrefix: String): Boolean;
    class function LoadSecret(const AName: String; out AIsOld: Boolean): String;
    class function ReadFiscalValues(const AFileName: String): TFiscalValues;
    class function IsLocalFile(const AHost, AFileName: String): Boolean;
    class function GetFileID(const AFileName: String; out AInfo: TByHandleFileInformation): Boolean;
    class function IsSameFile(const AFileName1, AFileName2: String): Boolean;
    class function PlanFiscalSession(const AConfig: TFiscalConfig; const AConnectionFile: String): TFiscalSession;
  public
    class function ReadSecret(const AName: String): String;
    class procedure WriteSecret(const AName, AValue: String);
    class function HasSecret(const AName: String): Boolean;
    class function IsOldSecret(const AName: String): Boolean;
    class function SecretState(const AName: String): TSecretState;
    class procedure KeepSecretCopy(const AName: String);

    class function ReadFiscalConfig: TFiscalConfig; overload;
    class function ReadFiscalConfig(const AFileName: String): TFiscalConfig; overload;

    class function ReadFiscalConfigFor(AEnvironment: TFiscalEnvironment): TFiscalConfig;

    class function ReadFiscalSession: TFiscalSession; overload;
    class function ReadFiscalSession(const AFiscalFile, AConnectionFile: String): TFiscalSession; overload;
    class function ReadFiscalSessionFor(const AConfig: TFiscalConfig): TFiscalSession;
  end;

implementation

uses
  UDirectoryUtil, UQueryModeUtil, UDataUpgradeUtil;

function CryptUnprotectData(var Input: TBlob; Description, Entropy, Reserved, Prompt: Pointer; Flags: DWORD; out Output: TBlob): BOOL; stdcall; external 'crypt32.dll' name 'CryptUnprotectData';

function CryptProtectData(var Input: TBlob; Description, Entropy, Reserved, Prompt: Pointer; Flags: DWORD; out Output: TBlob): BOOL; stdcall; external 'crypt32.dll' name 'CryptProtectData';

{ TSecureSettingsUtil }

class function TSecureSettingsUtil.Root: String;
begin
  Result:=TDirectoryUtil.GetDataPath;
end;

class function TSecureSettingsUtil.HasPrefix(const ABlob: TBlob; const APrefix: String): Boolean;
begin
  Result:=(ABlob.Size > Length(APrefix)) and CompareMem(ABlob.Data, PChar(APrefix), Length(APrefix));
end;

class function TSecureSettingsUtil.LoadSecret(const AName: String; out AIsOld: Boolean): String;
var
  Stream: TMemoryStream;
  Input, Output: TBlob;
  Description: PWideChar;
  Prefix: String;
begin
  AIsOld:=False;
  Description:=Nil;
  Stream:=TMemoryStream.Create;

  try
    try
      if (AName = '') or (ExtractFileName(AName) <> AName) then
      begin
        raise ESettings.Create('Identificador inválido.');
      end;

      Stream.LoadFromFile(Root + AName + '.dpapi');

      if (Stream.Size = 0) or (Stream.Size > 65536) then
      begin
        raise ESettings.Create('Formato inválido.');
      end;

      Input.Size:=Stream.Size;
      Input.Data:=Stream.Memory;

      if not CryptUnprotectData(Input, @Description, Nil, Nil, Nil, CRYPTPROTECT_UI_FORBIDDEN, Output) then
      begin
        raise ESettings.Create('Proteção inválida.');
      end;

      try
        AIsOld:=UnicodeString(Description) <> SECRET_DESCRIPTION;
        Prefix:=SECRET_PREFIX + AName + '/';

        if not HasPrefix(Output, Prefix) then
        begin
          Prefix:=OLD_SECRET_PREFIX + TDataUpgradeUtil.OldSecretName(AName) + '/';
          AIsOld:=True;
        end;

        if not HasPrefix(Output, Prefix) then
        begin
          raise ESettings.Create('Credencial incompatível.');
        end;

        SetString(Result, PChar(Output.Data + Length(Prefix)), Output.Size - Length(Prefix));
      finally
        FillChar(Output.Data^, Output.Size, 0);
        LocalFree(HLOCAL(Output.Data));
        LocalFree(HLOCAL(Description));
      end;
    except
      raise ESettings.Create('Credencial protegida ausente ou inválida: ' + AName + '.');
    end;
  finally
    Stream.Free;
  end;
end;

class function TSecureSettingsUtil.ReadFiscalValues(const AFileName: String): TFiscalValues;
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
    Result.Enabled:=Ini.ReadString('Fiscal', 'Enabled', '');
    Result.Environment:=Ini.ReadString('Fiscal', 'Environment', '');
    Result.UF:=Ini.ReadString('Fiscal', 'UF', '');
    Result.TimeoutMS:=Ini.ReadString('Fiscal', 'TimeoutMS', '');
    Result.PfxPath:=Ini.ReadString('Fiscal', 'PfxFile', '');
  finally
    Ini.Free;
  end;
end;

class function TSecureSettingsUtil.IsLocalFile(const AHost, AFileName: String): Boolean;
begin
  Result:=TSetupUtil.IsLocalHost(AHost) and
    (Length(AFileName) > 3) and (Copy(AFileName, 2, 2) = ':\') and
    FileExists(AFileName);
end;

class function TSecureSettingsUtil.GetFileID(const AFileName: String; out AInfo: TByHandleFileInformation): Boolean;
var
  Handle: THandle;
begin
  AInfo:=Default(TByHandleFileInformation);

  Handle:=CreateFileW(PWideChar(UnicodeString(AFileName)), 0,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, Nil, OPEN_EXISTING, 0, 0);

  if Handle = INVALID_HANDLE_VALUE then
  begin
    Result:=False;

    Exit;
  end;

  try
    Result:=GetFileInformationByHandle(Handle, AInfo);
  finally
    CloseHandle(Handle);
  end;
end;

class function TSecureSettingsUtil.IsSameFile(const AFileName1, AFileName2: String): Boolean;
var
  Info1, Info2: TByHandleFileInformation;
begin
  if not (GetFileID(AFileName1, Info1) and GetFileID(AFileName2, Info2)) then
  begin
    Result:=True;

    Exit;
  end;

  Result:=(Info1.dwVolumeSerialNumber = Info2.dwVolumeSerialNumber) and
    (Info1.nFileIndexHigh = Info2.nFileIndexHigh) and
    (Info1.nFileIndexLow = Info2.nFileIndexLow);
end;

class function TSecureSettingsUtil.PlanFiscalSession(const AConfig: TFiscalConfig; const AConnectionFile: String): TFiscalSession;
var
  Ini: TMemIniFile;
  Host, Production, Homologation: String;
  Check: TDatabaseCheck;
begin
  Ini:=TMemIniFile.Create(AConnectionFile);
  try
    Host:=Trim(Ini.ReadString('Config', 'HostName', ''));
    Production:=TSetupUtil.ChooseDatabaseName(Host, Ini.ReadString('Config', 'DatabaseName', ''), TDirectoryUtil.HasEmbeddedFirebird);
    Homologation:=Trim(Ini.ReadString('Config', HOMOLOGATION_KEY, ''));
  finally
    Ini.Free;
  end;

  Production:=TSetupUtil.ResolveDatabaseName(Host, Production, ExtractFilePath(AConnectionFile));
  Homologation:=TSetupUtil.ResolveDatabaseName(Host, Homologation, ExtractFilePath(AConnectionFile));

  Check.ProductionFound:=IsLocalFile(Host, Production);
  Check.HomologationFound:=IsLocalFile(Host, Homologation);
  Check.SameFile:=Check.ProductionFound and Check.HomologationFound and IsSameFile(Production, Homologation);

  Result:=TFiscalUtil.PlanSession(AConfig, Production, Homologation, Check);
end;

class function TSecureSettingsUtil.ReadSecret(const AName: String): String;
var
  IsOld: Boolean;
begin
  Result:=LoadSecret(AName, IsOld);
end;

class procedure TSecureSettingsUtil.WriteSecret(const AName, AValue: String);
var
  Stream: TFileStream;
  Input, Output: TBlob;
  Plain, FileName: String;
begin
  if (AName = '') or (ExtractFileName(AName) <> AName) or (AValue = '') then
  begin
    raise ESettings.Create('Credencial inválida.');
  end;

  Plain:=SECRET_PREFIX + AName + '/' + AValue;
  UniqueString(Plain);
  try
    Input.Size:=Length(Plain);
    Input.Data:=PByte(PChar(Plain));

    if not CryptProtectData(Input, PWideChar(UnicodeString(SECRET_DESCRIPTION)), Nil, Nil, Nil,
      CRYPTPROTECT_UI_FORBIDDEN or CRYPTPROTECT_LOCAL_MACHINE, Output) then
    begin
      raise ESettings.Create('Não foi possível proteger a senha.');
    end;
  finally
    FillChar(PChar(Plain)^, Length(Plain), 0);
  end;

  FileName:=Root + AName + '.dpapi';
  try
    Stream:=TFileStream.Create(FileName + '.new.dpapi', fmCreate);
    try
      Stream.WriteBuffer(Output.Data^, Output.Size);
    finally
      Stream.Free;
    end;
  finally
    LocalFree(HLOCAL(Output.Data));
  end;

  if not MoveFileExW(PWideChar(UnicodeString(FileName + '.new.dpapi')), PWideChar(UnicodeString(FileName)),
    MOVEFILE_REPLACE_EXISTING) then
  begin
    raise ESettings.Create('Não foi possível gravar a senha protegida.');
  end;
end;

class function TSecureSettingsUtil.HasSecret(const AName: String): Boolean;
begin
  Result:=FileExists(Root + AName + '.dpapi');
end;

class function TSecureSettingsUtil.IsOldSecret(const AName: String): Boolean;
begin
  try
    LoadSecret(AName, Result);
  except
    Result:=False;
  end;
end;

class function TSecureSettingsUtil.SecretState(const AName: String): TSecretState;
begin
  if not HasSecret(AName) then
  begin
    Result:=ssMissing;

    Exit;
  end;

  try
    ReadSecret(AName);

    Result:=ssReady;
  except
    Result:=ssUnreadable;
  end;
end;

class procedure TSecureSettingsUtil.KeepSecretCopy(const AName: String);
var
  FileName: String;
begin
  FileName:=Root + AName + '-' + FormatDateTime('yyyymmdd-hhnnss-zzz', Now) + '.previous.dpapi';

  if not RenameFile(Root + AName + '.dpapi', FileName) then
  begin
    raise ESettings.Create('Não foi possível guardar a senha anterior.');
  end;
end;

class function TSecureSettingsUtil.ReadFiscalConfig: TFiscalConfig;
begin
  Result:=ReadFiscalConfig(Root + FISCAL_FILE);
end;

class function TSecureSettingsUtil.ReadFiscalConfig(const AFileName: String): TFiscalConfig;
begin
  try
    Result:=TFiscalUtil.ParseFiscalConfig(ReadFiscalValues(AFileName));
  except
    on E:Exception do
    begin
      Result:=Default(TFiscalConfig);
      Result.Problem:='Não foi possível ler o fiscal.ini.';
    end;
  end;
end;

class function TSecureSettingsUtil.ReadFiscalConfigFor(AEnvironment: TFiscalEnvironment): TFiscalConfig;
var
  Values: TFiscalValues;
begin
  Values:=ReadFiscalValues(Root + FISCAL_FILE);
  Values.FileFound:=True;
  Values.Enabled:='YES';
  Values.Environment:=TQueryModeUtil.EnvironmentValue(AEnvironment);

  Result:=TFiscalUtil.ParseFiscalConfig(Values);
end;

class function TSecureSettingsUtil.ReadFiscalSession: TFiscalSession;
begin
  Result:=ReadFiscalSession(Root + FISCAL_FILE, Root + CONNECTION_FILE);
end;

class function TSecureSettingsUtil.ReadFiscalSession(const AFiscalFile, AConnectionFile: String): TFiscalSession;
begin
  Result:=PlanFiscalSession(ReadFiscalConfig(AFiscalFile), AConnectionFile);
end;

class function TSecureSettingsUtil.ReadFiscalSessionFor(const AConfig: TFiscalConfig): TFiscalSession;
begin
  Result:=PlanFiscalSession(AConfig, Root + CONNECTION_FILE);
end;

end.
