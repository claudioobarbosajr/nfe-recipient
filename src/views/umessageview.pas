unit UMessageView;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ExtCtrls, ShellCtrls,
  ComCtrls, StdCtrls, Buttons;

type

  { TMessageView }

  TMessageView = class(TForm)
    ErrorButton: TButton;
    YesButton: TButton;
    NoButton: TButton;
    QuestionCloseImage: TImage;
    QuestionClosePanel: TPanel;
    QuestionImage: TImage;
    QuestionLabel: TLabel;
    QuestionDetailLabel: TLabel;
    QuestionMenuPanel: TPanel;
    InformationButton: TButton;
    ErrorCloseImage: TImage;
    ErrorImage: TImage;
    InformationCloseImage: TImage;
    InformationImage: TImage;
    ErrorLabel: TLabel;
    InformationLabel: TLabel;
    ErrorPanel: TPanel;
    InformationPanel: TPanel;
    ErrorDetailLabel: TLabel;
    InformationDetailLabel: TLabel;
    ErrorMenuPanel: TPanel;
    InformationMenuPanel: TPanel;
    ErrorClosePanel: TPanel;
    InformationClosePanel: TPanel;
    QuestionPanel: TPanel;
    TabControl1: TTabControl;
    procedure ErrorCloseImageClick(Sender: TObject);
    procedure InformationCloseImageClick(Sender: TObject);
    procedure QuestionCloseImageClick(Sender: TObject);
  private

  public

  end;

var
  MessageView: TMessageView;

implementation

{$R *.lfm}

{ TMessageView }

procedure TMessageView.InformationCloseImageClick(Sender: TObject);
begin
  Close;
end;

procedure TMessageView.QuestionCloseImageClick(Sender: TObject);
begin
  Close;
end;

procedure TMessageView.ErrorCloseImageClick(Sender: TObject);
begin
  Close;
end;

end.

