unit UFirebirdQueryService;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, TypInfo, DB, SQLDB, Variants, UFirebirdConnectionService, UFirebirdTransactionService, ULogService;

type

  { IFirebirdQueryService }

  IFirebirdQueryService = interface
    ['{1D17DBE9-371C-4CD7-9C34-8E53EB68108A}']

    procedure Next;

    function SQL(const ASQL: String): IFirebirdQueryService;

    function Param(const AParamName: String; AValue: Variant): IFirebirdQueryService;

    function GetSQL: String;

    function Open: IFirebirdQueryService;
    function EOF: Boolean;

    function ExecSQL: IFirebirdQueryService;

    function GetFormattedSQL: String;

    function FieldAsInteger(const AFieldName: String): Integer;
    function FieldAsSmallInt(const AFieldName: String): SmallInt;
    function FieldAsString(const AFieldName: String): String;
    function FieldAsDateTime(const AFieldName: String): TDateTime;
    function FieldAsCurrency(const AFieldName: String): Currency;

  end;

  { TFirebirdQueryService }

  TFirebirdQueryService = class(TInterfacedObject, IFirebirdQueryService)
  private
    FQuery: TSQLQuery;
    FConnection: IFirebirdConnectionService;
    FTransaction: IFirebirdTransactionService;
    FLogger: ILogger;

  public
    constructor Create(AConnection: IFirebirdConnectionService; ATransaction: IFirebirdTransactionService; ALogger: ILogger);
    destructor Destroy; override;

    procedure Next;

    function SQL(const ASQL: String): IFirebirdQueryService;

    function Param(const AParamName: String; AValue: Variant): IFirebirdQueryService;

    function GetSQL: String;

    function Open: IFirebirdQueryService;
    function EOF: Boolean;

    function ExecSQL: IFirebirdQueryService;

    function GetFormattedSQL: String;

    function FieldAsInteger(const AFieldName: String): Integer;
    function FieldAsSmallInt(const AFieldName: String): SmallInt;
    function FieldAsString(const AFieldName: String): String;
    function FieldAsDateTime(const AFieldName: String): TDateTime;
    function FieldAsCurrency(const AFieldName: String): Currency;
  end;

implementation

uses
  IBConnection;

{ TFirebirdQueryService }

constructor TFirebirdQueryService.Create(AConnection: IFirebirdConnectionService; ATransaction: IFirebirdTransactionService; ALogger: ILogger);
begin
  inherited Create;

  FConnection:=AConnection;
  FTransaction:=ATransaction;
  FLogger:=ALogger;

  FQuery:=TSQLQuery.Create(Nil);

  FQuery.DataBase:=FConnection.Connection;
  FQuery.Transaction:=FTransaction.Transaction;
end;

destructor TFirebirdQueryService.Destroy;
begin
  FQuery.Free;

  inherited Destroy;
end;

procedure TFirebirdQueryService.Next;
begin
  FQuery.Next;
end;

function TFirebirdQueryService.SQL(const ASQL: String): IFirebirdQueryService;
begin
  FQuery.Close;

  FQuery.SQL.Clear;
  FQuery.SQL.Add(ASQL);

  Result:=Self;
end;

function TFirebirdQueryService.Param(const AParamName: String; AValue: Variant): IFirebirdQueryService;
begin
  FQuery.ParamByName(AParamName).Value:=AValue;

  Result:=Self;
end;

function TFirebirdQueryService.GetSQL: String;
begin
  Result:=FQuery.SQL.Text;
end;

function TFirebirdQueryService.Open: IFirebirdQueryService;
begin
  FConnection.Connect;

  FQuery.Open;

  Result:=Self;
end;

function TFirebirdQueryService.EOF: Boolean;
begin
  Result:=FQuery.EOF;
end;

function TFirebirdQueryService.GetFormattedSQL: String;
var
  ParamName,
    ParamValue: String;

  I: Integer;
begin
  Result:=FQuery.SQL.Text;

  for I:=0 to FQuery.Params.Count - 1 do
  begin
    ParamName:=':' + FQuery.Params[I].Name;

    if FQuery.Params[I].IsNull then
    begin
      ParamValue:='NULL';
    end
    else
    begin
      ParamValue:=QuotedStr(VarToStr(FQuery.Params[I].Value));
    end;

    Result:=
      StringReplace(Result, ParamName, ParamValue,
        [rfReplaceAll, rfIgnoreCase]
      );
  end;
end;

function TFirebirdQueryService.ExecSQL: IFirebirdQueryService;
begin
  FConnection.Connect;

  FQuery.ExecSQL;

  Result:=Self;
end;

function TFirebirdQueryService.FieldAsInteger(const AFieldName: String): Integer;
begin
  Result:=FQuery.FieldByName(AFieldName).AsInteger;
end;

function TFirebirdQueryService.FieldAsSmallInt(const AFieldName: String): SmallInt;
begin
  Result:=FQuery.FieldByName(AFieldName).AsInteger;
end;

function TFirebirdQueryService.FieldAsString(const AFieldName: String): String;
begin
  Result:=FQuery.FieldByName(AFieldName).AsString;
end;

function TFirebirdQueryService.FieldAsDateTime(const AFieldName: String): TDateTime;
begin
  Result:=FQuery.FieldByName(AFieldName).AsDateTime;
end;

function TFirebirdQueryService.FieldAsCurrency(const AFieldName: String): Currency;
begin
  Result:=FQuery.FieldByName(AFieldName).AsCurrency;
end;

end.
