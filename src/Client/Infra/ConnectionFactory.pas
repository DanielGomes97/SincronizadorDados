unit ConnectionFactory;

interface
uses
  System.SysUtils,
  FireDAC.Comp.Client,
  FireDAC.Stan.Intf,
  System.IOUtils;

type
  TConnectionFactory = class
  private
      FConnection: TFDConnection;
      class var FInstance: TConnectionFactory;

      constructor Create;
      procedure SetupConnection;
      class function GetInstance: TConnectionFactory; static;

  public
      destructor Destroy; override;
      class property Instance: TConnectionFactory read GetInstance;
      class function IfThen(Condition: Boolean; IfTrue, IfFalse: Variant): Variant;
      function GetConnection: TFDConnection;
  end;

implementation
{ TConnectionFactory }

class function TConnectionFactory.IfThen(Condition: Boolean; IfTrue, IfFalse: Variant): Variant;
begin
    if Condition then
       Result := IfTrue
    else
       Result := IfFalse;
end;

constructor TConnectionFactory.Create;
begin
    inherited Create;
    FConnection := TFDConnection.Create(nil);
    FConnection.Connected := False;
    SetupConnection;
end;

destructor TConnectionFactory.Destroy;
begin
    if Assigned(FConnection) and FConnection.Connected then
       FConnection.Close;
    FreeAndNil(FConnection);
    inherited Destroy;
end;

class function TConnectionFactory.GetInstance: TConnectionFactory;
begin
    if not Assigned(FInstance) then
       FInstance := TConnectionFactory.Create;
    Result := FInstance;
end;

procedure TConnectionFactory.SetupConnection;
var
  LPathDB, LNameDB: String;
begin
    LNameDB := 'Sincronizar.sqlite3';
    FConnection.DriverName := 'SQLite';
    FConnection.Params.Clear;
    FConnection.Params.Values['DriverID'] := 'SQLite';
    FConnection.Params.Add('Pooling=False');
    FConnection.Params.Add('LockingMode=Normal');
    FConnection.LoginPrompt := False;
    {$IFDEF ANDROID}   LPathDB := TPath.Combine(TPath.GetDocumentsPath, LNameDB); {$ENDIF}
    {$IFDEF MSWINDOWS} LPathDB := 'C:\Users\Daniel\Desktop\SincronizarZIP\src\Client\DataBase\'+LNameDB; {$ENDIF}
    FConnection.Params.Values['Database'] := LPathDB;
end;

function TConnectionFactory.GetConnection: TFDConnection;
begin
    Result := FConnection;
    if not FConnection.Connected then
    begin
        try
            FConnection.Open;
        except on E:Exception do
            raise Exception.create('Falha ao conectar ao servidor: ' + E.Message);
        end;
    end;
end;

initialization
    TConnectionFactory.FInstance := nil;

finalization
    FreeAndNil(TConnectionFactory.FInstance);
end.
