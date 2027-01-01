unit UFirebirdConnectionService;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, SQLDB, IBConnection, ULogService;

const
  IB_DEFAULT_PORT = 3050;

  EMBEDDED_USER = 'SYSDBA';

type
  IFirebirdConnectionService = interface
    ['{AFAD24A7-585C-4F3A-A387-B62A257166DC}']

    procedure Connect;
    procedure Disconnect;

    function Connection: TIBConnection;

  end;

  { TFirebirdConnectionService }

  TFirebirdConnectionService = class(TInterfacedObject, IFirebirdConnectionService)
  private
    FConnection: TIBConnection;
    FLogger: ILogger;
    FDatabaseName: String;

    procedure OnAfterConnect(Sender: TObject);
    procedure OnBeforeConnect(Sender: TObject);

    procedure LoadProperties;

  public
    constructor Create(ALogger: ILogger; const ADatabaseName: String);
    destructor Destroy; override;

    procedure Connect;
    procedure Disconnect;

    function Connection: TIBConnection;

  end;

implementation

uses
  UIniFileService, USecureSettingsUtil, USetupUtil, UDirectoryUtil;

{ TFirebirdConnectionService }

procedure TFirebirdConnectionService.Connect;
begin
  if FConnection.Connected then
  begin
    Exit;
  end;

  FConnection.Open;
end;

procedure TFirebirdConnectionService.Disconnect;
begin
  if not FConnection.Connected then
  begin
    Exit;
  end;

  FConnection.Close;
end;

function TFirebirdConnectionService.Connection: TIBConnection;
begin
  Result:=FConnection;
end;

procedure TFirebirdConnectionService.OnAfterConnect(Sender: TObject);
begin

end;

procedure TFirebirdConnectionService.OnBeforeConnect(Sender: TObject);
begin

end;

procedure TFirebirdConnectionService.LoadProperties;
var
  IniFileService: IIniFileService;
begin
  IniFileService:=TIniFileService.Create(
    'firebirdconnection.ini'
  );

  FConnection.CharSet:='WIN1252';

  FConnection.DatabaseName:=FDatabaseName;

  FConnection.HostName:=IniFileService.ReadString(
    'Config',
    'HostName',
    ''
  );

  FConnection.LoginPrompt:=False;
  FConnection.Dialect:=3;

  if TSetupUtil.IsEmbedded(FConnection.HostName, TDirectoryUtil.HasEmbeddedFirebird) then
  begin
    FConnection.UserName:=EMBEDDED_USER;
  end
  else
  begin
    FConnection.UserName:=TSecureSettingsUtil.ReadSecret('dbuser');
    FConnection.Password:=TSecureSettingsUtil.ReadSecret('dbpass');
  end;

  FConnection.Port:=IB_DEFAULT_PORT;
end;

constructor TFirebirdConnectionService.Create(ALogger: ILogger; const ADatabaseName: String);
begin
  inherited Create;

  FLogger:=ALogger;
  FDatabaseName:=ADatabaseName;

  FConnection:=TIBConnection.Create(Nil);

  FConnection.AfterConnect:=@OnAfterConnect;
  FConnection.BeforeConnect:=@OnBeforeConnect;

  LoadProperties;
end;

destructor TFirebirdConnectionService.Destroy;
begin
  try
    Disconnect;
  except
    on E:Exception do
    begin
      FLogger.Save(tlError, '[DISCONNECT] '+E.Message);
    end;
  end;

  FConnection.Free;

  inherited Destroy;
end;

end.
