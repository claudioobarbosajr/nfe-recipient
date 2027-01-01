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
    procedure FinishRead;

    function Transaction: TSQLTransaction;

  end;

  { TFirebirdTransactionService }

  TFirebirdTransactionService = class(TInterfacedObject, IFirebirdTransactionService)
  private
    FTransaction: TSQLTransaction;
    FConnection : IFirebirdConnectionService;
    FIsStarted: Boolean;

  public
    constructor Create(AConnection: IFirebirdConnectionService);
    destructor Destroy; override;

    procedure StartTransaction;
    procedure Commit;
    procedure Rollback;
    procedure FinishRead;

    function Transaction: TSQLTransaction;

  end;

implementation

{ TFirebirdTransactionService }

constructor TFirebirdTransactionService.Create(AConnection: IFirebirdConnectionService);
begin
  inherited Create;

  FConnection:=AConnection;
  FTransaction:=TSQLTransaction.Create(Nil);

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
  if not FTransaction.Active then
  begin
    FTransaction.StartTransaction;
  end;

  FIsStarted:=True;
end;

procedure TFirebirdTransactionService.Commit;
begin
  FTransaction.Commit;

  FIsStarted:=False;
end;

procedure TFirebirdTransactionService.Rollback;
begin
  FIsStarted:=False;

  FTransaction.Rollback;
end;

procedure TFirebirdTransactionService.FinishRead;
begin
  if FIsStarted or not FTransaction.Active then
  begin
    Exit;
  end;

  FTransaction.Commit;
end;

function TFirebirdTransactionService.Transaction: TSQLTransaction;
begin
  Result:=FTransaction;
end;

end.

