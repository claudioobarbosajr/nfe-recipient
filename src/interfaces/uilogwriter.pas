unit UILogWriter;

{$mode ObjFPC}{$H+}

interface

type
  ILogWriter = interface
    ['{D3A0B9F8-8E17-4E0A-B7A2-0F1E52A8C4A1}']

    procedure Write(const AFileName, AText: String);

  end;

implementation

end.

