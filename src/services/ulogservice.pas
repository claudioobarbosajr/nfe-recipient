unit ULogService;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, TypInfo, UDirectoryUtil, UILogWriter;

const
  TXT_FILE = '.txt';

type
  TLogType = (tlInformation, tlError);

  ILogger = interface
    ['{A1B2C3D4-E5F6-7890-1234-56789ABCDEF0}']

    procedure Save(ALogType: TLogType; const AMessage: String);

  end;

  { TTextFileLogService }

  TTextFileLogService = class(TInterfacedObject, ILogger)
  private
    FWriter: ILogWriter;

    function GetFileName(ALogType: TLogType): String;

  public
    constructor Create(AWriter: ILogWriter);
    procedure Save(ALogType: TLogType; const AMessage: String);

  end;

implementation

uses
  UDateUtil;

{ TTextFileLogService }

function TTextFileLogService.GetFileName(ALogType: TLogType): String;
var
  LogTypeName: String;
begin
  LogTypeName:=LowerCase(
    Copy(
      GetEnumName(TypeInfo(ALogType), Ord(ALogType)),
      3,
      MaxInt
    )
  );

  Result:=
    LogTypeName+'-'+
    FormatDateTime(TDateUtil.GenerateLogTimestamp, Now)+
    TXT_FILE;
end;

constructor TTextFileLogService.Create(AWriter: ILogWriter);
begin
  inherited Create;

  FWriter:=AWriter;
end;

procedure TTextFileLogService.Save(ALogType: TLogType; const AMessage: String);
var
  Path: String;
begin
  case ALogType of
    tlInformation:
    begin
      Path:=TDirectoryUtil.GetInfPath;
    end;

    tlError:
    begin
      Path:=TDirectoryUtil.GetErrPath;
    end;
  end;

  FWriter.Write(Path + GetFileName(ALogType), AMessage);
end;

end.

