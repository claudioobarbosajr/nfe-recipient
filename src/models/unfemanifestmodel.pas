unit UNFeManifestModel;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, Generics.Collections;

type
  TNFeManifestModel = class(TPersistent)
  private
    FID: Integer;
    FIDEnterprise: SmallInt;
    FNFeKey: String;
    FSchemaXML: String;
    FFullXML: String;
    FIssueDate: TDateTime;
    FIssuer: String;
    FTotalValue: Currency;
    FEventStatus: String;
    FOriginalXML: String;
    FIsCancelled: SmallInt;
    FAcknowledgmentAttempts: Integer;
    FAcknowledgmentRefusals: Integer;
    FAcknowledgmentRefused: SmallInt;
    FAcknowledgmentLastTry: TDateTime;
    FAcknowledgmentReason: String;
    FHasXML: Boolean;

  public
    function XML: String;

    property HasXML: Boolean read FHasXML write FHasXML;

  published
    property ID: Integer read FID write FID;
    property IDEnterprise: SmallInt read FIDEnterprise write FIDEnterprise;
    property NFeKey: String read FNFeKey write FNFeKey;
    property SchemaXML: String read FSchemaXML write FSchemaXML;
    property FullXML: String read FFullXML write FFullXML;
    property IssueDate: TDateTime read FIssueDate write FIssueDate;
    property Issuer: String read FIssuer write FIssuer;
    property TotalValue: Currency read FTotalValue write FTotalValue;
    property EventStatus: String read FEventStatus write FEventStatus;
    property OriginalXML: String read FOriginalXML write FOriginalXML;
    property IsCancelled: SmallInt read FIsCancelled write FIsCancelled;
    property AcknowledgmentAttempts: Integer read FAcknowledgmentAttempts write FAcknowledgmentAttempts;
    property AcknowledgmentRefusals: Integer read FAcknowledgmentRefusals write FAcknowledgmentRefusals;
    property AcknowledgmentRefused: SmallInt read FAcknowledgmentRefused write FAcknowledgmentRefused;
    property AcknowledgmentLastTry: TDateTime read FAcknowledgmentLastTry write FAcknowledgmentLastTry;
    property AcknowledgmentReason: String read FAcknowledgmentReason write FAcknowledgmentReason;

  end;

  TNFeManifestList = specialize TObjectList<TNFeManifestModel>;

implementation

{ TNFeManifestModel }

function TNFeManifestModel.XML: String;
begin
  Result:=FOriginalXML;

  if Result = '' then
  begin
    Result:=FFullXML;
  end;
end;

end.

