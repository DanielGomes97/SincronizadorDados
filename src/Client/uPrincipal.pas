unit uPrincipal;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, FMX.StdCtrls,
  FMX.Controls.Presentation, uVisualProgresso;

type
  TFrmPrincipal = class(TForm)
    Label1: TLabel;
    Button2: TButton;
    Button3: TButton;
    Button4: TButton;
    Button5: TButton;
    Button1: TButton;
    procedure Button3Click(Sender: TObject);
    procedure Button4Click(Sender: TObject);
    procedure Button5Click(Sender: TObject);
  private
    { Private declarations }
  public
    { Public declarations }
  end;

var
  FrmPrincipal: TFrmPrincipal;

implementation

uses uSincronizarDados;

{$R *.fmx}

procedure TFrmPrincipal.Button3Click(Sender: TObject);
var
  LSinc: TGerenciadorSincronismo;
begin
    LSinc := TGerenciadorSincronismo.Create;
    LSinc.SincronizarEstruturas(Self);
end;

procedure TFrmPrincipal.Button4Click(Sender: TObject);
var
  LSinc: TGerenciadorSincronismo;
begin
    LSinc := TGerenciadorSincronismo.Create;
    try
        Label1.Text := LSinc.RecuperarNomeProduto;
    finally
        LSinc.Free;
    end;
end;

procedure TFrmPrincipal.Button5Click(Sender: TObject);
var
  Sinc: TGerenciadorSincronismo;
begin
    Sinc := TGerenciadorSincronismo.Create;
    Sinc.DispararSincronismoInterface(Self);
end;

end.
