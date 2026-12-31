unit UDateUtil;

{$mode ObjFPC}{$H+}

interface

uses
  Classes,
  SysUtils;

const
  DATE_FORMAT = 'yyyy-mm-dd';
  DATETIME_FORMAT = 'yyyy-mm-dd hh:nn:ss';
  LOG_FILE_DATETIME_FORMAT = 'yyyy-mm-dd_hh-nn-ss';

type

  { TDateUtil }

  TDateUtil = class
  public
    class function ToFormatDate(const ADate: TDateTime): String;
    class function ToFormatDateTime(const ADateTime: TDateTime): String;
    class function GenerateLogTimestamp: String;
  end;

implementation

{ TDateUtil }

class function TDateUtil.ToFormatDate(const ADate: TDateTime): String;
begin
  Result:=FormatDateTime(DATE_FORMAT, ADate);
end;

class function TDateUtil.ToFormatDateTime(const ADateTime: TDateTime): String;
begin
  Result:=FormatDateTime(DATETIME_FORMAT, ADateTime);
end;

class function TDateUtil.GenerateLogTimestamp: String;
begin
  Result:=FormatDateTime(LOG_FILE_DATETIME_FORMAT, Now);
end;

end.

