unit UOverlayUtil;

{$mode ObjFPC}{$H+}

interface

uses
  Forms, UOverlayView, UOverlayController;

type
  { TOverlayManager }

  TOverlayUtil = class
  private
    FOverlayView: TOverlayView;
    FOverlayController: TOverlayController;
  public
    constructor Create(ATarget: TForm = Nil);
    destructor Destroy; override;
  end;

implementation

{ TOverlayManager }

constructor TOverlayUtil.Create(ATarget: TForm);
begin
  inherited Create;

  FOverlayView:=TOverlayView.Create(nil);
  FOverlayController:=TOverlayController.Create(FOverlayView, ATarget);
end;

destructor TOverlayUtil.Destroy;
begin
  FOverlayController.Free;
  FOverlayView.Free;

  inherited Destroy;
end;

end.
