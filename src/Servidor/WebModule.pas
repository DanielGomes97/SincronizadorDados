unit WebModule;

interface

uses
  System.SysUtils, System.Classes, Web.HTTPApp,
  Winapi.ActiveX, System.JSON;

type
  TWebModule1 = class(TWebModule)
    procedure WebModule1DefaultHandlerAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
    procedure WebModule1ConsultarAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
    procedure WebModule1DownloadZipAction(Sender: TObject; Request: TWebRequest;
      Response: TWebResponse; var Handled: Boolean);
    procedure WebModule1DownloadLotAction(Sender: TObject; Request: TWebRequest;
      Response: TWebResponse; var Handled: Boolean);
    procedure WebModule1PingAction(Sender: TObject; Request: TWebRequest;
      Response: TWebResponse; var Handled: Boolean);
    procedure WebModule1SincronizarEstruturaAction(Sender: TObject;
      Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
  private
    { Private declarations }
  public
    { Public declarations }
  end;

var
  WebModuleClass: TComponentClass = TWebModule1;

implementation

uses USincronizador;

{%CLASSGROUP 'Vcl.Controls.TControl'}

{$R *.dfm}

procedure TWebModule1.WebModule1ConsultarAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
var
  LSinconizar: TSincronizarDados;
  LJSONArray: TJSONArray;
  //LNome: String;
begin
    CoInitialize(nil); // Inicializa COM para a Thread atual do ADO
    LSinconizar := TSincronizarDados.Create;
    LJSONArray := TJSONArray.Create;
    try
       try
          Response.ContentType := 'application/json';
          //Response.CharSet := 'UTF-8';
          LJSONArray := LSinconizar.SelecionarTodas;
          try
              Response.Content :=  LJSONArray.ToJSON;
              Response.StatusCode := 200;
          except
              Response.StatusCode := 500;
          end;
       except on E: Exception do
          begin
            Response.StatusCode := 500;
            Response.ContentType := 'application/json';
          end;
       end;
    finally
          LSinconizar.Free;
          LJSONArray.Free;
          CoUninitialize;
    end;
    Handled := True;
end;

procedure TWebModule1.WebModule1DefaultHandlerAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
begin

  Response.Content :=
    '<html>' +
    '<head><title>Web Server Application</title></head>' +
    '<body>Web Server Application</body>' +
    '</html>';
end;

procedure TWebModule1.WebModule1DownloadLotAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
var
  LSincronizar: TSincronizarDados;
  StreamResult: TStream;
  NomeTabelaDesejada: string;
  Pagina, Limite: Integer;
begin
  CoInitialize(nil); // Inicialização vital para controle de Threads com ADO
  LSincronizar := TSincronizarDados.Create;
  try
    // 1. Captura os parâmetros enviados pelo REST Client da URL
    NomeTabelaDesejada := Request.QueryFields.Values['tabela'];

    // Converte os parâmetros de texto para Inteiro com valores padrão (Default) caso venham vazios
    Pagina := StrToIntDef(Request.QueryFields.Values['pagina'], 1);
    Limite := StrToIntDef(Request.QueryFields.Values['limite'], 5000);

    // Validação de segurança básica
    if NomeTabelaDesejada = '' then
      raise Exception.Create('O parâmetro "tabela" é obrigatório.');


    // 3. Chama o método universal passando a paginação por lotes
    try
        StreamResult := LSincronizar.ExportarTabelasParaZipStream(NomeTabelaDesejada, Pagina, Limite);

        // 4. Configura os cabeçalhos HTTP para o cliente receber o arquivo binário .zip
        Response.ContentStream := StreamResult; // O Delphi gerencia e dá .Free nesse stream automaticamente
        Response.ContentType := 'application/x-zip-compressed';
        Response.CustomHeaders.Values['Content-Disposition'] :=
          Format('attachment; filename="%s_Lote_%d.zip"', [NomeTabelaDesejada, Pagina]);
        Response.StatusCode := 200;

    except
      on E: Exception do
      begin
          if E.Message.Contains('TABELA_VAZIA') then
          begin
              Response.StatusCode := 204;
              Response.ContentType := 'application/json';
              Response.Content    := '{"mensagem": "A tabela '+ NomeTabelaDesejada + ' nao possui registros para sincronizar."}';
          end
          else
          begin
              // Retorno de erro padronizado em JSON caso a tabela não exista ou o SQL falhe
              Response.StatusCode := 500;
              Response.ContentType := 'application/json';
              Response.Content := '{"erro_servidor": "' + E.Message.Replace('"', '\"') + '"}';
          end;
      end;
    end;

  finally
    LSincronizar.Free;
    CoUninitialize;
  end;

  Handled := True;
end;

procedure TWebModule1.WebModule1DownloadZipAction(Sender: TObject;Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
var
  LSincronizar: TSincronizarDados;
  StreamResult: TStream;
  NomeTabelaDesejada: string;
begin
    CoInitialize(nil);
    LSincronizar := TSincronizarDados.Create;
    try
        // Exemplo: Você pode definir fixo ou pegar dinamicamente da URL (ex: /download-zip?tabela=Produto)
        NomeTabelaDesejada := Request.QueryFields.Values['tabela'];
        if NomeTabelaDesejada = '' then
          NomeTabelaDesejada := 'Produto'; // Valor padrão caso não passem na URL

        // Garante que a conexão visual do WebModule está aberta
        //ADOConnection1.Connected := True;

        try
            // A mágica acontece aqui: A unit faz TODO o trabalho pesado e te devolve o stream pronto
            StreamResult := LSincronizar.ExportarTabelaParaZipStream(NomeTabelaDesejada);

            // Configura os cabeçalhos de download do arquivo .zip
            Response.ContentStream := StreamResult; // O WebModule vai dar .Free nesse stream automaticamente ao terminar o envio
            Response.ContentType := 'application/x-zip-compressed';
            Response.CustomHeaders.Values['Content-Disposition'] := 'attachment; filename="' + NomeTabelaDesejada + '.zip"';
            Response.StatusCode := 200;
        except
            on E: Exception do
            begin
                Response.StatusCode := 500;
                Response.ContentType := 'application/json';
                Response.Content := '{"erro_exportacao": "' + E.Message.Replace('"', '\"') + '"}';
            end;
        end;

    finally
      LSincronizar.Free;
      CoUninitialize;
    end;
    Handled := True;
end;


procedure TWebModule1.WebModule1PingAction(Sender: TObject;Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
var
  SincronizadorServidor: TSincronizarDados;
begin
    CoInitialize(nil);
    Response.ContentType := 'application/json; charset=UTF-8';

    if Request.Content.Trim = '' then
    begin
        Response.StatusCode := 400;
        Response.Content := '{"error": "Payload vazio"}';
        Exit;
    end;

    SincronizadorServidor := TSincronizarDados.Create;
    try
        try
            SincronizadorServidor.ProcessarEGravarLogsAparelho(Request.Content);

            Response.StatusCode := 201;
            Response.Content := '{"success": true, "message": "Logs salvos com sucesso"}';
        except
            on E: Exception do
            begin
                Response.StatusCode := 500;
                Response.Content := '{"error": "' + E.Message + '"}';
            end;
        end;
    finally
        SincronizadorServidor.Free;
        CoUninitialize;
    end;
    Handled := True;
end;

procedure TWebModule1.WebModule1SincronizarEstruturaAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
    ///sincronizar/estrutura
var
  Tabela: string;
  SincronizadorServidor: TSincronizarDados;
  JsonResult: TJSONObject;
begin
    Tabela := Request.QueryFields.Values['tabela'];

    if Tabela.Trim = '' then
    begin
        Response.StatusCode := 400;
        Response.Content := '{"error": "O parametro tabela e obrigatorio."}';
        Exit;
    end;

    // Chamada limpa delegando a responsabilidade para a Unit de serviço
    SincronizadorServidor := TSincronizarDados.Create;
    try
        JsonResult := SincronizadorServidor.ObterEstruturaTabela(Tabela);
        if JsonResult.Values['error'] <> nil then
        begin
            Response.StatusCode := 404;
            Response.Content := JsonResult.ToString;
            Exit;
        end;

        // Retorno de sucesso
        Response.ContentType := 'application/json; charset=utf-8';
        Response.StatusCode := 200;
        Response.Content := JsonResult.ToString;
    finally
        SincronizadorServidor.Free;
        JsonResult.Free;
    end;
end;

end.
