unit UEnterpriseModel;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, Generics.Collections;

type

  TEnterpriseModel = class(TPersistent)
  private
    FID: LongInt;
    FLegalName: String;
    FCNPJ: String;
    FLastReturnNSU: String;
    FMaxReturnNSU: String;
    FLastDateTime: TDateTime;
    FUF: String;
    FIsActive: SmallInt;

  published
    property ID: LongInt read FID write FID;
    property LegalName: String read FLegalName write FLegalName;
    property CNPJ: String read FCNPJ write FCNPJ;
    property LastReturnNSU: String read FLastReturnNSU write FLastReturnNSU;
    property MaxReturnNSU: String read FMaxReturnNSU write FMaxReturnNSU;
    property LastDateTime: TDateTime read FLastDateTime write FLastDateTime;
    property UF: String read FUF write FUF;
    property IsActive: SmallInt read FIsActive write FIsActive;

  end;

  TEnterpriseList = specialize TObjectList<TEnterpriseModel>;

implementation

end.
