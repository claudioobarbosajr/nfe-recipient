unit USQLNFeManifestUtil;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, UClassMetadataUtil;

type

  { TSQLNFeManifestUtil }

  TSQLNFeManifestUtil = class
  public
    class function GetSelectByNFeKey(AClass: TPersistentClass): String;
    class function GetSelectByEnterprise(AClass: TPersistentClass): String;
    class function GetCountByEnterprise: String;
    class function GetSelectCancellation: String;
    class function GetInsertCancellation: String;
    class function GetCancelNote: String;
  end;


implementation


{ TSQLNFeManifestUtil }

class function TSQLNFeManifestUtil.GetSelectByNFeKey(AClass: TPersistentClass): String;
begin
  Result:=
    'SELECT' + sLineBreak +
    '    ' + TClassMetadataUtil.GetFieldsNamesWithID(AClass) + sLineBreak +
    'FROM' + sLineBreak +
    '    NFE_MANIFEST' + sLineBreak +
    'WHERE' + sLineBreak +
    '    ID_ENTERPRISE = :ID_ENTERPRISE AND NFE_KEY = :NFE_KEY';
end;

class function TSQLNFeManifestUtil.GetSelectByEnterprise(AClass: TPersistentClass): String;
begin
  Result:=
    'SELECT' + sLineBreak +
    '    ' + TClassMetadataUtil.GetFieldsNamesWithID(AClass) + sLineBreak +
    'FROM' + sLineBreak +
    '    NFE_MANIFEST' + sLineBreak +
    'WHERE' + sLineBreak +
    '    ID_ENTERPRISE = :ID_ENTERPRISE' + sLineBreak +
    'ORDER BY ID';
end;

class function TSQLNFeManifestUtil.GetCountByEnterprise: String;
begin
  Result:=
    'SELECT' + sLineBreak +
    '    COUNT(*) AS QUANTITY' + sLineBreak +
    'FROM' + sLineBreak +
    '    NFE_MANIFEST' + sLineBreak +
    'WHERE' + sLineBreak +
    '    ID_ENTERPRISE = :ID_ENTERPRISE';
end;

class function TSQLNFeManifestUtil.GetSelectCancellation: String;
begin
  Result:=
    'SELECT' + sLineBreak +
    '    COUNT(*) AS QUANTITY' + sLineBreak +
    'FROM' + sLineBreak +
    '    NFE_CANCELLATION' + sLineBreak +
    'WHERE' + sLineBreak +
    '    ID_ENTERPRISE = :ID_ENTERPRISE AND NFE_KEY = :NFE_KEY';
end;

class function TSQLNFeManifestUtil.GetInsertCancellation: String;
begin
  Result:=
    'INSERT INTO' + sLineBreak +
    '    NFE_CANCELLATION (ID_ENTERPRISE, NFE_KEY)' + sLineBreak +
    'VALUES' + sLineBreak +
    '    (:ID_ENTERPRISE, :NFE_KEY)';
end;

class function TSQLNFeManifestUtil.GetCancelNote: String;
begin
  Result:=
    'UPDATE' + sLineBreak +
    '    NFE_MANIFEST' + sLineBreak +
    'SET' + sLineBreak +
    '    IS_CANCELLED = 1' + sLineBreak +
    'WHERE' + sLineBreak +
    '    ID_ENTERPRISE = :ID_ENTERPRISE AND NFE_KEY = :NFE_KEY';
end;

end.

