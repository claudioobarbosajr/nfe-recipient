unit UEnterpriseEditController;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, UEnterpriseEditView, UEnterpriseModel, UIRepositoryProvider, UCertificateService, ULogService;

type

  { TEnterpriseEditController }

  TEnterpriseEditController = class
  private
    FView: TEnterpriseEditView;
    FRepository: IRepositoryProvider;
    FCertificate: ICertificateService;
    FLogger: ILogger;
    FEnterprise: TEnterpriseModel;

    procedure OnChooseClick(Sender: TObject);
    procedure OnSaveClick(Sender: TObject);

    procedure ShowProblem(const AProblem: String);

    function IsNew: Boolean;
    function DuplicateProblem: String;
    function HistoryProblem: String;
    function NewCertificateProblem: String;
    function FindProblem: String;

    procedure Save;

  public
    constructor Create(AView: TEnterpriseEditView; ARepository: IRepositoryProvider; ACertificate: ICertificateService; ALogger: ILogger; AEnterprise: TEnterpriseModel; const ACertificateText: String);

  end;

implementation

uses
  Controls, LazUTF8, UEnterpriseUtil, UFiscalUtil, UViewUtil;

{ TEnterpriseEditController }

procedure TEnterpriseEditController.OnChooseClick(Sender: TObject);
begin
  if not FView.OpenDialog.Execute then
  begin
    Exit;
  end;

  FView.CertificateEdit.Text:=FView.OpenDialog.FileName;
  FView.PasswordEdit.Text:='';
  FView.PasswordEdit.SetFocus;
end;

procedure TEnterpriseEditController.OnSaveClick(Sender: TObject);
var
  Problem: String;
begin
  try
    Problem:=FindProblem;

    if Problem <> '' then
    begin
      ShowProblem(Problem);

      Exit;
    end;

    Save;
  except
    on E:Exception do
    begin
      FLogger.Save(tlError, 'Cadastro de empresa não gravado. ' + E.Message);

      ShowProblem('Não foi possível gravar. ' + E.Message);

      Exit;
    end;
  end;

  FView.PasswordEdit.Text:='';
  FView.ModalResult:=mrOK;
end;

procedure TEnterpriseEditController.ShowProblem(const AProblem: String);
begin
  FView.ProblemLabel.Caption:=AProblem;
end;

function TEnterpriseEditController.IsNew: Boolean;
begin
  Result:=not Assigned(FEnterprise);
end;

function TEnterpriseEditController.DuplicateProblem: String;
var
  Enterprises: TEnterpriseList;
  I: Integer;
begin
  Result:='';

  Enterprises:=FRepository.Enterprise.FindAll;
  try
    for I:=0 to Enterprises.Count-1 do
    begin
      if not IsNew and (Enterprises[I].ID = FEnterprise.ID) then
      begin
        Continue;
      end;

      if TEnterpriseUtil.SameCNPJ(Enterprises[I].CNPJ, FView.CNPJEdit.Text) then
      begin
        Result:='Este CNPJ já está cadastrado: ' + Enterprises[I].LegalName + '.';

        Exit;
      end;
    end;
  finally
    Enterprises.Free;
  end;
end;

function TEnterpriseEditController.HistoryProblem: String;
var
  Current: TEnterpriseModel;
begin
  Result:='';

  if IsNew or TEnterpriseUtil.SameCNPJ(FEnterprise.CNPJ, FView.CNPJEdit.Text) then
  begin
    Exit;
  end;

  Current:=FRepository.Enterprise.FindByID(FEnterprise.ID);
  try
    if not Assigned(Current) then
    begin
      Result:='A empresa não foi encontrada.';

      Exit;
    end;

    if not TEnterpriseUtil.CanChangeCNPJ(FRepository.NFeManifest.CountByEnterprise(Current.ID), Current.LastReturnNSU) then
    begin
      Result:='Esta empresa já tem notas ou consultas. Para outro CNPJ, cadastre uma nova empresa.';
    end;
  finally
    Current.Free;
  end;
end;

function TEnterpriseEditController.NewCertificateProblem: String;
begin
  Result:='';

  if FView.CertificateEdit.Text = '' then
  begin
    if FView.PasswordEdit.Text <> '' then
    begin
      Result:='Escolha o arquivo do certificado ou apague a senha.';
    end;

    Exit;
  end;

  if FView.PasswordEdit.Text = '' then
  begin
    Result:='Digite a senha do certificado.';

    Exit;
  end;

  Result:=TEnterpriseUtil.CertificateProblem(
    FCertificate.Read(FView.CertificateEdit.Text, FView.PasswordEdit.Text),
    FView.CNPJEdit.Text,
    Now
  );
end;

function TEnterpriseEditController.FindProblem: String;
begin
  Result:=TEnterpriseUtil.RegistrationProblem(
    FView.LegalNameEdit.Text,
    FView.CNPJEdit.Text,
    FView.UFComboBox.Text,
    UTF8Length(Trim(FView.LegalNameEdit.Text))
  );

  if Result = '' then
  begin
    Result:=DuplicateProblem;
  end;

  if Result = '' then
  begin
    Result:=HistoryProblem;
  end;

  if Result = '' then
  begin
    Result:=NewCertificateProblem;
  end;
end;

procedure TEnterpriseEditController.Save;
var
  Enterprise: TEnterpriseModel;
begin
  Enterprise:=TEnterpriseModel.Create;
  try
    Enterprise.LegalName:=Trim(FView.LegalNameEdit.Text);
    Enterprise.CNPJ:=TEnterpriseUtil.FormatCNPJ(FView.CNPJEdit.Text);
    Enterprise.UF:=FView.UFComboBox.Text;

    FRepository.StartTransaction;
    try
      if IsNew then
      begin
        Enterprise.LastReturnNSU:=INITIAL_NSU;
        Enterprise.MaxReturnNSU:=INITIAL_NSU;
        Enterprise.IsActive:=1;

        FRepository.Enterprise.Insert(Enterprise);
      end
      else
      begin
        Enterprise.ID:=FEnterprise.ID;

        FRepository.Enterprise.UpdateRegistration(Enterprise);
      end;

      if FView.CertificateEdit.Text <> '' then
      begin
        FCertificate.Store(Enterprise.CNPJ, FView.CertificateEdit.Text, FView.PasswordEdit.Text);
      end;

      FRepository.Commit;
    except
      FRepository.Rollback;

      raise;
    end;
  finally
    Enterprise.Free;
  end;
end;

constructor TEnterpriseEditController.Create(AView: TEnterpriseEditView; ARepository: IRepositoryProvider; ACertificate: ICertificateService; ALogger: ILogger; AEnterprise: TEnterpriseModel; const ACertificateText: String);
begin
  inherited Create;

  FView:=AView;
  FRepository:=ARepository;
  FCertificate:=ACertificate;
  FLogger:=ALogger;
  FEnterprise:=AEnterprise;

  TViewUtil.AddBorder(FView);

  FView.UFComboBox.Items.Delimiter:='|';
  FView.UFComboBox.Items.DelimitedText:=UF_LIST;

  FView.TitleLabel.Caption:='Nova empresa';

  if not IsNew then
  begin
    FView.TitleLabel.Caption:='Editar empresa';
    FView.LegalNameEdit.Text:=FEnterprise.LegalName;
    FView.CNPJEdit.Text:=TEnterpriseUtil.FormatCNPJ(FEnterprise.CNPJ);
    FView.UFComboBox.ItemIndex:=FView.UFComboBox.Items.IndexOf(FEnterprise.UF);
    FView.CurrentLabel.Caption:='Certificado atual: ' + ACertificateText + ' Para mantê-lo, não escolha outro.';
  end;

  FView.ChooseButton.OnClick:=@OnChooseClick;
  FView.SaveButton.OnClick:=@OnSaveClick;
end;

end.
