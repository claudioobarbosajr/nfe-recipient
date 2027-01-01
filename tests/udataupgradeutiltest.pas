unit UDataUpgradeUtilTest;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, UDataUpgradeUtil;

type

  { TDataUpgradeUtilTest }

  TDataUpgradeUtilTest = class(TTestCase)
  published
    procedure FiscalKeysAndValuesAreRenamed;
    procedure FiscalKeepsCommentsAndUnknownValues;
    procedure FiscalKeepsPfxOutsideTheOldFolder;
    procedure NewKeyWinsOverTheOldOne;
    procedure NewTextIsNotChanged;
    procedure OtherSectionsAreNotChanged;
    procedure ConnectionUsesTheNewDatabaseName;
    procedure ConnectionFixesTheNewKeyWithTheOldName;
    procedure ConnectionKeepsAnotherDatabase;
    procedure ConnectionKeepsTheFileThatWasNotRenamed;
    procedure OldCopiesOfSecretsAreIgnored;
  end;

implementation

const
  DATA = 'C:\Data\';

procedure TDataUpgradeUtilTest.FiscalKeysAndValuesAreRenamed;
begin
  AssertEquals('[Fiscal]'#13#10'Enabled=YES'#13#10'Environment=production'#13#10'UF=SP'#13#10'PfxFile=C:\Data\certificates\a.pfx'#13#10,
    TDataUpgradeUtil.UpgradeFiscalText('[Fiscal]'#13#10'Habilitado=SIM'#13#10'Ambiente=producao'#13#10'UF=SP'#13#10'ArquivoPFX=C:\Data\certificados\a.pfx'#13#10, DATA));
  AssertEquals('[Fiscal]'#10'Enabled=NO'#10'Environment=homologation',
    TDataUpgradeUtil.UpgradeFiscalText('[Fiscal]'#10' habilitado = nao'#10'AMBIENTE=Homologacao', DATA));
end;

procedure TDataUpgradeUtilTest.FiscalKeepsCommentsAndUnknownValues;
begin
  AssertEquals('; note'#13#10'[Fiscal]'#13#10';Habilitado=SIM'#13#10'Enabled=talvez'#13#10'TimeoutMS=1',
    TDataUpgradeUtil.UpgradeFiscalText('; note'#13#10'[Fiscal]'#13#10';Habilitado=SIM'#13#10'Habilitado=talvez'#13#10'TimeoutMS=1', DATA));
end;

procedure TDataUpgradeUtilTest.FiscalKeepsPfxOutsideTheOldFolder;
begin
  AssertEquals('[Fiscal]'#13#10'PfxFile=D:\certificados\a.pfx', TDataUpgradeUtil.UpgradeFiscalText('[Fiscal]'#13#10'ArquivoPFX=D:\certificados\a.pfx', DATA));
  AssertEquals('[Fiscal]'#13#10'PfxFile=', TDataUpgradeUtil.UpgradeFiscalText('[Fiscal]'#13#10'ArquivoPFX=', DATA));
end;

procedure TDataUpgradeUtilTest.NewKeyWinsOverTheOldOne;
begin
  AssertEquals('[Fiscal]'#13#10'Enabled=NO'#13#10, TDataUpgradeUtil.UpgradeFiscalText('[Fiscal]'#13#10'Habilitado=SIM'#13#10'Enabled=NO'#13#10, DATA));
end;

procedure TDataUpgradeUtilTest.NewTextIsNotChanged;
const
  TEXT = '[Fiscal]'#13#10'Enabled=YES'#13#10'Environment=production'#13#10'PfxFile=C:\a.pfx';
begin
  AssertEquals(TEXT, TDataUpgradeUtil.UpgradeFiscalText(TEXT, DATA));
  AssertEquals('', TDataUpgradeUtil.UpgradeFiscalText('', DATA));
end;

procedure TDataUpgradeUtilTest.OtherSectionsAreNotChanged;
begin
  AssertEquals('[Other]'#13#10'Habilitado=SIM', TDataUpgradeUtil.UpgradeFiscalText('[Other]'#13#10'Habilitado=SIM', DATA));
end;

procedure TDataUpgradeUtilTest.ConnectionUsesTheNewDatabaseName;
begin
  AssertEquals('[Config]'#13#10'DatabaseNameHomologation=homologation.fdb',
    TDataUpgradeUtil.UpgradeConnectionText('[Config]'#13#10'DatabaseNameHomologacao=homologacao.fdb', DATA, True));
  AssertEquals('[Config]'#13#10'DatabaseNameHomologation=homologation.fdb',
    TDataUpgradeUtil.UpgradeConnectionText('[Config]'#13#10'DatabaseNameHomologacao=C:\Data\homologacao.fdb', DATA, True));
end;

procedure TDataUpgradeUtilTest.ConnectionFixesTheNewKeyWithTheOldName;
begin
  AssertEquals('[Config]'#13#10'DatabaseNameHomologation=homologation.fdb'#13#10'HostName=',
    TDataUpgradeUtil.UpgradeConnectionText('[Config]'#13#10'DatabaseNameHomologation=homologacao.fdb'#13#10'HostName=', DATA, True));
  AssertEquals('[Config]'#13#10'DatabaseNameHomologation=homologation.fdb',
    TDataUpgradeUtil.UpgradeConnectionText('[Config]'#13#10'DatabaseNameHomologation=C:\Data\homologacao.fdb', DATA, True));
  AssertEquals('another folder', '[Config]'#13#10'DatabaseNameHomologation=D:\homologacao.fdb',
    TDataUpgradeUtil.UpgradeConnectionText('[Config]'#13#10'DatabaseNameHomologation=D:\homologacao.fdb', DATA, True));
  AssertEquals('file not renamed', '[Config]'#13#10'DatabaseNameHomologation=homologacao.fdb',
    TDataUpgradeUtil.UpgradeConnectionText('[Config]'#13#10'DatabaseNameHomologation=homologacao.fdb', DATA, False));
end;

procedure TDataUpgradeUtilTest.ConnectionKeepsAnotherDatabase;
begin
  AssertEquals('[Config]'#13#10'DatabaseNameHomologation=D:\homologacao.fdb',
    TDataUpgradeUtil.UpgradeConnectionText('[Config]'#13#10'DatabaseNameHomologacao=D:\homologacao.fdb', DATA, True));
end;

procedure TDataUpgradeUtilTest.ConnectionKeepsTheFileThatWasNotRenamed;
begin
  AssertEquals('[Config]'#13#10'DatabaseNameHomologation=homologacao.fdb',
    TDataUpgradeUtil.UpgradeConnectionText('[Config]'#13#10'DatabaseNameHomologacao=homologacao.fdb', DATA, False));
end;

procedure TDataUpgradeUtilTest.OldCopiesOfSecretsAreIgnored;
begin
  AssertTrue(TDataUpgradeUtil.IsSecretInUse('login.dpapi'));
  AssertTrue(TDataUpgradeUtil.IsSecretInUse('pfx-11222333000181.dpapi'));
  AssertFalse(TDataUpgradeUtil.IsSecretInUse('login-20261224-100000-000.anterior.dpapi'));
  AssertFalse(TDataUpgradeUtil.IsSecretInUse('login.dpapi.novo.dpapi'));
end;

initialization
  RegisterTest(TDataUpgradeUtilTest);

end.
