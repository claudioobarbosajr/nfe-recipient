#define Package "..\lib\instalador\pacote"
#define AppVersion GetVersionNumbersString(Package + "\ManifestoNFe.exe")

[Setup]
AppId={{6E0B2B0B-0D0F-4C57-9A41-3C1B9E6C7F52}
AppName=Manifesto NFe
AppVersion={#AppVersion}
AppPublisher=CB
DefaultDirName={autopf}\ManifestoNFe
DefaultGroupName=Manifesto NFe
DisableProgramGroupPage=yes
PrivilegesRequired=admin
MinVersion=10.0
OutputDir=..\lib\instalador
OutputBaseFilename=ManifestoNFe-{#AppVersion}
UninstallDisplayIcon={app}\ManifestoNFe.exe
AppMutex=Global\ManifestoNFe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "ptbr"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#Package}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Dirs]
Name: "{commonappdata}\ManifestoNFe"; Flags: uninsneveruninstall

[Icons]
Name: "{group}\Manifesto NFe"; Filename: "{app}\ManifestoNFe.exe"
Name: "{autodesktop}\Manifesto NFe"; Filename: "{app}\ManifestoNFe.exe"; Tasks: desktopicon

[Run]
; Sem privilegio de administrador: as senhas ficam ligadas ao usuario do Windows
; que faz a primeira configuracao.
Filename: "{app}\ManifestoNFe.exe"; Description: "{cm:LaunchProgram,Manifesto NFe}"; Flags: nowait postinstall skipifsilent runasoriginaluser
