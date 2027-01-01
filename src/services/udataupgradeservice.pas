unit UDataUpgradeService;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, ULogService;

type

  { TDataUpgradeService }

  TDataUpgradeService = class
  private
    FLogger: ILogger;
    FDataPath: String;
    FBackupPath: String;

    function IsLocalDatabase: Boolean;
    function CanRenameDatabase: Boolean;
    function IsDatabaseRenamed: Boolean;

    function NewFiscalText: String;
    function NewConnectionText: String;

    function FindOldSecrets: TStringList;
    function HasOldData: Boolean;

    procedure BackupSettings;
    procedure MoveFile(const AOldName, ANewName: String);
    procedure MoveFolder(const AOldPath, ANewPath: String);
    procedure UpgradeDatabaseName;
    procedure UpgradeSettings;
    procedure UpgradeSecrets;

  public
    constructor Create(ALogger: ILogger);

    procedure Run;

  end;

implementation

uses
  IniFiles, FileUtil, LazFileUtils, UConfigFileUtil, UDirectoryUtil, UDataUpgradeUtil, USecureSettingsUtil, USetupUtil, UEnterpriseUtil;

{ TDataUpgradeService }

function TDataUpgradeService.IsLocalDatabase: Boolean;
var
  Ini: TMemIniFile;
begin
  Ini:=TMemIniFile.Create(FDataPath + CONNECTION_FILE);
  try
    Result:=TSetupUtil.IsLocalHost(Ini.ReadString('Config', 'HostName', ''));
  finally
    Ini.Free;
  end;
end;

function TDataUpgradeService.CanRenameDatabase: Boolean;
begin
  Result:=IsLocalDatabase and
    FileExists(FDataPath + OLD_HOMOLOGATION_DATABASE) and
    not FileExists(FDataPath + HOMOLOGATION_DATABASE);
end;

function TDataUpgradeService.IsDatabaseRenamed: Boolean;
begin
  Result:=IsLocalDatabase and
    FileExists(FDataPath + HOMOLOGATION_DATABASE) and
    not FileExists(FDataPath + OLD_HOMOLOGATION_DATABASE);
end;

function TDataUpgradeService.NewFiscalText: String;
begin
  Result:=TDataUpgradeUtil.UpgradeFiscalText(TConfigFileUtil.ReadConfigText(FDataPath + FISCAL_FILE), FDataPath);
end;

function TDataUpgradeService.NewConnectionText: String;
begin
  Result:=TDataUpgradeUtil.UpgradeConnectionText(TConfigFileUtil.ReadConfigText(FDataPath + CONNECTION_FILE), FDataPath, IsDatabaseRenamed);
end;

function TDataUpgradeService.FindOldSecrets: TStringList;
var
  Files: TStringList;
  Name: String;
  I: Integer;
begin
  Result:=TStringList.Create;

  Files:=FindAllFiles(FDataPath, '*.dpapi', False);
  try
    for I:=0 to Files.Count-1 do
    begin
      Name:=ExtractFileName(Files[I]);

      if TDataUpgradeUtil.IsSecretInUse(Name) and TSecureSettingsUtil.IsOldSecret(ChangeFileExt(Name, '')) then
      begin
        Result.Add(ChangeFileExt(Name, ''));
      end;
    end;
  finally
    Files.Free;
  end;
end;

function TDataUpgradeService.HasOldData: Boolean;
var
  Secrets: TStringList;
begin
  Result:=DirectoryExists(FDataPath + OLD_CERTIFICATE_PATH) or
    DirectoryExists(FDataPath + OLD_BACKUP_PATH) or
    DirectoryExists(FDataPath + OLD_NFE_HOMOLOGATION_PATH) or
    CanRenameDatabase or
    (NewFiscalText <> TConfigFileUtil.ReadConfigText(FDataPath + FISCAL_FILE)) or
    (NewConnectionText <> TConfigFileUtil.ReadConfigText(FDataPath + CONNECTION_FILE)) or
    (TSecureSettingsUtil.HasSecret(OLD_LEGACY_SECRET) and not TSecureSettingsUtil.HasSecret(LEGACY_SECRET));

  if Result then
  begin
    Exit;
  end;

  Secrets:=FindOldSecrets;
  try
    Result:=Secrets.Count > 0;
  finally
    Secrets.Free;
  end;
end;

procedure TDataUpgradeService.BackupSettings;
var
  Files: TStringList;
  I: Integer;
begin
  FBackupPath:=FDataPath + BACKUP_PATH + FormatDateTime('"settings-before-version-' + IntToStr(SCHEMA_VERSION) +
    '-"yyyymmdd"-"hhnnss-zzz', Now) + PathDelim;

  if not ForceDirectories(FBackupPath) then
  begin
    raise Exception.Create('Não foi possível criar a cópia de segurança da configuração.');
  end;

  Files:=FindAllFiles(FDataPath, '*.ini;*.dpapi', False);
  try
    for I:=0 to Files.Count-1 do
    begin
      if not CopyFile(Files[I], FBackupPath + ExtractFileName(Files[I]), [cffPreserveTime]) then
      begin
        raise Exception.Create('Não foi possível copiar ' + ExtractFileName(Files[I]) + ' antes da atualização.');
      end;
    end;
  finally
    Files.Free;
  end;
end;

procedure TDataUpgradeService.MoveFile(const AOldName, ANewName: String);
begin
  if not RenameFile(AOldName, ANewName) then
  begin
    raise Exception.Create('Não foi possível mudar o nome de ' + AOldName + '. Confira se ele está aberto em outro programa.');
  end;
end;

procedure TDataUpgradeService.MoveFolder(const AOldPath, ANewPath: String);
var
  Files, Folders: TStringList;
  Target: String;
  I: Integer;
begin
  if not DirectoryExists(FDataPath + AOldPath) then
  begin
    Exit;
  end;

  if not DirectoryExists(FDataPath + ANewPath) then
  begin
    MoveFile(ExcludeTrailingPathDelimiter(FDataPath + AOldPath), ExcludeTrailingPathDelimiter(FDataPath + ANewPath));

    Exit;
  end;

  Files:=FindAllFiles(FDataPath + AOldPath, '', True, faAnyFile);
  Folders:=FindAllDirectories(FDataPath + AOldPath, True);
  try
    for I:=0 to Files.Count-1 do
    begin
      Target:=FDataPath + ANewPath + Copy(Files[I], Length(FDataPath + AOldPath) + 1, MaxInt);

      if FileExists(Target) then
      begin
        Target:=ChangeFileExt(Target, '') + FormatDateTime('"-old-"yyyymmdd"-"hhnnss-zzz', Now) + ExtractFileExt(Target);
      end;

      ForceDirectories(ExtractFilePath(Target));
      MoveFile(Files[I], Target);
    end;

    for I:=Folders.Count-1 downto 0 do
    begin
      RemoveDir(Folders[I]);
    end;

    RemoveDir(FDataPath + AOldPath);
  finally
    Folders.Free;
    Files.Free;
  end;
end;

procedure TDataUpgradeService.UpgradeDatabaseName;
begin
  if CanRenameDatabase then
  begin
    MoveFile(FDataPath + OLD_HOMOLOGATION_DATABASE, FDataPath + HOMOLOGATION_DATABASE);
  end;
end;

procedure TDataUpgradeService.UpgradeSettings;
var
  Text: String;
begin
  Text:=NewFiscalText;

  if Text <> TConfigFileUtil.ReadConfigText(FDataPath + FISCAL_FILE) then
  begin
    TConfigFileUtil.SaveConfigText(FDataPath + FISCAL_FILE, Text);
  end;

  Text:=NewConnectionText;

  if Text <> TConfigFileUtil.ReadConfigText(FDataPath + CONNECTION_FILE) then
  begin
    TConfigFileUtil.SaveConfigText(FDataPath + CONNECTION_FILE, Text);
  end;
end;

procedure TDataUpgradeService.UpgradeSecrets;
var
  Secrets: TStringList;
  I: Integer;
begin
  if TSecureSettingsUtil.HasSecret(OLD_LEGACY_SECRET) and not TSecureSettingsUtil.HasSecret(LEGACY_SECRET) then
  begin
    MoveFile(FDataPath + OLD_LEGACY_SECRET + '.dpapi', FDataPath + LEGACY_SECRET + '.dpapi');
  end;

  Secrets:=FindOldSecrets;
  try
    for I:=0 to Secrets.Count-1 do
    begin
      TSecureSettingsUtil.WriteSecret(Secrets[I], TSecureSettingsUtil.ReadSecret(Secrets[I]));
    end;
  finally
    Secrets.Free;
  end;
end;

constructor TDataUpgradeService.Create(ALogger: ILogger);
begin
  inherited Create;

  FLogger:=ALogger;
  FDataPath:=TDirectoryUtil.GetDataPath;
end;

procedure TDataUpgradeService.Run;
begin
  if not HasOldData then
  begin
    Exit;
  end;

  MoveFolder(OLD_BACKUP_PATH, BACKUP_PATH);

  BackupSettings;

  MoveFolder(OLD_CERTIFICATE_PATH, CERTIFICATE_PATH);
  MoveFolder(OLD_NFE_HOMOLOGATION_PATH, NFE_HOMOLOGATION_PATH);

  UpgradeDatabaseName;
  UpgradeSettings;
  UpgradeSecrets;

  FLogger.Save(tlInformation, 'Dados convertidos para os nomes novos. Configuração de antes: ' + FBackupPath);
end;

end.
