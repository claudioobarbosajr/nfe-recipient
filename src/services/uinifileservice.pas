unit UIniFileService;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, IniFiles;

type

  { IIniFileService }

  IIniFileService = interface
    ['{90CAC68C-E0E3-4BF1-B125-47B739EF07F8}']

    procedure WriteString(const ASection, AKey, AValue: String);
    function ReadString(const ASection, AKey, AValue: String): String;

  end;

  { TIniFileService }

  TIniFileService = class(TInterfacedObject, IIniFileService)
  private
    FIniFile: TIniFile;
    FFileName: String;

    function GetFileName: String;

  public
    constructor Create(const AFileName: String);
    destructor Destroy; override;

    procedure WriteString(const ASection, AKey, AValue: String);
    function ReadString(const ASection, AKey, AValue: String): String;

  end;

implementation

uses
  UDirectoryUtil;

{ TIniFileService }

function TIniFileService.GetFileName: String;
begin
  Result:=TDirectoryUtil.GetDataPath+FFileName;
end;

constructor TIniFileService.Create(const AFileName: String);
begin
  inherited Create;

  FFileName:=AFileName;
  FIniFile:=TIniFile.Create(GetFileName);
end;

destructor TIniFileService.Destroy;
begin
  FIniFile.Free;

  inherited Destroy;
end;

procedure TIniFileService.WriteString(const ASection, AKey, AValue: String);
begin
  FIniFile.WriteString(ASection, AKey, AValue);
end;

function TIniFileService.ReadString(const ASection, AKey, AValue: String): String;
begin
  Result:=FIniFile.ReadString(ASection, AKey, AValue);
end;

end.

