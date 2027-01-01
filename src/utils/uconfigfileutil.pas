unit UConfigFileUtil;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils;

type

  { TConfigFileUtil }

  TConfigFileUtil = class
  public
    class function ReadConfigText(const AFileName: String): String;
    class procedure SaveConfigText(const AFileName, AText: String);
  end;

implementation

uses
  Windows;

const
  MOVEFILE_WRITE_THROUGH = 8;

{ TConfigFileUtil }

class function TConfigFileUtil.ReadConfigText(const AFileName: String): String;
var
  Stream: TFileStream;
begin
  Result:='';

  if not FileExists(AFileName) then
  begin
    Exit;
  end;

  Stream:=TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Result, Stream.Size);

    if Result <> '' then
    begin
      Stream.ReadBuffer(Result[1], Length(Result));
    end;
  finally
    Stream.Free;
  end;
end;

class procedure TConfigFileUtil.SaveConfigText(const AFileName, AText: String);
var
  Stream: TFileStream;
  Incoming: String;
begin
  Incoming:=AFileName + '.new';
  try
    Stream:=TFileStream.Create(Incoming, fmCreate);
    try
      if AText <> '' then
      begin
        Stream.WriteBuffer(AText[1], Length(AText));
      end;

      FlushFileBuffers(Stream.Handle);
    finally
      Stream.Free;
    end;

    if not MoveFileExW(PWideChar(UnicodeString(Incoming)), PWideChar(UnicodeString(AFileName)),
      MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
    begin
      raise Exception.Create('O arquivo ' + ExtractFileName(AFileName) + ' não foi mudado: ' + SysErrorMessage(GetLastError));
    end;
  except
    SysUtils.DeleteFile(Incoming);

    raise;
  end;
end;

end.
