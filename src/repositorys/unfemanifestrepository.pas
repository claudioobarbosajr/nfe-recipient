unit UNFeManifestRepository;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, UNFeManifestModel, USQLGeneratorUtil, UQueryParamMapper, UFirebirdQueryService, UFirebirdFactory, USQLNFeManifestUtil;

type

  INFeManifestRepository = interface
    ['{7FA4875E-76C7-4D8D-B8FA-2DB4D71A5A8A}']

    procedure Insert(ANFeManifest: TNFeManifestModel);
    procedure Update(ANFeManifest: TNFeManifestModel);

    function FindByID(AID: Integer): TNFeManifestModel;
    function FindByEnterprise(AIDEnterprise: Integer): TNFeManifestList;
    function CountByEnterprise(AIDEnterprise: Integer): Integer;

    function FindByNFeKey(AIDEnterprise: Integer; ANFeManifestKey: String): TNFeManifestModel;

    function IsCancelled(AIDEnterprise: Integer; const ANFeKey: String): Boolean;
    procedure Cancel(AIDEnterprise: Integer; const ANFeKey: String);

  end;

  { TNFeManifestRepository }

  TNFeManifestRepository = class(TInterfacedObject, INFeManifestRepository)
  private
    FFactory: IFirebirdFactory;

    function ReadNote: TNFeManifestModel;

  public
    constructor Create(AFactory: IFirebirdFactory);

    procedure Insert(ANFeManifest: TNFeManifestModel);
    procedure Update(ANFeManifest: TNFeManifestModel);

    function FindByID(AID: Integer): TNFeManifestModel;
    function FindByEnterprise(AIDEnterprise: Integer): TNFeManifestList;
    function CountByEnterprise(AIDEnterprise: Integer): Integer;

    function FindByNFeKey(AIDEnterprise: Integer; ANFeManifestKey: String): TNFeManifestModel;

    function IsCancelled(AIDEnterprise: Integer; const ANFeKey: String): Boolean;
    procedure Cancel(AIDEnterprise: Integer; const ANFeKey: String);
  end;

implementation

{ TNFeManifestRepository }

constructor TNFeManifestRepository.Create(AFactory: IFirebirdFactory);
begin
  FFactory:=AFactory;
end;

function TNFeManifestRepository.ReadNote: TNFeManifestModel;
begin
  Result:=TNFeManifestModel.Create;

  Result.ID:=FFactory.Query.FieldAsInteger('ID');
  Result.IDEnterprise:=FFactory.Query.FieldAsSmallInt('ID_ENTERPRISE');
  Result.NFeKey:=FFactory.Query.FieldAsString('NFE_KEY');
  Result.SchemaXML:=FFactory.Query.FieldAsString('SCHEMA_XML');
  Result.FullXML:=FFactory.Query.FieldAsString('FULL_XML');
  Result.IssueDate:=FFactory.Query.FieldAsDateTime('ISSUE_DATE');
  Result.Issuer:=FFactory.Query.FieldAsString('ISSUER');
  Result.TotalValue:=FFactory.Query.FieldAsCurrency('TOTAL_VALUE');
  Result.EventStatus:=FFactory.Query.FieldAsString('EVENT_STATUS');
  Result.OriginalXML:=FFactory.Query.FieldAsString('ORIGINAL_XML');
  Result.IsCancelled:=FFactory.Query.FieldAsSmallInt('IS_CANCELLED');
  Result.CienciaAttempts:=FFactory.Query.FieldAsInteger('CIENCIA_ATTEMPTS');
  Result.CienciaRefusals:=FFactory.Query.FieldAsInteger('CIENCIA_REFUSALS');
  Result.CienciaRefused:=FFactory.Query.FieldAsSmallInt('CIENCIA_REFUSED');
  Result.CienciaLastTry:=FFactory.Query.FieldAsDateTime('CIENCIA_LAST_TRY');
  Result.CienciaReason:=FFactory.Query.FieldAsString('CIENCIA_REASON');
end;

procedure TNFeManifestRepository.Insert(ANFeManifest: TNFeManifestModel);
begin
  FFactory
    .Query
    .SQL(
      TSQLGeneratorUtil.GetInsert(
        TNFeManifestModel
      )
    );

  TQueryParamMapper.ApplyParamsWithoutID(
    FFactory.Query,
    ANFeManifest
  );

  FFactory
    .Query
    .ExecSQL;
end;

procedure TNFeManifestRepository.Update(ANFeManifest: TNFeManifestModel);
begin
  FFactory
    .Query
    .SQL(
      TSQLGeneratorUtil.GetUpdate(
        TNFeManifestModel
      )
    );

  TQueryParamMapper.ApplyParamsWithID(
    FFactory.Query,
    ANFeManifest
  );

  FFactory
    .Query
    .ExecSQL;
end;

function TNFeManifestRepository.FindByID(AID: Integer): TNFeManifestModel;
begin
  Result:=nil;

  FFactory
    .Query
    .SQL(
      TSQLGeneratorUtil.GetSelectByID(
        TNFeManifestModel
      )
    )
    .Param('ID', AID)
    .Open;

  if FFactory.Query.EOF then
  begin
    Exit;
  end;

  Result:=ReadNote;
end;

function TNFeManifestRepository.CountByEnterprise(AIDEnterprise: Integer): Integer;
begin
  FFactory
    .Query
    .SQL(
      TSQLNFeManifestUtil.GetCountByEnterprise
    )
    .Param('ID_ENTERPRISE', AIDEnterprise)
    .Open;

  Result:=FFactory.Query.FieldAsInteger('QUANTITY');
end;

function TNFeManifestRepository.FindByEnterprise(AIDEnterprise: Integer): TNFeManifestList;
begin
  Result:=TNFeManifestList.Create(True);

  FFactory
    .Query
    .SQL(
      TSQLNFeManifestUtil.GetSelectByEnterprise(
        TNFeManifestModel
      )
    )
    .Param('ID_ENTERPRISE', AIDEnterprise)
    .Open;

  while not FFactory.Query.EOF do
  begin
    Result.Add(ReadNote);

    FFactory.Query.Next;
  end;
end;

function TNFeManifestRepository.FindByNFeKey(AIDEnterprise: Integer; ANFeManifestKey: String): TNFeManifestModel;
begin
  Result:=Nil;

  FFactory
    .Query
    .SQL(
      TSQLNFeManifestUtil.GetSelectByNFeKey(
        TNFeManifestModel
      )
    )
    .Param('ID_ENTERPRISE', AIDEnterprise)
    .Param('NFE_KEY', ANFeManifestKey)
    .Open;

  if FFactory.Query.EOF then
  begin
    Exit;
  end;

  Result:=ReadNote;
end;

function TNFeManifestRepository.IsCancelled(AIDEnterprise: Integer; const ANFeKey: String): Boolean;
begin
  FFactory
    .Query
    .SQL(
      TSQLNFeManifestUtil.GetSelectCancellation
    )
    .Param('ID_ENTERPRISE', AIDEnterprise)
    .Param('NFE_KEY', ANFeKey)
    .Open;

  Result:=FFactory.Query.FieldAsInteger('QUANTITY') > 0;
end;

procedure TNFeManifestRepository.Cancel(AIDEnterprise: Integer; const ANFeKey: String);
begin
  if not IsCancelled(AIDEnterprise, ANFeKey) then
  begin
    FFactory
      .Query
      .SQL(
        TSQLNFeManifestUtil.GetInsertCancellation
      )
      .Param('ID_ENTERPRISE', AIDEnterprise)
      .Param('NFE_KEY', ANFeKey)
      .ExecSQL;
  end;

  FFactory
    .Query
    .SQL(
      TSQLNFeManifestUtil.GetCancelNote
    )
    .Param('ID_ENTERPRISE', AIDEnterprise)
    .Param('NFE_KEY', ANFeKey)
    .ExecSQL;
end;

end.
