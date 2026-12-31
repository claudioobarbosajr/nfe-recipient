unit UEnterpriseEditView;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ExtCtrls, StdCtrls;

type

  { TEnterpriseEditView }

  TEnterpriseEditView = class(TForm)
    CancelButton: TButton;
    CertificateEdit: TEdit;
    CertificateLabel: TLabel;
    ChooseButton: TButton;
    CloseImage: TImage;
    ClosePanel: TPanel;
    CNPJEdit: TEdit;
    CNPJLabel: TLabel;
    CurrentLabel: TLabel;
    LegalNameEdit: TEdit;
    LegalNameLabel: TLabel;
    MenuPanel: TPanel;
    OpenDialog: TOpenDialog;
    PasswordEdit: TEdit;
    PasswordLabel: TLabel;
    ProblemLabel: TLabel;
    SaveButton: TButton;
    TitleLabel: TLabel;
    UFComboBox: TComboBox;
    UFLabel: TLabel;
    procedure CloseImageClick(Sender: TObject);
  private

  public

  end;

implementation

{$R *.lfm}

{ TEnterpriseEditView }

procedure TEnterpriseEditView.CloseImageClick(Sender: TObject);
begin
  Close;
end;

end.
