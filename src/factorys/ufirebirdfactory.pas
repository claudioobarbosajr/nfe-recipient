unit UFirebirdFactory;

{$mode ObjFPC}{$H+}

interface

uses
  UFirebirdConnectionService, UFirebirdTransactionService, UFirebirdQueryService, ULogService;

type

  IFirebirdFactory = interface
    ['{D93A9F1B-FF9A-4D1E-81C7-9B4A6DCE6D71}']

    function Connection: IFirebirdConnectionService;
    function Transaction: IFirebirdTransactionService;

    function Query: IFirebirdQueryService;

  end;

  { TFirebirdFactory }

  TFirebirdFactory = class(TInterfacedObject, IFirebirdFactory)
  private
    FConnection: IFirebirdConnectionService;
    FTransaction: IFirebirdTransactionService;

    FQuery: IFirebirdQueryService;

  public
    constructor Create(ALogger: ILogger; const ADatabaseName: String);

    function Connection: IFirebirdConnectionService;
    function Transaction: IFirebirdTransactionService;

    function Query: IFirebirdQueryService;

  end;

implementation

{ TFirebirdFactory }

constructor TFirebirdFactory.Create(ALogger: ILogger; const ADatabaseName: String);
begin
  inherited Create;

  FConnection:=TFirebirdConnectionService.Create(ALogger, ADatabaseName);
  FTransaction:=TFirebirdTransactionService.Create(FConnection);

  FQuery:=TFirebirdQueryService.Create(FConnection, FTransaction, ALogger);
end;

function TFirebirdFactory.Connection: IFirebirdConnectionService;
begin
  Result:=FConnection;
end;

function TFirebirdFactory.Transaction: IFirebirdTransactionService;
begin
  Result:=FTransaction;
end;

function TFirebirdFactory.Query: IFirebirdQueryService;
begin
  Result:=FQuery;
end;

end.
