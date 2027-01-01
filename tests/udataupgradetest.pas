unit UDataUpgradeTest;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, ULogService;

type

  { TDataUpgradeTest }

  TDataUpgradeTest = class(TTestCase)
  private
    FPath: String;
    FLogger: ILogger;
    FConnectionText: String;

    procedure WriteOldSecret(const AFileName, AName, AValue: String; const APrefix: String = 'ManifestoNFe/');
    procedure Run;
    procedure Clean;
    function SettingsBackups: Integer;

  protected
    procedure SetUp; override;
    procedure TearDown; override;

  published
    procedure OldInstallationIsConverted;
    procedure SecondRunDoesNothing;
    procedure RepeatedFilesAreKept;
    procedure InterruptedConversionContinues;
    procedure DatabaseCreatedLaterKeepsWorking;
    procedure SecretOfAnotherUserStaysReadableLater;
    procedure BothDatabasesAreKept;
    procedure SecretOfTheUserPassesToTheComputer;
  end;

implementation

uses
  Windows, FileUtil, UConfigFileUtil, UDirectoryUtil, UTextFileService, USecureSettingsUtil, UDataUpgradeService, UFiscalUtil;

type
  TBlob = record
    Size: DWORD;
    Data: PByte;
  end;

function CryptProtectData(var Input: TBlob; Description, Entropy, Reserved,
  Prompt: Pointer; Flags: DWORD; out Output: TBlob): BOOL; stdcall; external
  'crypt32.dll' name 'CryptProtectData';

const
  OLD_FISCAL = '; note'#13#10'[Fiscal]'#13#10'Habilitado=SIM'#13#10'Ambiente=homologacao'#13#10'UF=SP'#13#10'TimeoutMS=60000'#13#10'ArquivoPFX=';

  TEST_FILES: array[0..7] of String = ('fiscal.ini', 'homologacao.fdb', 'homologation.fdb', 'upgrade-test.dpapi', 'upgrade-other.dpapi',
    'pfx-producao.dpapi', 'pfx-production.dpapi', 'certificates\upgrade.pfx');

  TEST_FOLDERS: array[0..4] of String = ('certificados', 'copias', 'backups', 'nfe\homologacao', 'nfe\homologation');

procedure TDataUpgradeTest.WriteOldSecret(const AFileName, AName, AValue: String; const APrefix: String = 'ManifestoNFe/');
var
  Input, Output: TBlob;
  Plain, Text: String;
begin
  Plain:=APrefix + AName + '/' + AValue;
  Input.Size:=Length(Plain);
  Input.Data:=PByte(PChar(Plain));

  AssertTrue(CryptProtectData(Input, Nil, Nil, Nil, Nil, 1, Output));

  SetString(Text, PChar(Output.Data), Output.Size);
  LocalFree(HLOCAL(Output.Data));

  TConfigFileUtil.SaveConfigText(FPath + AFileName + '.dpapi', Text);
end;

procedure TDataUpgradeTest.Run;
var
  Upgrade: TDataUpgradeService;
begin
  Upgrade:=TDataUpgradeService.Create(FLogger);
  try
    Upgrade.Run;
  finally
    Upgrade.Free;
  end;
end;

procedure TDataUpgradeTest.Clean;
var
  Files: TStringList;
  Name: String;
begin
  Files:=FindAllFiles(FPath + 'certificates', 'upgrade-old-*.pfx', False);
  try
    for Name in Files do
    begin
      SysUtils.DeleteFile(Name);
    end;
  finally
    Files.Free;
  end;

  for Name in TEST_FILES do
  begin
    SysUtils.DeleteFile(FPath + Name);
  end;

  for Name in TEST_FOLDERS do
  begin
    DeleteDirectory(FPath + Name, False);
  end;
end;

function TDataUpgradeTest.SettingsBackups: Integer;
var
  Folders: TStringList;
begin
  Folders:=FindAllDirectories(FPath + 'backups', False);
  try
    Result:=Folders.Count;
  finally
    Folders.Free;
  end;
end;

procedure TDataUpgradeTest.SetUp;
begin
  FPath:=TDirectoryUtil.GetDataPath;
  AssertTrue('only inside the simulation folder', Pos('\lib\simulation', FPath) > 0);

  FLogger:=TTextFileLogService.Create(TTextFileService.Create);
  FConnectionText:=TConfigFileUtil.ReadConfigText(FPath + CONNECTION_FILE);

  Clean;
end;

procedure TDataUpgradeTest.TearDown;
begin
  TConfigFileUtil.SaveConfigText(FPath + CONNECTION_FILE, FConnectionText);

  Clean;
end;

procedure TDataUpgradeTest.OldInstallationIsConverted;
var
  Folders: TStringList;
  Config: TFiscalConfig;
begin
  ForceDirectories(FPath + 'certificados');
  ForceDirectories(FPath + 'copias');
  ForceDirectories(FPath + 'nfe\homologacao\202612');

  TConfigFileUtil.SaveConfigText(FPath + 'certificados\upgrade.pfx', 'pfx');
  TConfigFileUtil.SaveConfigText(FPath + 'copias\database-antes-da-versao-3.fdb', 'copy');
  TConfigFileUtil.SaveConfigText(FPath + 'nfe\homologacao\202612\a.xml', 'xml');
  TConfigFileUtil.SaveConfigText(FPath + 'homologacao.fdb', 'database');
  TConfigFileUtil.SaveConfigText(FPath + 'fiscal.ini', OLD_FISCAL + FPath + 'certificados\upgrade.pfx');
  TConfigFileUtil.SaveConfigText(FPath + CONNECTION_FILE, FConnectionText + 'DatabaseNameHomologacao=homologacao.fdb'#13#10);
  WriteOldSecret('upgrade-test', 'upgrade-test', 'sênha');
  WriteOldSecret('pfx-producao', 'pfx-producao', 'old certificate');

  Run;

  AssertEquals('pfx', TConfigFileUtil.ReadConfigText(FPath + 'certificates\upgrade.pfx'));
  AssertEquals('copy', TConfigFileUtil.ReadConfigText(FPath + 'backups\database-antes-da-versao-3.fdb'));
  AssertEquals('xml', TConfigFileUtil.ReadConfigText(FPath + 'nfe\homologation\202612\a.xml'));
  AssertEquals('database', TConfigFileUtil.ReadConfigText(FPath + 'homologation.fdb'));
  AssertFalse(DirectoryExists(FPath + 'certificados'));
  AssertFalse(DirectoryExists(FPath + 'copias'));
  AssertFalse(DirectoryExists(FPath + 'nfe\homologacao'));
  AssertFalse(FileExists(FPath + 'homologacao.fdb'));

  AssertEquals(FConnectionText + 'DatabaseNameHomologation=homologation.fdb'#13#10, TConfigFileUtil.ReadConfigText(FPath + CONNECTION_FILE));

  Config:=TSecureSettingsUtil.ReadFiscalConfig;
  AssertEquals('', Config.Problem);
  AssertTrue(Config.Environment = feHomologation);
  AssertEquals(FPath + 'certificates\upgrade.pfx', Config.PfxPath);
  AssertEquals('comment kept', 1, Pos('; note', TConfigFileUtil.ReadConfigText(FPath + 'fiscal.ini')));

  AssertEquals('sênha', TSecureSettingsUtil.ReadSecret('upgrade-test'));
  AssertFalse(TSecureSettingsUtil.IsOldSecret('upgrade-test'));
  AssertEquals('old certificate', TSecureSettingsUtil.ReadSecret('pfx-production'));
  AssertFalse(TSecureSettingsUtil.IsOldSecret('pfx-production'));
  AssertFalse(FileExists(FPath + 'pfx-producao.dpapi'));

  Folders:=FindAllDirectories(FPath + 'backups', False);
  try
    AssertEquals('one settings backup', 1, Folders.Count);
    AssertEquals(OLD_FISCAL + FPath + 'certificados\upgrade.pfx', TConfigFileUtil.ReadConfigText(Folders[0] + '\fiscal.ini'));
    AssertTrue(FileExists(Folders[0] + '\firebirdconnection.ini'));
    AssertTrue(FileExists(Folders[0] + '\pfx-producao.dpapi'));
  finally
    Folders.Free;
  end;
end;

procedure TDataUpgradeTest.SecondRunDoesNothing;
begin
  TConfigFileUtil.SaveConfigText(FPath + 'fiscal.ini', OLD_FISCAL);

  Run;
  AssertEquals(1, SettingsBackups);

  Run;
  AssertEquals(1, SettingsBackups);
end;

procedure TDataUpgradeTest.RepeatedFilesAreKept;
var
  Files: TStringList;
begin
  ForceDirectories(FPath + 'certificados');
  TConfigFileUtil.SaveConfigText(FPath + 'certificados\upgrade.pfx', 'old');
  TConfigFileUtil.SaveConfigText(FPath + 'certificates\upgrade.pfx', 'new');

  Run;

  AssertEquals('new', TConfigFileUtil.ReadConfigText(FPath + 'certificates\upgrade.pfx'));
  AssertFalse(DirectoryExists(FPath + 'certificados'));

  Files:=FindAllFiles(FPath + 'certificates', 'upgrade-old-*.pfx', False);
  try
    AssertEquals(1, Files.Count);
    AssertEquals('old', TConfigFileUtil.ReadConfigText(Files[0]));
  finally
    Files.Free;
  end;
end;

procedure TDataUpgradeTest.InterruptedConversionContinues;
begin
  // Stopped after the file was renamed and before the ini was saved.
  TConfigFileUtil.SaveConfigText(FPath + 'homologation.fdb', 'database');
  TConfigFileUtil.SaveConfigText(FPath + CONNECTION_FILE, FConnectionText + 'DatabaseNameHomologacao=homologacao.fdb'#13#10);

  Run;

  AssertEquals(FConnectionText + 'DatabaseNameHomologation=homologation.fdb'#13#10, TConfigFileUtil.ReadConfigText(FPath + CONNECTION_FILE));
end;

procedure TDataUpgradeTest.DatabaseCreatedLaterKeepsWorking;
begin
  TConfigFileUtil.SaveConfigText(FPath + CONNECTION_FILE, FConnectionText + 'DatabaseNameHomologacao=homologacao.fdb'#13#10);

  Run;
  AssertEquals(FConnectionText + 'DatabaseNameHomologation=homologacao.fdb'#13#10, TConfigFileUtil.ReadConfigText(FPath + CONNECTION_FILE));

  TConfigFileUtil.SaveConfigText(FPath + 'homologacao.fdb', 'database');

  Run;
  AssertEquals('database', TConfigFileUtil.ReadConfigText(FPath + 'homologation.fdb'));
  AssertEquals(FConnectionText + 'DatabaseNameHomologation=homologation.fdb'#13#10, TConfigFileUtil.ReadConfigText(FPath + CONNECTION_FILE));
  AssertEquals(2, SettingsBackups);

  Run;
  AssertEquals('nothing left to convert', 2, SettingsBackups);
end;

procedure TDataUpgradeTest.SecretOfAnotherUserStaysReadableLater;
begin
  TConfigFileUtil.SaveConfigText(FPath + 'upgrade-other.dpapi', 'protected by another Windows user');
  TConfigFileUtil.SaveConfigText(FPath + 'fiscal.ini', OLD_FISCAL);

  Run;

  AssertEquals('protected by another Windows user', TConfigFileUtil.ReadConfigText(FPath + 'upgrade-other.dpapi'));

  // The owner of a renamed secret still reads it with the old identification.
  WriteOldSecret('pfx-production', 'pfx-producao', 'later');
  AssertTrue(TSecureSettingsUtil.IsOldSecret('pfx-production'));
  AssertEquals('later', TSecureSettingsUtil.ReadSecret('pfx-production'));
end;

procedure TDataUpgradeTest.BothDatabasesAreKept;
begin
  TConfigFileUtil.SaveConfigText(FPath + 'homologacao.fdb', 'old');
  TConfigFileUtil.SaveConfigText(FPath + 'homologation.fdb', 'new');
  TConfigFileUtil.SaveConfigText(FPath + CONNECTION_FILE, FConnectionText + 'DatabaseNameHomologacao=homologacao.fdb'#13#10);

  Run;

  AssertEquals('old', TConfigFileUtil.ReadConfigText(FPath + 'homologacao.fdb'));
  AssertEquals('new', TConfigFileUtil.ReadConfigText(FPath + 'homologation.fdb'));
  AssertEquals(FConnectionText + 'DatabaseNameHomologation=homologacao.fdb'#13#10, TConfigFileUtil.ReadConfigText(FPath + CONNECTION_FILE));
end;

procedure TDataUpgradeTest.SecretOfTheUserPassesToTheComputer;
begin
  WriteOldSecret('upgrade-test', 'upgrade-test', 'same', SECRET_PREFIX);
  AssertTrue('only for the user', TSecureSettingsUtil.IsOldSecret('upgrade-test'));
  AssertEquals('same', TSecureSettingsUtil.ReadSecret('upgrade-test'));

  Run;

  AssertFalse('for the computer', TSecureSettingsUtil.IsOldSecret('upgrade-test'));
  AssertEquals('same', TSecureSettingsUtil.ReadSecret('upgrade-test'));
end;

initialization
  RegisterTest(TDataUpgradeTest);

end.
