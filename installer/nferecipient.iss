#define Package "..\lib\installer\package"
#define AppVersion GetVersionNumbersString(Package + "\NFeRecipient.exe")

[Setup]
AppId={{6E0B2B0B-0D0F-4C57-9A41-3C1B9E6C7F52}
AppName=NFeRecipient
AppVersion={#AppVersion}
AppPublisher=CB
DefaultDirName={autopf}\NFeRecipient
DefaultGroupName=NFeRecipient
DisableProgramGroupPage=yes
UsePreviousGroup=no
PrivilegesRequired=admin
MinVersion=10.0
OutputDir=..\lib\installer
OutputBaseFilename=NFeRecipient-{#AppVersion}
UninstallDisplayIcon={app}\NFeRecipient.exe
AppMutex=Global\NFeRecipient
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "ptbr"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#Package}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[InstallDelete]
; The program used to be called Manifesto NFe. The Windows registration is the same,
; so an upgrade stays in the old folder; what had the old name is removed here.
Type: files; Name: "{app}\ManifestoNFe.exe"
Type: files; Name: "{autodesktop}\Manifesto NFe.lnk"
Type: files; Name: "{commonprograms}\Manifesto NFe\Manifesto NFe.lnk"
Type: dirifempty; Name: "{commonprograms}\Manifesto NFe"

[Dirs]
; All the Windows users of the computer use the same data.
Name: "{commonappdata}\NFeRecipient"; Permissions: users-modify; Flags: uninsneveruninstall

[Icons]
Name: "{group}\NFeRecipient"; Filename: "{app}\NFeRecipient.exe"
Name: "{autodesktop}\NFeRecipient"; Filename: "{app}\NFeRecipient.exe"; Tasks: desktopicon

[Run]
; Without administrator rights, as in everyday use.
Filename: "{app}\NFeRecipient.exe"; Description: "{cm:LaunchProgram,NFeRecipient}"; Flags: nowait postinstall skipifsilent runasoriginaluser

[Code]
{ The data stays on the computer after uninstalling. A new installation says that
  it was found, and the program uses it again when opened.

  Who used the program with the old name has the data in ManifestoNFe. It is copied
  to NFeRecipient, with the owner and permissions of each file, and the originals
  stay where they are. If NFeRecipient already has data, nothing is copied.

  The copy keeps the old file names: the program converts them when it opens. }
const
  UninstallKey = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{6E0B2B0B-0D0F-4C57-9A41-3C1B9E6C7F52}_is1';
  OldMutex = 'Global\ManifestoNFe';

var
  DataPage: TOutputMsgWizardPage;
  ShowDataPage, MustMigrate, CopyReady: Boolean;

function NewData: String;
begin
  Result := ExpandConstant('{commonappdata}\NFeRecipient');
end;

function OldData: String;
begin
  Result := ExpandConstant('{commonappdata}\ManifestoNFe');
end;

function CopyData: String;
begin
  Result := NewData + '.copy';
end;

{ With the database on a server, the folder only has the settings. }
function HasData(const APath: String): Boolean;
begin
  Result := FileExists(APath + '\database.fdb') or FileExists(APath + '\firebirdconnection.ini');
end;

function InitializeSetup: Boolean;
begin
  Result := True;

  while CheckForMutexes(OldMutex) do
  begin
    if SuppressibleMsgBox('O Manifesto NFe está aberto neste computador.' + #13#10#13#10 +
      'Feche o programa e clique em OK para continuar, ou em Cancelar para sair.',
      mbError, MB_OKCANCEL, IDCANCEL) = IDCANCEL then
    begin
      Result := False;
      Exit;
    end;
  end;
end;

procedure InitializeWizard;
var
  Text: String;
begin
  MustMigrate := HasData(OldData) and not HasData(NewData);
  ShowDataPage := MustMigrate or (HasData(NewData) and not RegKeyExists(HKLM, UninstallKey));

  if MustMigrate then
  begin
    Text := 'O Manifesto NFe agora se chama NFeRecipient. Os dados dele serão copiados de:' + #13#10 +
      OldData + #13#10 + 'para:' + #13#10 + NewData + #13#10#13#10 +
      'As empresas e as notas já cadastradas continuam no programa. Os dados originais são mantidos na pasta antiga.';
  end
  else
  begin
    Text := 'Foram encontrados dados de uma instalação anterior em:' + #13#10 + NewData + #13#10#13#10 +
      'Eles serão mantidos e usados de novo pelo programa, com as empresas e as notas já cadastradas.';
  end;

  DataPage := CreateOutputMsgPage(wpWelcome, 'Dados anteriores encontrados',
    'Este computador já tem dados do programa.',
    Text + #13#10#13#10 +
    'A senha de entrada continua a mesma. Tenha essa senha em mãos para abrir o programa.');
end;

function ShouldSkipPage(PageID: Integer): Boolean;
begin
  Result := (PageID = DataPage.ID) and not ShowDataPage;
end;

{ An executable in use does not open for writing. This also covers the program
  connected to a Firebird server, which does not create the mutex. }
function IsOldRunning: Boolean;
var
  Stream: TFileStream;
  FileName: String;
begin
  Result := CheckForMutexes(OldMutex);
  FileName := ExpandConstant('{app}\ManifestoNFe.exe');

  if Result or not FileExists(FileName) then
  begin
    Exit;
  end;

  try
    Stream := TFileStream.Create(FileName, fmOpenReadWrite);
    Stream.Free;
  except
    Result := True;
  end;
end;

function IsSameFile(const AName: String): Boolean;
begin
  Result := not FileExists(OldData + '\' + AName);

  if not Result and FileExists(CopyData + '\' + AName) then
  begin
    Result := GetSHA256OfFile(OldData + '\' + AName) = GetSHA256OfFile(CopyData + '\' + AName);
  end;
end;

{ Copies to a folder beside it: the program folder only appears with the whole copy. }
function CopyOldData: Boolean;
var
  Code: Integer;
begin
  Result := False;

  if DirExists(CopyData) and not DelTree(CopyData, True, True, True) then
  begin
    Exit;
  end;

  if not Exec(ExpandConstant('{sys}\robocopy.exe'), '"' + OldData + '" "' + CopyData + '"' +
    ' /E /COPY:DATSO /DCOPY:DAT /R:2 /W:1 /XJ /XF fb_* fb50_*', '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Exit;
  end;

  Log('Copy of the old data: robocopy finished with ' + IntToStr(Code));

  { Up to 7, robocopy tells what it copied; from 8 on, it failed. }
  Result := (Code < 8) and IsSameFile('database.fdb') and IsSameFile('homologacao.fdb') and
    IsSameFile('firebirdconnection.ini') and IsSameFile('fiscal.ini');
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';

  if IsOldRunning then
  begin
    Result := 'O Manifesto NFe está aberto neste computador. Feche o programa, clique em Voltar e tente de novo.';
    Exit;
  end;

  if MustMigrate then
  begin
    CopyReady := CopyOldData;

    if not CopyReady then
    begin
      DelTree(CopyData, True, True, True);

      Result := 'Não foi possível copiar os dados do Manifesto NFe. Nada foi mudado: o programa e os dados antigos continuam como estavam.';
    end;
  end;
end;

{ The copy keeps the permissions of the old folder: without this, only the user
  who created the data could use the program. }
function AllowAllUsers: Boolean;
var
  Code: Integer;
begin
  Result := Exec(ExpandConstant('{sys}\icacls.exe'), '"' + NewData + '" /grant *S-1-5-32-545:(OI)(CI)M',
    '', SW_HIDE, ewWaitUntilTerminated, Code) and (Code = 0);

  Log('Permission for all the users: ' + IntToStr(Code));
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if (CurStep <> ssPostInstall) or not CopyReady then
  begin
    Exit;
  end;

  CopyReady := False;

  { RemoveDir only removes an empty folder. With any file in it, the folder is kept. }
  if DirExists(NewData) and not RemoveDir(NewData) then
  begin
    RenameFile(NewData, NewData + '.previous-' + GetDateTimeString('yyyymmddhhnnss', #0, #0));
  end;

  if not RenameFile(CopyData, NewData) then
  begin
    SuppressibleMsgBox('Os dados do Manifesto NFe foram copiados, mas não foi possível colocar a cópia em ' + NewData + '.' + #13#10#13#10 +
      'Não abra o programa ainda e fale com o suporte. A cópia está em ' + CopyData +
      ' e os dados originais continuam em ' + OldData + '.', mbError, MB_OK, IDOK);

    Exit;
  end;

  if not AllowAllUsers then
  begin
    SuppressibleMsgBox('O programa foi instalado, mas não foi possível liberar os dados para todos os usuários do Windows.' + #13#10#13#10 +
      'Por enquanto, use o programa com o mesmo usuário de antes e fale com o suporte.', mbError, MB_OK, IDOK);
  end;
end;

procedure DeinitializeSetup;
begin
  { Installation cancelled after the copy: the originals stay in the old folder. }
  if CopyReady then
  begin
    DelTree(CopyData, True, True, True);
  end;
end;
