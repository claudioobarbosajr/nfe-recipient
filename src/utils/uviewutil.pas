unit UViewUtil;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms;

type

  { TViewUtil }

  TViewUtil = class
  private
    class procedure DrawBorder(Sender: TObject);
  public
    class procedure AdjustScreen(AForm: TForm);
    class procedure KeepInWorkArea(AForm: TForm);
    class procedure AddBorder(AForm: TForm);
  end;

implementation

uses
  Windows, MultiMon, CommCtrl, Graphics;

const
  WORK_AREA_SUBCLASS = 1;

  BORDER_WIDTH = 2;
  BORDER_COLOR = TColor($00E6D31F); // ciano da marca CB, RGB 31,211,230

function WorkAreaOf(AMonitor: HMONITOR; out ARect: TRect): Boolean;
var
  Info: TMonitorInfo;
begin
  Info:=Default(TMonitorInfo);
  Info.cbSize:=SizeOf(Info);

  Result:=GetMonitorInfo(AMonitor, @Info);

  ARect:=Info.rcWork;
end;

procedure FitWorkArea(AWindow: HWND; var APos: TWindowPos);
var
  Rect: TRect;
begin
  if (APos.flags and (SWP_NOMOVE or SWP_NOSIZE)) = (SWP_NOMOVE or SWP_NOSIZE) then
  begin
    Exit;
  end;

  GetWindowRect(AWindow, Rect);

  if (APos.flags and SWP_NOSIZE) = 0 then
  begin
    Rect.Right:=Rect.Left + APos.cx;
    Rect.Bottom:=Rect.Top + APos.cy;
  end;

  if (APos.flags and SWP_NOMOVE) = 0 then
  begin
    OffsetRect(Rect, APos.x - Rect.Left, APos.y - Rect.Top);
  end;

  // O Windows guarda a janela minimizada em -32000.
  if Rect.Left <= -32000 then
  begin
    Exit;
  end;

  if WorkAreaOf(MonitorFromRect(@Rect, MONITOR_DEFAULTTONEAREST), Rect) then
  begin
    APos.x:=Rect.Left;
    APos.y:=Rect.Top;
    APos.cx:=Rect.Right - Rect.Left;
    APos.cy:=Rect.Bottom - Rect.Top;
    APos.flags:=APos.flags and not (SWP_NOMOVE or SWP_NOSIZE);
  end;
end;

function WorkAreaProc(AWindow: HWND; AMessage: UINT; AWParam: WPARAM; ALParam: LPARAM;
  AIdSubclass: UINT_PTR; ARefData: DWORD_PTR): LRESULT; stdcall;
var
  Rect: TRect;
begin
  if AMessage = WM_NCDESTROY then
  begin
    RemoveWindowSubclass(AWindow, SUBCLASSPROC(@WorkAreaProc), AIdSubclass);
  end;

  Result:=DefSubclassProc(AWindow, AMessage, AWParam, ALParam);

  case AMessage of
    WM_WINDOWPOSCHANGING:
      FitWorkArea(AWindow, PWindowPos(ALParam)^);

    WM_DISPLAYCHANGE, WM_SETTINGCHANGE:
      if not IsIconic(AWindow) and GetWindowRect(AWindow, Rect) then
      begin
        SetWindowPos(AWindow, 0, Rect.Left, Rect.Top, Rect.Right - Rect.Left, Rect.Bottom - Rect.Top,
          SWP_NOZORDER or SWP_NOACTIVATE);
      end;
  end;
end;

{ TViewUtil }

class procedure TViewUtil.AdjustScreen(AForm: TForm);
var
  Rect: TRect;
begin
  if not IsIconic(AForm.Handle) and WorkAreaOf(MonitorFromWindow(AForm.Handle, MONITOR_DEFAULTTONEAREST), Rect) then
  begin
    AForm.BoundsRect:=Rect;
  end;
end;

class procedure TViewUtil.KeepInWorkArea(AForm: TForm);
begin
  SetWindowSubclass(AForm.Handle, @WorkAreaProc, WORK_AREA_SUBCLASS, 0);
end;

class procedure TViewUtil.AddBorder(AForm: TForm);
begin
  AForm.BorderWidth:=AForm.Scale96ToForm(BORDER_WIDTH);
  AForm.OnPaint:=@DrawBorder;
end;

class procedure TViewUtil.DrawBorder(Sender: TObject);
var
  Form: TForm;
  Rect: TRect;
begin
  Form:=TForm(Sender);
  Rect:=Form.ClientRect;

  Form.Canvas.Frame3D(Rect, BORDER_COLOR, BORDER_COLOR, Form.BorderWidth);
end;

end.
