unit USQLGeneratorUtil;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, TypInfo, UClassMetadataUtil;

type

  { TSQLGeneratorUtil }

  TSQLGeneratorUtil = class
  public
    class function GetInsert(AClass: TPersistentClass): String;
    class function GetSelectByID(AClass: TPersistentClass): String;
    class function GetSelectAll(AClass: TPersistentClass): String;
    class function GetUpdate(AClass: TPersistentClass): String;
  end;

implementation

{ TSQLGeneratorUtil }

class function TSQLGeneratorUtil.GetInsert(AClass: TPersistentClass): String;
begin
  Result:=
    'INSERT INTO' + sLineBreak +
    '    ' + TClassMetadataUtil.GetTableName(AClass) + sLineBreak +
    '(' + sLineBreak +
    '    ' + TClassMetadataUtil.GetFieldsNamesWithoutID(AClass) + sLineBreak +
    ')' + sLineBreak +
    'VALUES' + sLineBreak +
    '(' + sLineBreak +
    '    ' + TClassMetadataUtil.GetFieldsParamsWithoutID(AClass) + sLineBreak +
    ')';
end;

class function TSQLGeneratorUtil.GetSelectByID(AClass: TPersistentClass): String;
begin
  Result:=
    'SELECT' + sLineBreak +
    '    ' + TClassMetadataUtil.GetFieldsNamesWithID(AClass) + sLineBreak +
    'FROM' + sLineBreak +
    '    ' + TClassMetadataUtil.GetTableName(AClass) + sLineBreak +
    'WHERE' + sLineBreak +
    '    ID = :ID';
end;

class function TSQLGeneratorUtil.GetSelectAll(AClass: TPersistentClass): String;
begin
  Result:=
    'SELECT' + sLineBreak +
    '    ' +
    TClassMetadataUtil.GetFieldsNamesWithID(AClass) + sLineBreak +
    'FROM' + sLineBreak +
    '    ' +
    TClassMetadataUtil.GetTableName(AClass) + sLineBreak +
    'ORDER BY ID';
end;

class function TSQLGeneratorUtil.GetUpdate(AClass: TPersistentClass): String;
begin
  Result:=
    'UPDATE' + sLineBreak +
    '    ' + TClassMetadataUtil.GetTableName(AClass) + sLineBreak +
    'SET' + sLineBreak +
    TClassMetadataUtil.GetFieldsAssignmentsWithID(AClass) + sLineBreak +
    'WHERE' + sLineBreak +
    '    ID = :ID';
end;

end.
