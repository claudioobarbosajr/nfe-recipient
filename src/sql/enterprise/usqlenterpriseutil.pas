unit USQLEnterpriseUtil;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils;

type

  { TSQLEnterpriseUtil }

  TSQLEnterpriseUtil = class
  public
    class function GetRegistrationFields: String;
    class function GetUpdateRegistration: String;
    class function GetUpdateActive: String;
    class function GetLock: String;
  end;

implementation

{ TSQLEnterpriseUtil }

class function TSQLEnterpriseUtil.GetRegistrationFields: String;
begin
  Result:=
    'SELECT' + sLineBreak +
    '    COUNT(*) AS QUANTITY' + sLineBreak +
    'FROM' + sLineBreak +
    '    RDB$RELATION_FIELDS' + sLineBreak +
    'WHERE' + sLineBreak +
    '    RDB$RELATION_NAME = ''ENTERPRISE'' AND RDB$FIELD_NAME IN (''UF'', ''IS_ACTIVE'')';
end;

class function TSQLEnterpriseUtil.GetUpdateRegistration: String;
begin
  Result:=
    'UPDATE' + sLineBreak +
    '    ENTERPRISE' + sLineBreak +
    'SET' + sLineBreak +
    '    LEGAL_NAME = :LEGAL_NAME,' + sLineBreak +
    '    CNPJ = :CNPJ,' + sLineBreak +
    '    UF = :UF' + sLineBreak +
    'WHERE' + sLineBreak +
    '    ID = :ID';
end;

class function TSQLEnterpriseUtil.GetUpdateActive: String;
begin
  Result:=
    'UPDATE' + sLineBreak +
    '    ENTERPRISE' + sLineBreak +
    'SET' + sLineBreak +
    '    IS_ACTIVE = :IS_ACTIVE' + sLineBreak +
    'WHERE' + sLineBreak +
    '    ID = :ID';
end;

class function TSQLEnterpriseUtil.GetLock: String;
begin
  Result:=
    'SELECT' + sLineBreak +
    '    ID' + sLineBreak +
    'FROM' + sLineBreak +
    '    ENTERPRISE' + sLineBreak +
    'WHERE' + sLineBreak +
    '    ID = :ID' + sLineBreak +
    'WITH LOCK';
end;

end.
