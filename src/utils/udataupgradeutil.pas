unit UDataUpgradeUtil;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

const
  OLD_CERTIFICATE_PATH = 'certificados' + PathDelim;
  OLD_BACKUP_PATH = 'copias' + PathDelim;
  OLD_NFE_HOMOLOGATION_PATH = 'nfe' + PathDelim + 'homologacao' + PathDelim;
  OLD_HOMOLOGATION_DATABASE = 'homologacao.fdb';
  OLD_LEGACY_SECRET = 'pfx-producao';
  OLD_SECRET_PREFIX = 'ManifestoNFe/';

type

  TIniLine = record
    First: Integer;
    Last: Integer;
    Value: String;
  end;

  { TDataUpgradeUtil }

  TDataUpgradeUtil = class
  private
    class function FindIniLine(const AText, ASection, AKey: String; out ALine: TIniLine): Boolean;
  public
    class function UpgradeIniKey(const AText, ASection, AOldKey, ANewKey: String; const AOldValues, ANewValues: array of String): String;

    class function UpgradeFiscalText(const AText, ADataPath: String): String;
    class function UpgradeConnectionText(const AText, ADataPath: String; ADatabaseRenamed: Boolean): String;

    class function OldSecretName(const AName: String): String;
    class function IsSecretInUse(const AFileName: String): Boolean;
  end;

implementation

uses
  UDirectoryUtil, UEnterpriseUtil;

{ TDataUpgradeUtil }

class function TDataUpgradeUtil.FindIniLine(const AText, ASection, AKey: String; out ALine: TIniLine): Boolean;
var
  Line: String;
  First, Last, Separator: Integer;
  InSection: Boolean;
begin
  Result:=False;
  ALine:=Default(TIniLine);
  InSection:=False;
  First:=1;

  while First <= Length(AText) do
  begin
    Last:=First;

    while (Last <= Length(AText)) and not (AText[Last] in [#13, #10]) do
    begin
      Inc(Last);
    end;

    Line:=Copy(AText, First, Last - First);

    if Copy(Trim(Line), 1, 1) = '[' then
    begin
      if InSection then
      begin
        Exit;
      end;

      InSection:=SameText(Trim(Line), '[' + ASection + ']');
    end
    else if InSection and (Copy(Trim(Line), 1, 1) <> ';') then
    begin
      Separator:=Pos('=', Line);

      if (Separator > 0) and SameText(Trim(Copy(Line, 1, Separator - 1)), AKey) then
      begin
        ALine.First:=First;
        ALine.Last:=Last;
        ALine.Value:=Trim(Copy(Line, Separator + 1, MaxInt));

        Result:=True;

        Exit;
      end;
    end;

    First:=Last + 1;
  end;
end;

class function TDataUpgradeUtil.UpgradeIniKey(const AText, ASection, AOldKey, ANewKey: String; const AOldValues, ANewValues: array of String): String;
var
  OldLine, NewLine: TIniLine;
  I: Integer;
begin
  Result:=AText;

  while FindIniLine(Result, ASection, AOldKey, OldLine) do
  begin
    if FindIniLine(Result, ASection, ANewKey, NewLine) then
    begin
      if Copy(Result, OldLine.Last, 2) = #13#10 then
      begin
        Inc(OldLine.Last);
      end;

      Delete(Result, OldLine.First, OldLine.Last - OldLine.First + 1);

      Continue;
    end;

    for I:=Low(AOldValues) to High(AOldValues) do
    begin
      if SameText(OldLine.Value, AOldValues[I]) then
      begin
        OldLine.Value:=ANewValues[I];

        Break;
      end;
    end;

    Result:=Copy(Result, 1, OldLine.First - 1) + ANewKey + '=' + OldLine.Value + Copy(Result, OldLine.Last, MaxInt);
  end;
end;

class function TDataUpgradeUtil.UpgradeFiscalText(const AText, ADataPath: String): String;
var
  Line: TIniLine;
  OldPath, NewPath: String;
begin
  Result:=UpgradeIniKey(AText, 'Fiscal', 'Habilitado', 'Enabled', ['SIM', 'NAO'], ['YES', 'NO']);
  Result:=UpgradeIniKey(Result, 'Fiscal', 'Ambiente', 'Environment', ['homologacao', 'producao'], ['homologation', 'production']);

  OldPath:='';
  NewPath:='';

  if FindIniLine(Result, 'Fiscal', 'ArquivoPFX', Line) then
  begin
    OldPath:=Line.Value;
    NewPath:=Line.Value;

    if SameText(Copy(OldPath, 1, Length(ADataPath + OLD_CERTIFICATE_PATH)), ADataPath + OLD_CERTIFICATE_PATH) then
    begin
      NewPath:=ADataPath + CERTIFICATE_PATH + Copy(OldPath, Length(ADataPath + OLD_CERTIFICATE_PATH) + 1, MaxInt);
    end;
  end;

  Result:=UpgradeIniKey(Result, 'Fiscal', 'ArquivoPFX', 'PfxFile', [OldPath], [NewPath]);
end;

class function TDataUpgradeUtil.UpgradeConnectionText(const AText, ADataPath: String; ADatabaseRenamed: Boolean): String;
var
  Line: TIniLine;
  OldName: String;
begin
  OldName:=OLD_HOMOLOGATION_DATABASE;

  if not ADatabaseRenamed then
  begin
    Result:=UpgradeIniKey(AText, 'Config', 'DatabaseNameHomologacao', HOMOLOGATION_KEY, [], []);

    Exit;
  end;

  Result:=UpgradeIniKey(AText, 'Config', 'DatabaseNameHomologacao', HOMOLOGATION_KEY,
    [OldName, ADataPath + OldName], [HOMOLOGATION_DATABASE, HOMOLOGATION_DATABASE]);

  if FindIniLine(Result, 'Config', HOMOLOGATION_KEY, Line) and
    (SameText(Line.Value, OldName) or SameText(Line.Value, ADataPath + OldName)) then
  begin
    Result:=Copy(Result, 1, Line.First - 1) + HOMOLOGATION_KEY + '=' + HOMOLOGATION_DATABASE + Copy(Result, Line.Last, MaxInt);
  end;
end;

class function TDataUpgradeUtil.OldSecretName(const AName: String): String;
begin
  Result:=AName;

  if SameText(AName, LEGACY_SECRET) then
  begin
    Result:=OLD_LEGACY_SECRET;
  end;
end;

class function TDataUpgradeUtil.IsSecretInUse(const AFileName: String): Boolean;
begin
  Result:=SameText(ExtractFileExt(AFileName), '.dpapi') and
    (ExtractFileExt(ChangeFileExt(AFileName, '')) = '');
end;

end.
