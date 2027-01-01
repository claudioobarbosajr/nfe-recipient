unit UOverlayUtil;

{$mode ObjFPC}{$H+}

interface

uses
  Forms, UOverlayView, UOverlayController;

type
  { TOverlayUtil }

  TOverlayUtil = class
  private
    FOverlayView: TOverlayView;
    FOverlayController: TOverlayController;
  public
    constructor Create(ATarget: TForm = Nil);
    destructor Destroy; override;
  end;

implementation

{ TOverlayUtil }

constructor TOverlayUtil.Create(ATarget: TForm);
begin
  inherited Create;

  FOverlayView:=TOverlayView.Create(Nil);
  FOverlayController:=TOverlayController.Create(FOverlayView, ATarget);
end;

destructor TOverlayUtil.Destroy;
begin
  FOverlayController.Free;
  FOverlayView.Free;

  inherited Destroy;
end;

end.
