unit UFirebirdTransactionService;

{$mode ObjFPC}{$H+}

interface

uses
  SQLDB, UFirebirdConnectionService;

type

  { IFirebirdTransactionService }

  IFirebirdTransactionService = interface
    ['{A75E9D39-9325-467E-90A8-C856D1A78E79}']

    procedure StartTransaction;
    procedure Commit;
    procedure Rollback;

    function Transaction: TSQLTransaction;

  end;

  { TFirebirdTransactionService }

  TFirebirdTransactionService = class(TInterfacedObject, IFirebirdTransactionService)
  private
    FTransaction: TSQLTransaction;
    FConnection : IFirebirdConnectionService;

  public
    constructor Create(AConnection: IFirebirdConnectionService);
    destructor Destroy; override;

    procedure StartTransaction;
    procedure Commit;
    procedure Rollback;

    function Transaction: TSQLTransaction;

  end;

implementation

{ TFirebirdTransactionService }

constructor TFirebirdTransactionService.Create(AConnection: IFirebirdConnectionService);
begin
  inherited Create;

  FConnection:=AConnection;
  FTransaction:=TSQLTransaction.Create(nil);

  FTransaction.DataBase:=FConnection.Connection;

  FTransaction.Params.Add('read_committed');
  FTransaction.Params.Add('no_rec_version');
  FTransaction.Params.Add('wait');
end;

destructor TFirebirdTransactionService.Destroy;
begin
  FTransaction.Free;

  inherited Destroy;
end;

procedure TFirebirdTransactionService.StartTransaction;
begin
  if FTransaction.Active then
  begin
    Exit;
  end;

  FTransaction.StartTransaction;
end;

procedure TFirebirdTransactionService.Commit;
begin
  FTransaction.Commit;
end;

procedure TFirebirdTransactionService.Rollback;
begin
  FTransaction.Rollback;
end;

function TFirebirdTransactionService.Transaction: TSQLTransaction;
begin
  Result:=FTransaction;
end;

end.

