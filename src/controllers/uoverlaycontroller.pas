unit UOverlayController;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, UOverlayView;

type

  { TOverlayController }

  TOverlayController = class
  private
    FOverlayView: TOverlayView;
    FTarget: TForm;

    procedure OnShow(Sender: TObject);
  public
    constructor Create(AOverlayView: TOverlayView; ATarget: TForm);
    destructor Destroy; override;
  end;

implementation

uses
  UViewUtil;

{ TOverlayController }

procedure TOverlayController.OnShow(Sender: TObject);
begin
  if Assigned(FTarget) then
  begin
    FOverlayView.BoundsRect:=FTarget.BoundsRect;

    Exit;
  end;

  if Assigned(Application.MainForm) then
  begin
    FOverlayView.BoundsRect:=Application.MainForm.BoundsRect;
  end;

  TViewUtil.KeepInWorkArea(FOverlayView);
  TViewUtil.AdjustScreen(FOverlayView);
end;

constructor TOverlayController.Create(AOverlayView: TOverlayView; ATarget: TForm);
begin
  inherited Create;

  FOverlayView:=AOverlayView;
  FTarget:=ATarget;

  if Assigned(FTarget) then
  begin
    FOverlayView.OnActivate:=Nil;
    FOverlayView.WindowState:=wsNormal;
    FOverlayView.Position:=poDesigned;
    FOverlayView.BoundsRect:=FTarget.BoundsRect;
  end;

  FOverlayView.OnShow:=@OnShow;

  FOverlayView.Show;
end;

destructor TOverlayController.Destroy;
begin
  inherited Destroy;
end;

end.

