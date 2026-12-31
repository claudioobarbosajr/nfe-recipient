unit UOverlayView;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs;

type

  { TOverlayView }

  TOverlayView = class(TForm)
    procedure FormActivate(Sender: TObject);
  private

  public

  end;

var
  OverlayView: TOverlayView;

implementation

{$R *.lfm}

{ TOverlayView }

procedure TOverlayView.FormActivate(Sender: TObject);
begin
  CLose;
end;

end.

