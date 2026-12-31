unit UStringUtil;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils;

type

  { TStringUtil }

  TStringUtil = class
    class function CamelCaseToSnakeCase(AValue: String): String;
  end;

implementation

{ TStringUtil }

class function TStringUtil.CamelCaseToSnakeCase(AValue: String): String;
var
  I: Integer;
begin
  Result:='';

  if (Length(AValue) > 2) and (Copy(UpperCase(AValue), 1, 2) = 'ID') then
  begin
    Result:='ID_';
    AValue:=Copy(AValue, 3, MaxInt);
  end;

  for I:=1 to Length(AValue) do
  begin
    if (I > 1) and (AValue[I] in ['A'..'Z']) and (AValue[I - 1] in ['a'..'z']) then
    begin
      Result:=Result + '_';
    end;

    Result:=Result + UpCase(AValue[I]);
  end;
end;

end.

