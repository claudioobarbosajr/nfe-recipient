program manifesttests;

{$mode ObjFPC}{$H+}

// Compilar: fpc -Fu..\src\services -Fu..\src\utils manifesttests.lpr
// Executar: manifesttests --all --format=plain

uses
  Classes, consoletestrunner, UNFeManifestRulesTest, UFiscalRulesTest, UEnterpriseRulesTest, USetupRulesTest, UQueryModeRulesTest;

var
  Application: TTestRunner;

begin
  Application:=TTestRunner.Create(nil);
  Application.Initialize;
  Application.Run;
  Application.Free;
end.
