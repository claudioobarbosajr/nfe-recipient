unit UMainView;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, BufDataset, DB, Forms, Controls, Graphics, Dialogs,
  StdCtrls, LCLType, ExtCtrls, DBGrids, Grids;

type

  { TMainView }

  TMainView = class(TForm)
    BackImage: TImage;
    ClientPanel: TPanel;
    CloseImage: TImage;
    ClosePanel: TPanel;
    MenuImage: TImage;
    MenuLabel: TLabel;
    MenuPanel: TPanel;
    NFeBufDatasetEVENT_STATUS: TStringField;
    NFeBufDatasetSITUATION: TStringField;
    NFeBufDatasetFULL_XML: TBlobField;
    NFeBufDatasetID: TLongintField;
    NFeBufDatasetISSUER: TStringField;
    NFeBufDatasetISSUE_DATE: TDateTimeField;
    NFeBufDatasetNFE_KEY: TStringField;
    NFeBufDatasetTOTAL_VALUE: TCurrencyField;
    NFeDataSource: TDataSource;
    NFeBufDataset: TBufDataset;
    NFeManifestImage: TImage;
    BackLabel: TLabel;
    NFeManifestLabel: TLabel;
    LeftPanel: TPanel;
    NFeDBGrid: TDBGrid;
    QuickAcessPanel: TPanel;
    RefeshLabe: TLabel;
    DownloadLabel: TLabel;
    RefreshImage: TImage;
    DownloadImage: TImage;
    SaveDialog: TSaveDialog;
    SeparatorPanel: TPanel;
    BackPanel: TPanel;
    NFeManifestPanel: TPanel;
    TitleLabel: TLabel;
    EnvironmentLabel: TLabel;
    EnterpriseComboBox: TComboBox;
    EnterprisePanel: TPanel;
    EnterpriseImage: TImage;
    EnterpriseLabel: TLabel;
    PasswordPanel: TPanel;
    PasswordImage: TImage;
    PasswordLabel: TLabel;
    QueryModePanel: TPanel;
    QueryModeImage: TImage;
    QueryModeLabel: TLabel;
    procedure BackImageClick(Sender: TObject);
    procedure BackLabelClick(Sender: TObject);
    procedure BackPanelClick(Sender: TObject);
    procedure NFeDBGridPrepareCanvas(sender: TObject; DataCol: Integer;
      Column: TColumn; AState: TGridDrawState);
    procedure NFeManifestImageClick(Sender: TObject);
    procedure NFeManifestLabelClick(Sender: TObject);
    procedure NFeManifestPanelClick(Sender: TObject);
    procedure NFeManifestPanelMouseEnter(Sender: TObject);
    procedure NFeManifestPanelMouseLeave(Sender: TObject);
    procedure EnterpriseImageClick(Sender: TObject);
    procedure EnterpriseLabelClick(Sender: TObject);
    procedure EnterprisePanelClick(Sender: TObject);
    procedure EnterprisePanelMouseEnter(Sender: TObject);
    procedure EnterprisePanelMouseLeave(Sender: TObject);
    procedure PasswordImageClick(Sender: TObject);
    procedure PasswordLabelClick(Sender: TObject);
    procedure PasswordPanelClick(Sender: TObject);
    procedure PasswordPanelMouseEnter(Sender: TObject);
    procedure PasswordPanelMouseLeave(Sender: TObject);
    procedure QueryModeImageClick(Sender: TObject);
    procedure QueryModeLabelClick(Sender: TObject);
    procedure QueryModePanelClick(Sender: TObject);
    procedure QueryModePanelMouseEnter(Sender: TObject);
    procedure QueryModePanelMouseLeave(Sender: TObject);
    procedure CloseImageClick(Sender: TObject);
    procedure BackPanelMouseEnter(Sender: TObject);
    procedure BackPanelMouseLeave(Sender: TObject);
    procedure MenuImageClick(Sender: TObject);
    procedure MenuLabelClick(Sender: TObject);
    procedure DownloadImageClick(Sender: TObject);
    procedure DownloadLabelClick(Sender: TObject);
    procedure RefeshLabeClick(Sender: TObject);
    procedure RefreshImageClick(Sender: TObject);
  private
    FOnMenuClick: TNotifyEvent;
    FOnBackClick: TNotifyEvent;
    FOnNFeManifestClick: TNotifyEvent;
    FOnEnterpriseClick: TNotifyEvent;
    FOnPasswordClick: TNotifyEvent;
    FOnQueryModeClick: TNotifyEvent;
    FOnRefreshClick: TNotifyEvent;
    FOnDownloadClick: TNotifyEvent;

  public
    property OnMenuClick: TNotifyEvent read FOnMenuClick write FOnMenuClick;
    property OnBackClick: TNotifyEvent read FOnBackClick write FOnBackClick;
    property OnNFeManifestClick: TNotifyEvent read FOnNFeManifestClick write FOnNFeManifestClick;
    property OnEnterpriseClick: TNotifyEvent read FOnEnterpriseClick write FOnEnterpriseClick;
    property OnPasswordClick: TNotifyEvent read FOnPasswordClick write FOnPasswordClick;
    property OnQueryModeClick: TNotifyEvent read FOnQueryModeClick write FOnQueryModeClick;
    property OnRefreshClick: TNotifyEvent read FOnRefreshClick write FOnRefreshClick;
    property OnDownloadClick: TNotifyEvent read FOnDownloadClick write FOnDownloadClick;

  end;

var
  MainView: TMainView;

implementation

{$R *.lfm}

{ TMainView }

procedure TMainView.MenuImageClick(Sender: TObject);
begin
  if Assigned(OnMenuClick) then
  begin
    OnMenuClick(Sender);
  end;
end;

procedure TMainView.MenuLabelClick(Sender: TObject);
begin
  if Assigned(OnMenuClick) then
  begin
    OnMenuClick(Sender);
  end;
end;

procedure TMainView.DownloadImageClick(Sender: TObject);
begin
  if Assigned(OnDownloadClick) then
  begin
    OnDownloadClick(Sender);
  end;
end;

procedure TMainView.DownloadLabelClick(Sender: TObject);
begin
  if Assigned(OnDownloadClick) then
  begin
    OnDownloadClick(Sender);
  end;
end;

procedure TMainView.RefeshLabeClick(Sender: TObject);
begin
  if Assigned(OnRefreshClick) then
  begin
    OnRefreshClick(Sender);
  end;
end;

procedure TMainView.RefreshImageClick(Sender: TObject);
begin
  if Assigned(OnRefreshClick) then
  begin
    OnRefreshClick(Sender);
  end;
end;

procedure TMainView.BackImageClick(Sender: TObject);
begin
  if Assigned(OnBackClick) then
  begin
    OnBackClick(Sender);
  end;
end;

procedure TMainView.BackLabelClick(Sender: TObject);
begin
  if Assigned(OnBackClick) then
  begin
    OnBackClick(Sender);
  end;
end;

procedure TMainView.BackPanelClick(Sender: TObject);
begin
  if Assigned(OnBackClick) then
  begin
    OnBackClick(Sender);
  end;
end;

procedure TMainView.NFeDBGridPrepareCanvas(sender: TObject; DataCol: Integer;
  Column: TColumn; AState: TGridDrawState);
var
  TextStyle: TTextStyle;
begin
  if gdSelected in AState then
  begin
    NFeDBGrid.Canvas.Brush.Color:=$00FAF6D2;
    NFeDBGrid.Canvas.Font.Color :=$002A2003;
  end;

  if (Column.Field = NFeBufDatasetEVENT_STATUS) and
    (NFeDBGrid.Canvas.TextWidth(NFeBufDatasetEVENT_STATUS.AsString) > Column.Width) then
  begin
    TextStyle:=NFeDBGrid.Canvas.TextStyle;
    TextStyle.Alignment:=taLeftJustify;
    TextStyle.EndEllipsis:=True;
    NFeDBGrid.Canvas.TextStyle:=TextStyle;
  end;

  if NFeBufDatasetSITUATION.AsString <> '' then
  begin
    NFeDBGrid.Canvas.Font.Color:=$002020C0;
    NFeDBGrid.Canvas.Font.Style:=[fsBold];
  end;
end;

procedure TMainView.NFeManifestImageClick(Sender: TObject);
begin
  if Assigned(OnNFeManifestClick) then
  begin
    OnNFeManifestClick(Sender);
  end;
end;

procedure TMainView.NFeManifestLabelClick(Sender: TObject);
begin
  if Assigned(OnNFeManifestClick) then
  begin
    OnNFeManifestClick(Sender);
  end;
end;

procedure TMainView.NFeManifestPanelClick(Sender: TObject);
begin
  if Assigned(OnNFeManifestClick) then
  begin
    OnNFeManifestClick(Sender);
  end;
end;

procedure TMainView.NFeManifestPanelMouseEnter(Sender: TObject);
begin
  NFeManifestPanel.Color:=$00E2E2E2;
end;

procedure TMainView.NFeManifestPanelMouseLeave(Sender: TObject);
begin
  NFeManifestPanel.Color:=$00F0F0F0;
end;

procedure TMainView.EnterpriseImageClick(Sender: TObject);
begin
  if Assigned(OnEnterpriseClick) then
  begin
    OnEnterpriseClick(Sender);
  end;
end;

procedure TMainView.EnterpriseLabelClick(Sender: TObject);
begin
  if Assigned(OnEnterpriseClick) then
  begin
    OnEnterpriseClick(Sender);
  end;
end;

procedure TMainView.EnterprisePanelClick(Sender: TObject);
begin
  if Assigned(OnEnterpriseClick) then
  begin
    OnEnterpriseClick(Sender);
  end;
end;

procedure TMainView.EnterprisePanelMouseEnter(Sender: TObject);
begin
  EnterprisePanel.Color:=$00E2E2E2;
end;

procedure TMainView.EnterprisePanelMouseLeave(Sender: TObject);
begin
  EnterprisePanel.Color:=$00F0F0F0;
end;

procedure TMainView.PasswordImageClick(Sender: TObject);
begin
  if Assigned(OnPasswordClick) then
  begin
    OnPasswordClick(Sender);
  end;
end;

procedure TMainView.PasswordLabelClick(Sender: TObject);
begin
  if Assigned(OnPasswordClick) then
  begin
    OnPasswordClick(Sender);
  end;
end;

procedure TMainView.PasswordPanelClick(Sender: TObject);
begin
  if Assigned(OnPasswordClick) then
  begin
    OnPasswordClick(Sender);
  end;
end;

procedure TMainView.PasswordPanelMouseEnter(Sender: TObject);
begin
  PasswordPanel.Color:=$00E2E2E2;
end;

procedure TMainView.PasswordPanelMouseLeave(Sender: TObject);
begin
  PasswordPanel.Color:=$00F0F0F0;
end;

procedure TMainView.QueryModeImageClick(Sender: TObject);
begin
  if Assigned(OnQueryModeClick) then
  begin
    OnQueryModeClick(Sender);
  end;
end;

procedure TMainView.QueryModeLabelClick(Sender: TObject);
begin
  if Assigned(OnQueryModeClick) then
  begin
    OnQueryModeClick(Sender);
  end;
end;

procedure TMainView.QueryModePanelClick(Sender: TObject);
begin
  if Assigned(OnQueryModeClick) then
  begin
    OnQueryModeClick(Sender);
  end;
end;

procedure TMainView.QueryModePanelMouseEnter(Sender: TObject);
begin
  QueryModePanel.Color:=$00E2E2E2;
end;

procedure TMainView.QueryModePanelMouseLeave(Sender: TObject);
begin
  QueryModePanel.Color:=$00F0F0F0;
end;

procedure TMainView.CloseImageClick(Sender: TObject);
begin
  Close;
end;

procedure TMainView.BackPanelMouseEnter(Sender: TObject);
begin
  BackPanel.Color:=$00E2E2E2;
end;

procedure TMainView.BackPanelMouseLeave(Sender: TObject);
begin
  BackPanel.Color:=$00F0F0F0;
end;


end.

