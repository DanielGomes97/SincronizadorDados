program Client;

uses
  System.StartUpCopy,
  FMX.Forms,
  uPrincipal in 'uPrincipal.pas' {FrmPrincipal},
  uSincronizarDados in 'uSincronizarDados.pas',
  uVisualProgresso in 'uVisualProgresso.pas',
  ConnectionFactory in 'Infra\ConnectionFactory.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TFrmPrincipal, FrmPrincipal);
  Application.Run;
end.
