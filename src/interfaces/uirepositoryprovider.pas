unit UIRepositoryProvider;

{$mode ObjFPC}{$H+}

interface

uses
  UFirebirdFactory, UEnterpriseRepository, UNFeManifestRepository;

type

  { IRepositoryProvider }

  IRepositoryProvider = interface
    ['{A3CBFBD8-56C3-4DC9-8CBE-613FD9DF36DC}']

    procedure StartTransaction;
    procedure Commit;
    procedure Rollback;

    function Enterprise : IEnterpriseRepository;
    function NFeManifest: INFeManifestRepository;

  end;

  { TRepositoryProvider }

  TRepositoryProvider = class(TInterfacedObject, IRepositoryProvider)
  private
    FFactory: IFirebirdFactory;

    FEnterprise : IEnterpriseRepository;
    FNFeManifest: INFeManifestRepository;

  public
    constructor Create(AFactory: IFirebirdFactory);

    procedure StartTransaction;
    procedure Commit;
    procedure Rollback;

    function Enterprise : IEnterpriseRepository;
    function NFeManifest: INFeManifestRepository;
  end;

implementation

{ TRepositoryProvider }

constructor TRepositoryProvider.Create(AFactory: IFirebirdFactory);
begin
  inherited Create;

  FFactory:=AFactory;
end;

procedure TRepositoryProvider.StartTransaction;
begin
  FFactory.Transaction.StartTransaction;
end;

procedure TRepositoryProvider.Commit;
begin
  FFactory.Transaction.Commit;
end;

procedure TRepositoryProvider.Rollback;
begin
  FFactory.Transaction.Rollback;
end;

function TRepositoryProvider.Enterprise: IEnterpriseRepository;
begin
  if not Assigned(FEnterprise) then
  begin
    FEnterprise:=TEnterpriseRepository.Create(
      FFactory
    );
  end;

  Result:=FEnterprise;
end;

function TRepositoryProvider.NFeManifest: INFeManifestRepository;
begin
  if not Assigned(FNFeManifest) then
  begin
    FNFeManifest:=TNFeManifestRepository.Create(
      FFactory
    );
  end;

  Result:=FNFeManifest;
end;

end.
