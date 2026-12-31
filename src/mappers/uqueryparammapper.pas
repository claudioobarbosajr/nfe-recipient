unit UQueryParamMapper;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, TypInfo, Variants, UFirebirdQueryService;

type

  { TQueryParamMapper }

  TQueryParamMapper = class
  private
    class function GetProperties(AModel: TPersistent; out APropList: PPropList): Integer;
  public
    class procedure ApplyParamsWithID(AQuery: IFirebirdQueryService; AModel: TPersistent);
    class procedure ApplyParamsWithoutID(AQuery: IFirebirdQueryService; AModel: TPersistent);
  end;

implementation

uses
  UStringUtil;

{ TQueryParamMapper }

class function TQueryParamMapper.GetProperties(AModel: TPersistent; out APropList: PPropList): Integer;
begin
  Result:=GetPropList(
    AModel.ClassInfo,
    tkProperties,
    nil
  );

  APropList:=nil;

  if Result > 0 then
  begin
    GetMem(
      APropList,
      Result * SizeOf(Pointer)
    );

    GetPropList(
      AModel.ClassInfo,
      tkProperties,
      APropList
    );
  end;
end;

class procedure TQueryParamMapper.ApplyParamsWithID(AQuery: IFirebirdQueryService; AModel: TPersistent);
var
  PropList: PPropList;

  PropCount,
    I: Integer;

  FieldName: String;
begin
  PropList:=nil;

  PropCount:=GetProperties(
    AModel,
    PropList
  );

  try
    for I:=0 to PropCount - 1 do
    begin
      FieldName:=
        TStringUtil.CamelCaseToSnakeCase(
          PropList^[I]^.Name
        );

      AQuery.Param(
        FieldName,
        GetPropValue(
          AModel,
          PropList^[I]^.Name
        )
      );
    end;
  finally
    if Assigned(PropList) then
    begin
      FreeMem(PropList);
    end;
  end;
end;

class procedure TQueryParamMapper.ApplyParamsWithoutID(AQuery: IFirebirdQueryService; AModel: TPersistent);
var
  PropList: PPropList;

  PropCount,
    I: Integer;

  FieldName: String;
begin
  PropList:=nil;

  PropCount:=GetProperties(
    AModel,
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

      AQuery.Param(
        FieldName,
        GetPropValue(
          AModel,
          PropList^[I]^.Name
        )
      );
    end;
  finally
    if Assigned(PropList) then
    begin
      FreeMem(PropList);
    end;
  end;

  PropCount:=GetProperties(
    AModel,
    PropList
  );
end;

end.
