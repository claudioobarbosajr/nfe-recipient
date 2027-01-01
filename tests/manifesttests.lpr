program manifesttests;

{$mode ObjFPC}{$H+}

// Build: fpc -Fu..\src\services -Fu..\src\utils manifesttests.lpr
// Run: manifesttests --all --format=plain

uses
  Classes, consoletestrunner, UNFeManifestUtilTest, UFiscalUtilTest, UEnterpriseUtilTest, USetupUtilTest, UQueryModeUtilTest, UDataUpgradeUtilTest;

var
  Application: TTestRunner;

begin
  Application:=TTestRunner.Create(Nil);
  Application.Initialize;
  Application.Run;
  Application.Free;
end.
