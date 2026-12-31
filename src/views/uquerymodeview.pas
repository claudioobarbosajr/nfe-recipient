unit UQueryModeView;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ExtCtrls, StdCtrls;

type

  { TQueryModeView }

  TQueryModeView = class(TForm)
    CancelButton: TButton;
    CloseImage: TImage;
    ClosePanel: TPanel;
    CurrentLabel: TLabel;
    DisabledRadio: TRadioButton;
    HomologationRadio: TRadioButton;
    MenuPanel: TPanel;
    NoteLabel: TLabel;
    PasswordEdit: TEdit;
    PasswordLabel: TLabel;
    ProblemLabel: TLabel;
    ProductionRadio: TRadioButton;
    SaveButton: TButton;
    TitleLabel: TLabel;
    procedure CloseImageClick(Sender: TObject);
  private

  public

  end;

implementation

{$R *.lfm}

{ TQueryModeView }

procedure TQueryModeView.CloseImageClick(Sender: TObject);
begin
  Close;
end;

end.
