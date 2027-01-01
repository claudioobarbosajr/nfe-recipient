unit UTextFileService;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, UILogWriter;

type

  { TTextFileService }

  TTextFileService = class(TInterfacedObject, ILogWriter)
  public
    procedure Write(const AFileName, AText: String);
  end;

implementation

{ TTextFileService }

procedure TTextFileService.Write(const AFileName, AText: String);
var
  List: TStringList;
begin
  List:=TStringList.Create;
  try
    if FileExists(AFileName) then
    begin
      List.LoadFromFile(AFileName);
    end;

    List.Add(AText);
    List.SaveToFile(AFileName);
  finally
    List.Free;
  end;
end;

end.

