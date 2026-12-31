unit UEnterpriseView;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ExtCtrls, StdCtrls,
  Grids;

type

  { TEnterpriseView }

  TEnterpriseView = class(TForm)
    ActiveButton: TButton;
    CloseButton: TButton;
    CloseImage: TImage;
    ClosePanel: TPanel;
    EditButton: TButton;
    EnterpriseGrid: TStringGrid;
    MenuPanel: TPanel;
    NewButton: TButton;
    TitleLabel: TLabel;
    procedure CloseImageClick(Sender: TObject);
    procedure EnterpriseGridPrepareCanvas(Sender: TObject; ACol, ARow: Integer; AState: TGridDrawState);
  private
    FAlertRows: TStringList;

  public
    constructor Create(TheOwner: TComponent); override;
    destructor Destroy; override;

    property AlertRows: TStringList read FAlertRows;

  end;

const
  CERTIFICATE_COLUMN = 3;

implementation

{$R *.lfm}

{ TEnterpriseView }

constructor TEnterpriseView.Create(TheOwner: TComponent);
begin
  FAlertRows:=TStringList.Create;

  inherited Create(TheOwner);
end;

destructor TEnterpriseView.Destroy;
begin
  inherited Destroy;

  FAlertRows.Free;
end;

procedure TEnterpriseView.CloseImageClick(Sender: TObject);
begin
  Close;
end;

procedure TEnterpriseView.EnterpriseGridPrepareCanvas(Sender: TObject; ACol, ARow: Integer; AState: TGridDrawState);
begin
  if gdFixed in AState then
  begin
    Exit;
  end;

  if gdSelected in AState then
  begin
    EnterpriseGrid.Canvas.Brush.Color:=$00FAF6D2;
    EnterpriseGrid.Canvas.Font.Color :=$002A2003;
  end;

  if (ACol = CERTIFICATE_COLUMN) and (FAlertRows.IndexOf(IntToStr(ARow)) >= 0) then
  begin
    EnterpriseGrid.Canvas.Font.Color:=$002020C0;
    EnterpriseGrid.Canvas.Font.Style:=[fsBold];
  end;
end;

end.
