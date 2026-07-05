program ServidorAPI;
{$APPTYPE GUI}

uses
  Vcl.Forms,
  Web.WebReq,
  IdHTTPWebBrokerBridge,
  Principal in 'Principal.pas' {FrmPrincipal},
  WebModule in 'WebModule.pas' {WebModule1: TWebModule},
  uSincronizador in 'uSincronizador.pas';

{$R *.res}

begin
  if WebRequestHandler <> nil then
    WebRequestHandler.WebModuleClass := WebModuleClass;
  Application.Initialize;
  Application.CreateForm(TFrmPrincipal, FrmPrincipal);
  Application.Run;
end.
