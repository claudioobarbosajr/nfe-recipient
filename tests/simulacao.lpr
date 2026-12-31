program simulacao;

{$mode ObjFPC}{$H+}

uses
  Interfaces, LazUTF8, Classes, consoletestrunner, UNFeManifestFlowTest;

{$R *.res}

var
  Application: TTestRunner;

begin
  Application:=TTestRunner.Create(nil);
  Application.Initialize;
  Application.Run;
  Application.Free;
end.
