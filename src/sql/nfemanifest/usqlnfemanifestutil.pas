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
    class function GetSelectSummaryByEnterprise: String;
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

class function TSQLNFeManifestUtil.GetSelectSummaryByEnterprise: String;
begin
  Result:=
    'SELECT' + sLineBreak +
    '    ID,' + sLineBreak +
    '    ID_ENTERPRISE,' + sLineBreak +
    '    NFE_KEY,' + sLineBreak +
    '    SCHEMA_XML,' + sLineBreak +
    '    ISSUE_DATE,' + sLineBreak +
    '    ISSUER,' + sLineBreak +
    '    TOTAL_VALUE,' + sLineBreak +
    '    EVENT_STATUS,' + sLineBreak +
    '    IS_CANCELLED,' + sLineBreak +
    '    ACKNOWLEDGMENT_ATTEMPTS,' + sLineBreak +
    '    ACKNOWLEDGMENT_REFUSALS,' + sLineBreak +
    '    ACKNOWLEDGMENT_REFUSED,' + sLineBreak +
    '    ACKNOWLEDGMENT_LAST_TRY,' + sLineBreak +
    '    ACKNOWLEDGMENT_REASON,' + sLineBreak +
    '    CASE WHEN (OCTET_LENGTH(ORIGINAL_XML) > 0) OR (OCTET_LENGTH(FULL_XML) > 0) THEN 1 ELSE 0 END AS HAS_XML' + sLineBreak +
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

