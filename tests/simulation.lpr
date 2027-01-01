program simulation;

{$mode ObjFPC}{$H+}

uses
  Interfaces, LazUTF8, Classes, consoletestrunner, UNFeManifestFlowTest, UDataUpgradeTest;

{$R *.res}

var
  Application: TTestRunner;

begin
  Application:=TTestRunner.Create(Nil);
  Application.Initialize;
  Application.Run;
  Application.Free;
end.
