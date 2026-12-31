unit UClassMetadataUtil;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, TypInfo, UStringUtil;

type

  { TClassMetadataUtil }

  TClassMetadataUtil = class
  private
    class function GetProperties(AClass: TPersistentClass; out APropList: PPropList): Integer;
  public
    class function GetTableName(AClass: TPersistentClass): String;
    class function GetFieldsNamesWithID(AClass: TPersistentClass): String;
    class function GetFieldsNamesWithoutID(AClass: TPersistentClass): String;
    class function GetFieldsParamsWithID(AClass: TPersistentClass): String;
    class function GetFieldsParamsWithoutID(AClass: TPersistentClass): String;
    class function GetFieldsAssignmentsWithID(AClass: TPersistentClass): String;
    class function GetFieldsAssignmentsWithoutID(AClass: TPersistentClass): String;
  end;

implementation

{ TMetadataUtil }

class function TClassMetadataUtil.GetTableName(AClass: TPersistentClass): String;
var
  TableName: String;
  CurrentChar: Char;
  PreviousChar: Char;
  I: Integer;
begin
  Result := '';

  TableName := StringReplace(
    Copy(AClass.ClassName, 2, MaxInt),
    'Model',
    '',
    []
  );

  for I := 1 to Length(TableName) do
  begin
    CurrentChar := TableName[I];

    if I > 1 then
    begin
      PreviousChar := TableName[I - 1];

      if (CurrentChar in ['A'..'Z']) and not (PreviousChar in ['A'..'Z']) then
      begin
        Result := Result + '_';
      end;
    end;

    Result := Result + UpCase(CurrentChar);
  end;
end;

class function TClassMetadataUtil.GetProperties(AClass: TPersistentClass; out APropList: PPropList): Integer;
begin
  Result:=GetPropList(
    AClass.ClassInfo,
    tkProperties,
    nil
  );

  GetMem(
    APropList,
    Result * SizeOf(Pointer)
  );

  GetPropList(
    AClass.ClassInfo,
    tkProperties,
    APropList
  );
end;

class function TClassMetadataUtil.GetFieldsNamesWithID(AClass: TPersistentClass): String;
var
  PropList: PPropList;

  PropCount,
    I: Integer;
begin
  Result:='';

  PropCount:=GetProperties(
    AClass,
    PropList
  );

  try
    for I:=0 to PropCount-1 do
    begin
      if Result <> '' then
      begin
        Result:=Result + ', ';
      end;

      Result:=Result +
        TStringUtil.CamelCaseToSnakeCase(
          PropList^[I]^.Name
        );
    end;
  finally
    FreeMem(PropList);
  end;
end;

class function TClassMetadataUtil.GetFieldsNamesWithoutID(AClass: TPersistentClass): String;
var
  PropList: PPropList;

  PropCount,
    I: Integer;
begin
  Result:='';

  PropCount:=GetProperties(
    AClass,
    PropList
  );

  try
    for I:=0 to PropCount - 1 do
    begin
      if UpperCase(
        PropList^[I]^.Name
      ) = 'ID' then
      begin
        Continue;
      end;

      if Result <> '' then
      begin
        Result:=Result + ', ';
      end;

      Result:=Result +
        TStringUtil.CamelCaseToSnakeCase(
          PropList^[I]^.Name
        );
    end;
  finally
    FreeMem(PropList);
  end;
end;

class function TClassMetadataUtil.GetFieldsParamsWithID(AClass: TPersistentClass): String;
var
  PropList: PPropList;

  PropCount,
    I: Integer;
begin
  Result:='';

  PropCount:=GetProperties(
    AClass,
    PropList
  );

  try
    for I:=0 to PropCount - 1 do
    begin
      if Result <> '' then
      begin
        Result:=Result + ', ';
      end;

      Result:=Result +
        ':' +
        TStringUtil.CamelCaseToSnakeCase(
          PropList^[I]^.Name
        );
    end;
  finally
    FreeMem(PropList);
  end;
end;

class function TClassMetadataUtil.GetFieldsParamsWithoutID(AClass: TPersistentClass): String;
var
  PropList: PPropList;

  PropCount,
    I: Integer;
begin
  Result:='';

  PropCount:=GetProperties(
    AClass,
    PropList
  );

  try
    for I:=0 to PropCount - 1 do
    begin
      if UpperCase(
        PropList^[I]^.Name
      ) = 'ID' then
      begin
        Continue;
      end;

      if Result <> '' then
      begin
        Result:=Result + ', ';
      end;

      Result:=Result +
        ':' +
        TStringUtil.CamelCaseToSnakeCase(
          PropList^[I]^.Name
        );
    end;
  finally
    FreeMem(PropList);
  end;
end;

class function TClassMetadataUtil.GetFieldsAssignmentsWithID(AClass: TPersistentClass): String;
var
  PropList: PPropList;

  PropCount,
    I: Integer;

  FieldName: String;
begin
  Result:='';

  PropCount:=GetProperties(
    AClass,
    PropList
  );

  try
    for I:=0 to PropCount - 1 do
    begin
      FieldName:=
        TStringUtil.CamelCaseToSnakeCase(
          PropList^[I]^.Name
        );

      if Result <> '' then
      begin
        Result:=Result + ',' + sLineBreak;
      end;

      Result:=Result +
        '    ' +
        FieldName +
        ' = :' +
        FieldName;
    end;
  finally
    FreeMem(PropList);
  end;
end;

class function TClassMetadataUtil.GetFieldsAssignmentsWithoutID(AClass: TPersistentClass): String;
var
  PropList: PPropList;

  PropCount,
    I: Integer;

  FieldName: String;
begin
  Result:='';

  PropCount:=GetProperties(
    AClass,
    PropList
  );

  try
    for I:=0 to PropCount - 1 do
    begin
      if UpperCase(
        PropList^[I]^.Name
      ) = 'ID' then
      begin
        Continue;
      end;

      FieldName:=
        TStringUtil.CamelCaseToSnakeCase(
          PropList^[I]^.Name
        );

      if Result <> '' then
      begin
        Result:=Result + ',' + sLineBreak;
      end;

      Result:=Result +
        '    ' +
        FieldName +
        ' = :' +
        FieldName;
    end;
  finally
    FreeMem(PropList);
  end;
end;

end.

