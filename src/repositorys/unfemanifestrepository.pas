unit UNFeManifestRepository;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, UNFeManifestModel, USQLGeneratorUtil, UQueryParamMapper, UFirebirdQueryService, UFirebirdFactory, USQLNFeManifestUtil;

type

  INFeManifestRepository = interface
    ['{7FA4875E-76C7-4D8D-B8FA-2DB4D71A5A8A}']

    procedure Insert(ANFeManifest: TNFeManifestModel);
    procedure Update(ANFeManifest: TNFeManifestModel);

    function FindByID(AID: Integer): TNFeManifestModel;
    function FindSummaryByEnterprise(AIDEnterprise: Integer): TNFeManifestList;
    function CountByEnterprise(AIDEnterprise: Integer): Integer;

    function FindByNFeKey(AIDEnterprise: Integer; const ANFeManifestKey: String): TNFeManifestModel;

    function IsCancelled(AIDEnterprise: Integer; const ANFeKey: String): Boolean;
    procedure Cancel(AIDEnterprise: Integer; const ANFeKey: String);

  end;

  { TNFeManifestRepository }

  TNFeManifestRepository = class(TInterfacedObject, INFeManifestRepository)
  private
    FFactory: IFirebirdFactory;

    function ReadSummary: TNFeManifestModel;
    function ReadNote: TNFeManifestModel;

  public
    constructor Create(AFactory: IFirebirdFactory);

    procedure Insert(ANFeManifest: TNFeManifestModel);
    procedure Update(ANFeManifest: TNFeManifestModel);

    function FindByID(AID: Integer): TNFeManifestModel;
    function FindSummaryByEnterprise(AIDEnterprise: Integer): TNFeManifestList;
    function CountByEnterprise(AIDEnterprise: Integer): Integer;

    function FindByNFeKey(AIDEnterprise: Integer; const ANFeManifestKey: String): TNFeManifestModel;

    function IsCancelled(AIDEnterprise: Integer; const ANFeKey: String): Boolean;
    procedure Cancel(AIDEnterprise: Integer; const ANFeKey: String);
  end;

implementation

{ TNFeManifestRepository }

constructor TNFeManifestRepository.Create(AFactory: IFirebirdFactory);
begin
  inherited Create;

  FFactory:=AFactory;
end;

function TNFeManifestRepository.ReadSummary: TNFeManifestModel;
begin
  Result:=TNFeManifestModel.Create;

  Result.ID:=FFactory.Query.FieldAsInteger('ID');
  Result.IDEnterprise:=FFactory.Query.FieldAsSmallInt('ID_ENTERPRISE');
  Result.NFeKey:=FFactory.Query.FieldAsString('NFE_KEY');
  Result.SchemaXML:=FFactory.Query.FieldAsString('SCHEMA_XML');
  Result.IssueDate:=FFactory.Query.FieldAsDateTime('ISSUE_DATE');
  Result.Issuer:=FFactory.Query.FieldAsString('ISSUER');
  Result.TotalValue:=FFactory.Query.FieldAsCurrency('TOTAL_VALUE');
  Result.EventStatus:=FFactory.Query.FieldAsString('EVENT_STATUS');
  Result.IsCancelled:=FFactory.Query.FieldAsSmallInt('IS_CANCELLED');
  Result.AcknowledgmentAttempts:=FFactory.Query.FieldAsInteger('ACKNOWLEDGMENT_ATTEMPTS');
  Result.AcknowledgmentRefusals:=FFactory.Query.FieldAsInteger('ACKNOWLEDGMENT_REFUSALS');
  Result.AcknowledgmentRefused:=FFactory.Query.FieldAsSmallInt('ACKNOWLEDGMENT_REFUSED');
  Result.AcknowledgmentLastTry:=FFactory.Query.FieldAsDateTime('ACKNOWLEDGMENT_LAST_TRY');
  Result.AcknowledgmentReason:=FFactory.Query.FieldAsString('ACKNOWLEDGMENT_REASON');
end;

function TNFeManifestRepository.ReadNote: TNFeManifestModel;
begin
  Result:=ReadSummary;

  Result.FullXML:=FFactory.Query.FieldAsString('FULL_XML');
  Result.OriginalXML:=FFactory.Query.FieldAsString('ORIGINAL_XML');
  Result.HasXML:=Trim(Result.XML) <> '';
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
  Result:=Nil;

  try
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
  finally
    FFactory.Transaction.FinishRead;
  end;
end;

function TNFeManifestRepository.CountByEnterprise(AIDEnterprise: Integer): Integer;
begin
  try
    FFactory
      .Query
      .SQL(
        TSQLNFeManifestUtil.GetCountByEnterprise
      )
      .Param('ID_ENTERPRISE', AIDEnterprise)
      .Open;

    Result:=FFactory.Query.FieldAsInteger('QUANTITY');
  finally
    FFactory.Transaction.FinishRead;
  end;
end;

function TNFeManifestRepository.FindSummaryByEnterprise(AIDEnterprise: Integer): TNFeManifestList;
var
  NFeManifest: TNFeManifestModel;
begin
  Result:=TNFeManifestList.Create(True);

  try
    FFactory
      .Query
      .SQL(
        TSQLNFeManifestUtil.GetSelectSummaryByEnterprise
      )
      .Param('ID_ENTERPRISE', AIDEnterprise)
      .Open;

    while not FFactory.Query.EOF do
    begin
      NFeManifest:=ReadSummary;
      NFeManifest.HasXML:=FFactory.Query.FieldAsInteger('HAS_XML') = 1;

      Result.Add(NFeManifest);

      FFactory.Query.Next;
    end;
  finally
    FFactory.Transaction.FinishRead;
  end;
end;

function TNFeManifestRepository.FindByNFeKey(AIDEnterprise: Integer; const ANFeManifestKey: String): TNFeManifestModel;
begin
  Result:=Nil;

  try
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
  finally
    FFactory.Transaction.FinishRead;
  end;
end;

function TNFeManifestRepository.IsCancelled(AIDEnterprise: Integer; const ANFeKey: String): Boolean;
begin
  try
    FFactory
      .Query
      .SQL(
        TSQLNFeManifestUtil.GetSelectCancellation
      )
      .Param('ID_ENTERPRISE', AIDEnterprise)
      .Param('NFE_KEY', ANFeKey)
      .Open;

    Result:=FFactory.Query.FieldAsInteger('QUANTITY') > 0;
  finally
    FFactory.Transaction.FinishRead;
  end;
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
