unit UMessageController;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, UMessageView;

type
  TTypeMessage = (tmError, tmInformation, tmQuestion);

  TTypeMessages = set of TTypeMessage;

  { IMessageController }

  IMessageController = interface
    ['{0D740C83-B384-4DFC-AA1E-4A3613DCC006}']

    function UserShowMessage(const AMessage, ADetail: String; ATypeMessages: TTypeMessages): Boolean;

  end;

  { TMessageController }

  TMessageController = class(TInterfacedObject, IMessageController)
  private
    FMessageView: TMessageView;

    procedure OnShow(Sender: TObject);
  public
    constructor Create;
    destructor Destroy; override;

    function UserShowMessage(const AMessage, ADetail: String; ATypeMessages: TTypeMessages): Boolean;
  end;

implementation

uses
  UViewUtil;

{ TMessageController }

procedure TMessageController.OnShow(Sender: TObject);
begin
  if FMessageView.QuestionPanel.Visible then
  begin
    FMessageView.NoButton.SetFocus;
  end;
end;

constructor TMessageController.Create;
begin
  inherited Create;

  FMessageView:=TMessageView.Create(Nil);

  FMessageView.OnShow:=@OnShow;

  TViewUtil.AddBorder(FMessageView);
end;

destructor TMessageController.Destroy;
begin
  FMessageView.Free;

  inherited Destroy;

end;

function TMessageController.UserShowMessage(const AMessage, ADetail: String; ATypeMessages: TTypeMessages): Boolean;
begin
  Result:=False;

  FMessageView.InformationPanel.Visible:=False;
  FMessageView.ErrorPanel.Visible:=False;
  FMessageView.QuestionPanel.Visible:=False;

  if tmInformation in ATypeMessages then
  begin
    FMessageView.InformationPanel.Visible:=True;
    FMessageView.InformationLabel.Caption:=AMessage;
    FMessageView.InformationDetailLabel.Caption:=ADetail;
  end;

  if tmError in ATypeMessages then
  begin
    FMessageView.ErrorPanel.Visible:=True;
    FMessageView.ErrorLabel.Caption:=AMessage;
    FMessageView.ErrorDetailLabel.Caption:=ADetail;
  end;

  if tmQuestion in ATypeMessages then
  begin
    FMessageView.QuestionPanel.Visible:=True;
    FMessageView.QuestionLabel.Caption:=AMessage;
    FMessageView.QuestionDetailLabel.Caption:=ADetail;
  end;

  Result:=FMessageView.ShowModal=mrYes;
end;

end.

