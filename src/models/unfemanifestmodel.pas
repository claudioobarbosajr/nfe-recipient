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
    FCienciaAttempts: Integer;
    FCienciaRefusals: Integer;
    FCienciaRefused: SmallInt;
    FCienciaLastTry: TDateTime;
    FCienciaReason: String;

  public
    function XML: String;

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
    // Bytes que vieram da SEFAZ: qualquer conversão invalida a assinatura.
    property OriginalXML: String read FOriginalXML write FOriginalXML;
    property IsCancelled: SmallInt read FIsCancelled write FIsCancelled;
    property CienciaAttempts: Integer read FCienciaAttempts write FCienciaAttempts;
    property CienciaRefusals: Integer read FCienciaRefusals write FCienciaRefusals;
    property CienciaRefused: SmallInt read FCienciaRefused write FCienciaRefused;
    property CienciaLastTry: TDateTime read FCienciaLastTry write FCienciaLastTry;
    property CienciaReason: String read FCienciaReason write FCienciaReason;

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

