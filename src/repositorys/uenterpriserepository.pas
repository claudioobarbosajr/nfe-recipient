unit UEnterpriseRepository;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, UEnterpriseModel, USQLGeneratorUtil, USQLEnterpriseUtil, UQueryParamMapper, UFirebirdQueryService, UFirebirdFactory;

type

  IEnterpriseRepository = interface
    ['{89E42572-DC86-4CBF-91B9-70E4BAB35ECD}']

    procedure Insert(AEnterprise: TEnterpriseModel);
    procedure Update(AEnterprise: TEnterpriseModel);
    procedure UpdateRegistration(AEnterprise: TEnterpriseModel);
    procedure UpdateActive(AID: Integer; AActive: Boolean);
    procedure Lock(AID: Integer);

    function HasRegistrationFields: Boolean;

    function FindByID(AID: Integer): TEnterpriseModel;
    function FindAll: TEnterpriseList;

  end;

  { TEnterpriseRepository }

  TEnterpriseRepository = class(TInterfacedObject, IEnterpriseRepository)
  private
    FFactory: IFirebirdFactory;

    function ReadEnterprise: TEnterpriseModel;

  public
    constructor Create(AFactory: IFirebirdFactory);

    procedure Insert(AEnterprise: TEnterpriseModel);
    procedure Update(AEnterprise: TEnterpriseModel);
    procedure UpdateRegistration(AEnterprise: TEnterpriseModel);
    procedure UpdateActive(AID: Integer; AActive: Boolean);
    procedure Lock(AID: Integer);

    function HasRegistrationFields: Boolean;

    function FindByID(AID: LongInt): TEnterpriseModel;
    function FindAll: TEnterpriseList;

  end;

implementation

{ TEnterpriseRepository }

constructor TEnterpriseRepository.Create(AFactory: IFirebirdFactory);
begin
  inherited Create;

  FFactory:=AFactory;
end;

function TEnterpriseRepository.ReadEnterprise: TEnterpriseModel;
begin
  Result:=TEnterpriseModel.Create;

  Result.ID:=FFactory.Query.FieldAsInteger('ID');
  Result.LegalName:=FFactory.Query.FieldAsString('LEGAL_NAME');
  Result.CNPJ:=FFactory.Query.FieldAsString('CNPJ');
  Result.LastReturnNSU:=FFactory.Query.FieldAsString('LAST_RETURN_NSU');
  Result.MaxReturnNSU:=FFactory.Query.FieldAsString('MAX_RETURN_NSU');
  Result.LastDateTime:=FFactory.Query.FieldAsDateTime('LAST_DATE_TIME');
  Result.UF:=FFactory.Query.FieldAsString('UF');
  Result.IsActive:=FFactory.Query.FieldAsSmallInt('IS_ACTIVE');
end;

procedure TEnterpriseRepository.Insert(AEnterprise: TEnterpriseModel);
begin
  FFactory
    .Query
    .SQL(
      TSQLGeneratorUtil.GetInsert(
        TEnterpriseModel
      )
    );

  TQueryParamMapper.ApplyParamsWithoutID(
    FFactory.Query,
    AEnterprise
  );

  FFactory
    .Query
    .ExecSQL;
end;

procedure TEnterpriseRepository.Update(AEnterprise: TEnterpriseModel);
begin
  FFactory
    .Query
    .SQL(
      TSQLGeneratorUtil.GetUpdate(
        TEnterpriseModel
     )
   );

  TQueryParamMapper.ApplyParamsWithID(
    FFactory.Query,
    AEnterprise
  );

  FFactory
    .Query
    .ExecSQL;
end;

procedure TEnterpriseRepository.UpdateRegistration(AEnterprise: TEnterpriseModel);
begin
  FFactory
    .Query
    .SQL(
      TSQLEnterpriseUtil.GetUpdateRegistration
    )
    .Param('LEGAL_NAME', AEnterprise.LegalName)
    .Param('CNPJ', AEnterprise.CNPJ)
    .Param('UF', AEnterprise.UF)
    .Param('ID', AEnterprise.ID)
    .ExecSQL;
end;

procedure TEnterpriseRepository.UpdateActive(AID: Integer; AActive: Boolean);
begin
  FFactory
    .Query
    .SQL(
      TSQLEnterpriseUtil.GetUpdateActive
    )
    .Param('IS_ACTIVE', Ord(AActive))
    .Param('ID', AID)
    .ExecSQL;
end;

procedure TEnterpriseRepository.Lock(AID: Integer);
begin
  FFactory
    .Query
    .SQL(
      TSQLEnterpriseUtil.GetLock
    )
    .Param('ID', AID)
    .Open;
end;

function TEnterpriseRepository.HasRegistrationFields: Boolean;
begin
  try
    FFactory
      .Query
      .SQL(
        TSQLEnterpriseUtil.GetRegistrationFields
      )
      .Open;

    Result:=FFactory.Query.FieldAsInteger('QUANTITY') = 2;
  finally
    FFactory.Transaction.FinishRead;
  end;
end;

function TEnterpriseRepository.FindByID(AID: LongInt): TEnterpriseModel;
begin
  Result:=Nil;

  try
    FFactory
      .Query
      .SQL(
        TSQLGeneratorUtil.GetSelectByID(
          TEnterpriseModel
        )
      )
      .Param('ID', AID)
      .Open;

    if FFactory.Query.EOF then
    begin
      Exit;
    end;

    Result:=ReadEnterprise;
  finally
    FFactory.Transaction.FinishRead;
  end;
end;

function TEnterpriseRepository.FindAll: TEnterpriseList;
begin
  Result:=TEnterpriseList.Create(True);

  try
    FFactory
      .Query
      .SQL(
        TSQLGeneratorUtil.GetSelectAll(
          TEnterpriseModel
        )
      )
      .Open;

    while not FFactory.Query.EOF do
    begin
      Result.Add(ReadEnterprise);

      FFactory.Query.Next;
    end;
  finally
    FFactory.Transaction.FinishRead;
  end;
end;

end.

