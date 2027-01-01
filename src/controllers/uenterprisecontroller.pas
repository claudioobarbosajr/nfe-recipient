unit UEnterpriseController;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, UEnterpriseView, UEnterpriseModel, UIRepositoryProvider, UCertificateService, UFiscalUtil, ULogService;

type

  { TEnterpriseController }

  TEnterpriseController = class
  private
    FView: TEnterpriseView;
    FRepository: IRepositoryProvider;
    FCertificate: ICertificateService;
    FLogger: ILogger;
    FConfig: TFiscalConfig;
    FEnterprises: TEnterpriseList;

    procedure OnNewClick(Sender: TObject);
    procedure OnEditClick(Sender: TObject);
    procedure OnActiveClick(Sender: TObject);
    procedure OnSelection(Sender: TObject; ACol, ARow: Integer);

    function Selected: TEnterpriseModel;
    function CertificateOf(AEnterprise: TEnterpriseModel; out AAlert: Boolean): String;

    procedure LoadGrid;
    procedure UpdateButtons;
    procedure Edit(AEnterprise: TEnterpriseModel);

  public
    constructor Create(AView: TEnterpriseView; ARepository: IRepositoryProvider; ALogger: ILogger; const AConfig: TFiscalConfig);
    destructor Destroy; override;

  end;

implementation

uses
  UEnterpriseEditView, UEnterpriseEditController, UEnterpriseUtil, UMessageController, UViewUtil, UOverlayUtil;

{ TEnterpriseController }

procedure TEnterpriseController.OnNewClick(Sender: TObject);
begin
  Edit(Nil);
end;

procedure TEnterpriseController.OnEditClick(Sender: TObject);
begin
  if Assigned(Selected) then
  begin
    Edit(Selected);
  end;
end;

procedure TEnterpriseController.OnActiveClick(Sender: TObject);
var
  Message: IMessageController;
begin
  if not Assigned(Selected) then
  begin
    Exit;
  end;

  if Selected.IsActive = 1 then
  begin
    with TOverlayUtil.Create(FView) do
    try
      Message:=TMessageController.Create;

      if not Message.UserShowMessage('Desativar esta empresa?', '', [tmQuestion]) then
      begin
        Exit;
      end;
    finally
      Free;
    end;
  end;

  FRepository.StartTransaction;
  try
    FRepository.Enterprise.UpdateActive(Selected.ID, Selected.IsActive <> 1);

    FRepository.Commit;
  except
    FRepository.Rollback;

    raise;
  end;

  LoadGrid;
end;

procedure TEnterpriseController.OnSelection(Sender: TObject; ACol, ARow: Integer);
begin
  UpdateButtons;
end;

function TEnterpriseController.Selected: TEnterpriseModel;
var
  Index: Integer;
begin
  Result:=Nil;

  Index:=FView.EnterpriseGrid.Row - 1;

  if Assigned(FEnterprises) and (Index >= 0) and (Index < FEnterprises.Count) then
  begin
    Result:=FEnterprises[Index];
  end;
end;

function TEnterpriseController.CertificateOf(AEnterprise: TEnterpriseModel; out AAlert: Boolean): String;
var
  Source: TCertificateSource;
  Info: TCertificateInfo;
begin
  Source:=FCertificate.Locate(AEnterprise, FConfig);

  if (Source.Kind = ckLegacy) and (FConfig.Environment = feDisabled) then
  begin
    AAlert:=False;

    Result:='Definido no fiscal.ini.';

    Exit;
  end;

  Info:=FCertificate.ReadSource(Source);

  AAlert:=TEnterpriseUtil.CertificateState(Info, AEnterprise.CNPJ, Now) <> csValid;

  Result:=TEnterpriseUtil.CertificateText(Info, AEnterprise.CNPJ, Now);
end;

procedure TEnterpriseController.LoadGrid;
var
  Enterprise: TEnterpriseModel;
  Alert: Boolean;
  I, Row: Integer;
begin
  Row:=FView.EnterpriseGrid.Row;

  FreeAndNil(FEnterprises);
  FEnterprises:=FRepository.Enterprise.FindAll;

  FView.AlertRows.Clear;
  FView.EnterpriseGrid.RowCount:=FEnterprises.Count + 1;

  for I:=0 to FEnterprises.Count-1 do
  begin
    Enterprise:=FEnterprises[I];

    FView.EnterpriseGrid.Cells[0, I + 1]:=Enterprise.LegalName;
    FView.EnterpriseGrid.Cells[1, I + 1]:=TEnterpriseUtil.FormatCNPJ(Enterprise.CNPJ);
    FView.EnterpriseGrid.Cells[2, I + 1]:=Enterprise.UF;
    FView.EnterpriseGrid.Cells[CERTIFICATE_COLUMN, I + 1]:=CertificateOf(Enterprise, Alert);
    FView.EnterpriseGrid.Cells[4, I + 1]:='Inativa';

    if Enterprise.IsActive = 1 then
    begin
      FView.EnterpriseGrid.Cells[4, I + 1]:='Ativa';
    end;

    if Alert then
    begin
      FView.AlertRows.Add(IntToStr(I + 1));
    end;
  end;

  if (Row >= 1) and (Row <= FEnterprises.Count) then
  begin
    FView.EnterpriseGrid.Row:=Row;
  end;

  FView.EnterpriseGrid.Invalidate;

  UpdateButtons;
end;

procedure TEnterpriseController.UpdateButtons;
begin
  FView.EditButton.Enabled:=Assigned(Selected);
  FView.ActiveButton.Enabled:=Assigned(Selected);
  FView.ActiveButton.Caption:='Desativar';

  if Assigned(Selected) and (Selected.IsActive <> 1) then
  begin
    FView.ActiveButton.Caption:='Ativar';
  end;
end;

procedure TEnterpriseController.Edit(AEnterprise: TEnterpriseModel);
var
  EditView: TEnterpriseEditView;
  EditController: TEnterpriseEditController;
  CertificateText: String;
  Alert: Boolean;
begin
  CertificateText:='';

  if Assigned(AEnterprise) then
  begin
    CertificateText:=CertificateOf(AEnterprise, Alert);

    if CertificateText[Length(CertificateText)] <> '.' then
    begin
      CertificateText:=CertificateText + '.';
    end;
  end;

  EditController:=Nil;
  EditView:=TEnterpriseEditView.Create(Nil);
  try
    EditController:=TEnterpriseEditController.Create(EditView, FRepository, FCertificate, FLogger, AEnterprise, CertificateText);

    with TOverlayUtil.Create(FView) do
    try
      EditView.ShowModal;
    finally
      Free;
    end;
  finally
    EditController.Free;
    EditView.Free;
  end;

  LoadGrid;
end;

constructor TEnterpriseController.Create(AView: TEnterpriseView; ARepository: IRepositoryProvider; ALogger: ILogger; const AConfig: TFiscalConfig);
begin
  inherited Create;

  FView:=AView;
  FRepository:=ARepository;
  FLogger:=ALogger;
  FConfig:=AConfig;
  FCertificate:=TCertificateService.Create;

  FView.NewButton.OnClick:=@OnNewClick;
  FView.EditButton.OnClick:=@OnEditClick;
  FView.ActiveButton.OnClick:=@OnActiveClick;
  FView.EnterpriseGrid.OnDblClick:=@OnEditClick;
  FView.EnterpriseGrid.OnSelection:=@OnSelection;

  TViewUtil.AddBorder(FView);

  LoadGrid;
end;

destructor TEnterpriseController.Destroy;
begin
  FEnterprises.Free;

  inherited Destroy;
end;

end.
