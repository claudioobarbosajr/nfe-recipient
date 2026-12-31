program cbmanifestonfe;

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
  UNFeManifestRules,
  UNFeManifestService,
  UFiscalRules,
  UEnterpriseRules,
  UCertificateService,
  USQLEnterpriseUtil,
  UEnterpriseView,
  UEnterpriseController,
  UEnterpriseEditView,
  UEnterpriseEditController,
  USecureSettings,
  USetupRules,
  USetupService,
  USetupView,
  USetupController,
  UPasswordView,
  UPasswordController,
  UQueryModeRules,
  UQueryModeService,
  UQueryModeView,
  UQueryModeController,
  USQLNFeManifestUtil;

{$R *.res}

function IsAlreadyRunning: Boolean;
begin
  CreateMutex(Nil, False, 'Global\ManifestoNFe');

  Result:=GetLastError in [ERROR_ALREADY_EXISTS, ERROR_ACCESS_DENIED];
end;

var
  Factory: IFirebirdFactory;
  Repository: IRepositoryProvider;
  Logger: ILogger;
  Session: TFiscalSession;

begin
  RequireDerivedFormResource:=True;
  Application.Title:='Manifestão de NFe''s';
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

      if IsAlreadyRunning then
      begin
        raise Exception.Create('Ele já está aberto neste computador.');
      end;
    end;

    if not TSetupController.Run(TSetupService.Create, Logger) then
    begin
      Exit;
    end;

    Session:=ReadFiscalSession;

    Factory:=TFirebirdFactory.Create(
      Logger,
      Session.DatabaseName
    );

    Repository:=TRepositoryProvider.Create(
      Factory
    );

    Application.CreateForm(TMainView, MainView);
    TMainController.Create(MainView, Repository, Logger, Session);
  except
    on E:Exception do
    begin
      Application.MessageBox(PChar('Não foi possível abrir o programa.' + LineEnding + LineEnding + E.Message),
        'Manifesto NFe', MB_ICONERROR);

      Exit;
    end;
  end;

  Application.Run;
end.

