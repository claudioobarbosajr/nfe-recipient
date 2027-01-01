unit UDirectoryUtil;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils;

const
  INF_PATH = 'log'+PathDelim+'information'+PathDelim;
  ERR_PATH = 'log'+PathDelim+'error'+PathDelim;
  NFE_PATH = 'nfe'+PathDelim+'download'+PathDelim;
  NFE_HOMOLOGATION_PATH = 'nfe'+PathDelim+'homologation'+PathDelim;
  CERTIFICATE_PATH = 'certificates'+PathDelim;
  BACKUP_PATH = 'backups'+PathDelim;

  CONNECTION_FILE = 'firebirdconnection.ini';
  FISCAL_FILE = 'fiscal.ini';

  DEFAULT_DATABASE = 'database.fdb';
  HOMOLOGATION_KEY = 'DatabaseNameHomologation';
  HOMOLOGATION_DATABASE = 'homologation.fdb';

type

  { TDirectoryUtil }

  TDirectoryUtil = class
  private
    class function EnsureDirectory(const APath: String): String;
  public
    class function GetAppPath: String;

    class function GetDataPath: String;

    class function HasEmbeddedFirebird: Boolean;

    class function GetInfPath: String;
    class function GetErrPath: String;
    class function GetNFePath(AHomologation: Boolean): String;
    class function GetCertificatePath: String;
  end;

implementation

uses
  WinDirs, USetupUtil;

{ TDirectoryUtil }

class function TDirectoryUtil.EnsureDirectory(const APath: String): String;
begin
  Result:=APath;

  if not DirectoryExists(Result) then
  begin
    if not ForceDirectories(Result) then
    begin
      raise EFCreateError.CreateFmt('Não foi possível criar o diretório: %s', [Result]);
    end;
  end;
end;

class function TDirectoryUtil.GetAppPath: String;
begin
  Result:=IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
end;

class function TDirectoryUtil.GetDataPath: String;
begin
  Result:=EnsureDirectory(
    TSetupUtil.ChooseDataPath(
      GetAppPath,
      GetWindowsSpecialDir(CSIDL_COMMON_APPDATA, False),
      FileExists(GetAppPath+CONNECTION_FILE)
    )
  );
end;

class function TDirectoryUtil.HasEmbeddedFirebird: Boolean;
begin
  Result:=FileExists(GetAppPath+'plugins'+PathDelim+'engine13.dll');
end;

class function TDirectoryUtil.GetInfPath: String;
begin
  Result:=EnsureDirectory(GetDataPath+INF_PATH);
end;

class function TDirectoryUtil.GetErrPath: String;
begin
  Result:=EnsureDirectory(GetDataPath+ERR_PATH);
end;

class function TDirectoryUtil.GetNFePath(AHomologation: Boolean): String;
begin
  if AHomologation then
  begin
    Result:=EnsureDirectory(GetDataPath+NFE_HOMOLOGATION_PATH);

    Exit;
  end;

  Result:=EnsureDirectory(GetDataPath+NFE_PATH);
end;

class function TDirectoryUtil.GetCertificatePath: String;
begin
  Result:=EnsureDirectory(GetDataPath+CERTIFICATE_PATH);
end;

end.

