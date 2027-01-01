program nferecipient;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  {$IFDEF HASAMIGA}
  athreads,
  {$ENDIF}
  Interfaces,
  Windows,
  SysUtils,
  LCLType,
  Forms,
  UMainView,
  UMainController,
  UDirectoryUtil,
  UStringUtil,
  UDateUtil,
  UClassMetadataUtil,
  UQueryParamMapper,
  USQLGeneratorUtil,
  UFirebirdConnectionService,
  UFirebirdTransactionService,
  UFirebirdQueryService,
  UFirebirdFactory,
  UIniFileService,
  UILogWriter,
  UTextFileService,
  ULogService,
  UIRepositoryProvider,
  UEnterpriseModel,
  UEnterpriseRepository,
  UViewUtil,
  ULoginController,
  ULoginView,
  UOverlayView,
  UOverlayController,
  UOverlayUtil,
  UMessageController,
  UMessageView,
  UNFeManifestModel,
  UNFeManifestRepository,
  UNFeManifestUtil,
  UNFeManifestService,
  UFiscalUtil,
  UEnterpriseUtil,
  UCertificateService,
  USQLEnterpriseUtil,
  UEnterpriseView,
  UEnterpriseController,
  UEnterpriseEditView,
  UEnterpriseEditController,
  USecureSettingsUtil,
  USetupUtil,
  UConfigFileUtil,
  UDataUpgradeUtil,
  UDataUpgradeService,
  USetupService,
  USetupView,
  USetupController,
  UPasswordView,
  UPasswordController,
  UQueryModeUtil,
  UQueryModeService,
  UQueryModeView,
  UQueryModeController,
  USQLNFeManifestUtil;

{$R *.res}

var
  Factory: IFirebirdFactory;
  Repository: IRepositoryProvider;
  Logger: ILogger;
  Session: TFiscalSession;
  DataUpgrade: TDataUpgradeService;
  SetupView: TSetupView;
  SetupController: TSetupController;
  MainController: TMainController;
  IsReady: Boolean;

begin
  RequireDerivedFormResource:=True;
  Application.Title:='Manifestação de NFe''s';
  Application.Scaled:=True;
  {$PUSH}{$WARN 5044 OFF}
  Application.MainFormOnTaskbar:=True;
  {$POP}
  Application.Initialize;

  try
    Logger:=TTextFileLogService.Create(
      TTextFileService.Create
    );

    if TDirectoryUtil.HasEmbeddedFirebird then
    begin
      SetEnvironmentVariable('FIREBIRD_LOCK', PChar(ExcludeTrailingPathDelimiter(TDirectoryUtil.GetDataPath)));

      CreateMutex(Nil, False, 'Global\NFeRecipient');

      if GetLastError in [ERROR_ALREADY_EXISTS, ERROR_ACCESS_DENIED] then
      begin
        raise Exception.Create('Ele já está aberto neste computador.');
      end;
    end;

    DataUpgrade:=TDataUpgradeService.Create(Logger);
    try
      DataUpgrade.Run;
    finally
      DataUpgrade.Free;
    end;

    SetupView:=TSetupView.Create(Nil);
    SetupController:=TSetupController.Create(SetupView, TSetupService.Create, Logger);
    try
      IsReady:=SetupController.Run;
    finally
      SetupController.Free;
      SetupView.Free;
    end;

    if not IsReady then
    begin
      Exit;
    end;

    Session:=TSecureSettingsUtil.ReadFiscalSession;

    Factory:=TFirebirdFactory.Create(
      Logger,
      Session.DatabaseName
    );

    Repository:=TRepositoryProvider.Create(
      Factory
    );

    Application.CreateForm(TMainView, MainView);
    MainController:=TMainController.Create(MainView, Repository, Logger, Session);
  except
    on E:Exception do
    begin
      Application.MessageBox(PChar('Não foi possível abrir o programa.' + LineEnding + LineEnding + E.Message),
        'Manifesto NFe', MB_ICONERROR);

      Exit;
    end;
  end;

  try
    Application.Run;
  finally
    MainController.Free;
  end;
end.

