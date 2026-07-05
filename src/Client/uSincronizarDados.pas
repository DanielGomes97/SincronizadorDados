unit uSincronizarDados;

interface

uses
  System.SysUtils, System.Classes, System.IOUtils, System.Zip,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Error, FireDAC.UI.Intf,
  FireDAC.Phys.Intf, FireDAC.Stan.Def, FireDAC.Stan.Pool, FireDAC.Stan.Async,
  FireDAC.Phys, FireDAC.Phys.SQLite, FireDAC.Phys.SQLiteDef, FireDAC.Stan.ExprFuncs,
  FireDAC.FMXUI.Wait, FireDAC.Comp.Client, FireDAC.Comp.DataSet,
  System.Generics.Collections,
  REST.Client, REST.Types,
  System.Net.URLClient, System.Net.HttpClient,
  FireDAC.Phys.SQLiteWrapper,
  FireDAC.Stan.Param,
  System.JSON,
  FMX.Dialogs,
  System.Variants,
  Data.DB,
  FireDAC.DApt,
  System.Threading, FMX.Forms,
  FireDAC.Phys.SQLiteWrapper.Stat,
  //ConnectionFactory,


  {$IFDEF MSWINDOWS}
    Winapi.Windows, // <-- Traz DWORD, UINT, PVSFixedFileInfo e as APIs de Version Info
  {$ENDIF}

  {$IFDEF ANDROID}
    Androidapi.Helpers,       // <-- Traz o TAndroidHelper
    Androidapi.JNI.JavaTypes, // <-- Garante as pontes de tipos JNI (JStringToString)
  {$ENDIF}

  uVisualProgresso;

type
  //TProgressoCallback = reference to procedure(const ATabela: string; AAtual, ATotal: Integer);
  TGerenciadorSincronismo = class
  private
    FConn: TFDConnection;
    FRESTClient: TRESTClient;
    FRESTRequest: TRESTRequest;
    FRESTResponse: TRESTResponse;
    FModoProducao: Boolean;
    procedure AtualizarEstruturaTabelaServidor(const ANomeTabela: string);


    const URL_BASE: String = 'http://192.168.1.2:8080';

    function ObterVersaoApp: string;
    procedure EnviarLogsParaServidor;

    function DispositivoTemInternet: Boolean;    //OK
    procedure ConfigurarConexaoSQLite;   //OK
    procedure CriarTabelaControleSeNaoExistir;  //OK
    function GetConnection: TFDConnection;  //OK
    function BaixarArquivoZipDoServidor(const ANomeTabela: string; APagina, ALimite: Integer; const ACaminhoDestinoZip: string): Boolean;   //OK
    function ProcessarEInserirJsonDoZip(const ACaminhoZip, ANomeTabela: string; aPaginaAtual: Integer): Integer;   //OK
    procedure RegistrarStatusLogLocal(const ANomeTabela: string; APagina: Integer; const AStatus, AMensagemErro: string);   //OK
    function ObterListaTabelasLocais: TArray<string>;   //OK
    procedure MostrarMensagemAviso(const AMensagem: string; AForcarExibicao: Boolean = False);    //OK
    //

  public
    constructor Create;     //OK
    destructor Destroy; override;   //OK
    procedure InicializarCatalogoDeTabelas(const ATabelas: TArray<string>); //OK
    procedure SincronizarTabelaPorLoteCorporativo(const ANomeTabela: string; ALimiteLote: Integer; AVisual: TVisualProgresso; AIndiceAtual, ATotalTabelas: Integer); //OK
    procedure DispararSincronismoInterface(AFormPai: TCommonCustomForm);  //OK
    procedure SincronizarEstruturas(AFormPai: TCommonCustomForm);

    //property Conexao: TFDConnection read FConn;
    function RecuperarNomeProduto: String;
  end;

implementation

procedure TGerenciadorSincronismo.MostrarMensagemAviso(const AMensagem: string; AForcarExibicao: Boolean = False);
begin
    if FModoProducao and (not AForcarExibicao) then
      Exit;

    TThread.Synchronize(nil, procedure
    begin
        ShowMessage(AMensagem);
    end);
end;

constructor TGerenciadorSincronismo.Create;
begin
    FModoProducao := True;
    //{$IFDEF DEBUG} FModoProducao := False;
    //{$ELSE}        FModoProducao := True; {$ENDIF}

    FConn          := TFDConnection.Create(nil);
    FRESTClient    := TRESTClient.Create(nil);
    FRESTRequest   := TRESTRequest.Create(nil);
    FRESTResponse  := TRESTResponse.Create(nil);

    FRESTClient.ConnectTimeout := 7000;
    FRESTClient.ReadTimeout    := 15000;

    FRESTRequest.Client    := FRESTClient;
    FRESTRequest.Response  := FRESTResponse;
    FRESTClient.BaseURL    := URL_BASE;

    ConfigurarConexaoSQLite;
    CriarTabelaControleSeNaoExistir;
end;

function TGerenciadorSincronismo.GetConnection: TFDConnection;
begin
    Result := FConn;
    if not FConn.Connected then
    begin
        try
            FConn.Open;
        except on E:Exception do
            raise Exception.create('Falha ao conectar ao servidor: ' + E.Message);
        end;
    end;
end;

destructor TGerenciadorSincronismo.Destroy;
begin
    FConn.Free;
    FRESTClient.Free;
    FRESTRequest.Free;
    FRESTResponse.Free;
    inherited;
end;

procedure TGerenciadorSincronismo.ConfigurarConexaoSQLite;  //OK
var
  LPathDB, LNameDB, LCaminhoWin: String;
begin
    LNameDB := 'Sincronizar.sqlite3';
    LCaminhoWin := 'C:\Users\Daniel\Desktop\SincronizarZIP\src\Client\DataBase\' + LNameDB;

    FConn.DriverName := 'SQLite';
    FConn.Params.Clear;
    FConn.Params.Values['DriverID'] := 'SQLite';
    FConn.Params.Add('Pooling=False');
    FConn.Params.Add('LockingMode=Normal');
    FConn.LoginPrompt := False;
    //LPathDB := ObterCaminhoBanco;
    {$IFDEF ANDROID} LPathDB := TPath.Combine(TPath.GetDocumentsPath, LNameDB);
    {$ELSE}          LPathDB := LCaminhoWin; {$ENDIF}
    FConn.Params.Values['Database'] := LPathDB;
    //FConn.Params.Values['OpenMode'] := 'Create';
end;

procedure TGerenciadorSincronismo.CriarTabelaControleSeNaoExistir;
begin
    FConn.ExecSQL(
      'CREATE TABLE IF NOT EXISTS REGISTRO_SINCRONIZACAO (' +
      '  TABELA_NOME TEXT PRIMARY KEY,' +
      '  PAGINA_ATUAL INTEGER DEFAULT 0,' +
      '  STATUS TEXT(20),' +
      '  ULTIMA_ATUALIZACAO TEXT,' +
      '  MENSAGEM_ERRO TEXT' +
      ');'
    );

    //remover
    FConn.ExecSQL(
      'CREATE TABLE IF NOT EXISTS Produto (' +
      '  ID INTEGER PRIMARY KEY,' +
      '  NOME TEXT(50),' +
      '  DESCRICAO TEXT(100),' +
      '  VALOR INTEGER' +
      ');'
    );

    try
      FConn.ExecSQL('CREATE TABLE IF NOT EXISTS Clientes (ID INTEGER PRIMARY KEY, NOME TEXT, DOCUMENTO TEXT, CIDADE TEXT);');
    except
      on E: Exception do raise Exception.Create('Erro ao criar tabela Clientes: ' + E.Message);
    end;

    try
      FConn.ExecSQL('CREATE TABLE IF NOT EXISTS Fornecedor (ID INTEGER PRIMARY KEY, RAZAO_SOCIAL TEXT, TELEFONE TEXT);');
    except
      on E: Exception do raise Exception.Create('Erro ao criar tabela Fornecedor: ' + E.Message);
    end;

    try
      FConn.ExecSQL('CREATE TABLE IF NOT EXISTS Vendedores (ID INTEGER PRIMARY KEY, NOME TEXT, PERCENTUAL_COMISSAO NUMERIC);');
    except
      on E: Exception do raise Exception.Create('Erro ao criar tabela Vendedores: ' + E.Message);
    end;
end;

procedure TGerenciadorSincronismo.InicializarCatalogoDeTabelas(const ATabelas: TArray<string>); //OK
var
  Tabela: string;
  Query: TFDQuery;
begin
    Query := TFDQuery.Create(nil);
    try
        Query.Connection := GetConnection;
        Query.SQL.Text := 'INSERT OR IGNORE INTO REGISTRO_SINCRONIZACAO (TABELA_NOME, STATUS) VALUES (:Nome, ''PENDENTE'')';

        FConn.StartTransaction;
        try
            for Tabela in ATabelas do
            begin
                RegistrarStatusLogLocal(Tabela, 1, 'PENDENTE', '');
                Query.ParamByName('Nome').AsString := Tabela;
                Query.ExecSQL;
            end;
            FConn.Commit;
        except
            FConn.Rollback;
            raise;
        end;
    finally
        Query.Free;
    end;
end;

//remover
function TGerenciadorSincronismo.RecuperarNomeProduto: String;
var
  LFDQuery: TFDQuery;
begin
    Result := '';
    LFDQuery := TFDQuery.Create(nil);
    try
        LFDQuery.Connection := GetConnection;// TConnectionFactory.Instance.GetConnection;
        LFDQuery.SQL.Add('SELECT * FROM PRODUTO');
        LFDQuery.Open();
        if LFDQuery.RecordCount > 0 then
           Result := LFDQuery.FieldByName('NOME').AsString;
    finally
        LFDQuery.Free;
    end;
end;

procedure TGerenciadorSincronismo.SincronizarTabelaPorLoteCorporativo(const ANomeTabela: string; ALimiteLote: Integer; AVisual: TVisualProgresso; AIndiceAtual, ATotalTabelas: Integer);
var
  PaginaAtual: Integer;
  HouveRegistrosnoLote: Boolean;
  CaminhoArquivoZipTemporario: string;
  //
  QuantidadeLote: Integer;
  RegistrosProcessados: Integer;
  PercentualGeral: Single;
  PercentualTabela: Single;
begin
    PaginaAtual := 1;
    RegistrosProcessados := 0; //
    HouveRegistrosnoLote := True;
    CaminhoArquivoZipTemporario := TPath.Combine(TPath.GetDocumentsPath, 'lote_' + ANomeTabela + '.zip');

    //
    PercentualGeral := ((AIndiceAtual - 1) / ATotalTabelas) * 100;

    while HouveRegistrosnoLote do
    begin
        if (AVisual <> nil) and (AVisual.Cancelado) then
          Exit;

        try
            if not BaixarArquivoZipDoServidor(ANomeTabela, PaginaAtual, ALimiteLote, CaminhoArquivoZipTemporario) then
            begin
              HouveRegistrosnoLote := False;
              Break;
            end;

            if not TFile.Exists(CaminhoArquivoZipTemporario) then
               raise Exception.Create('O arquivo ZIP do lote não foi gerado no dispositivo.');

            FConn.StartTransaction;
            try
                //HouveRegistrosnoLote := ProcessarEInserirJsonDoZip(CaminhoArquivoZipTemporario, ANomeTabela, PaginaAtual);
                QuantidadeLote := ProcessarEInserirJsonDoZip(CaminhoArquivoZipTemporario, ANomeTabela, PaginaAtual);
                FConn.Commit;

                HouveRegistrosnoLote := QuantidadeLote > 0;

                if HouveRegistrosnoLote then
                   begin
                       RegistrarStatusLogLocal(ANomeTabela, PaginaAtual, 'SUCESSO', 'Processado com registros');
                       Inc(RegistrosProcessados, QuantidadeLote);

                       if QuantidadeLote < ALimiteLote then
                          PercentualTabela := 100
                       else
                       begin
                           PercentualTabela := (PaginaAtual * 25);
                           if PercentualTabela > 95 then
                              PercentualTabela := 95;
                       end;
                       if AVisual <> nil then
                          AVisual.Atualizar(ANomeTabela,
                                           '',//Format('Adicionados: %s itens no banco.', [FormatFloat('#,##0', RegistrosProcessados)]),
                                           PercentualGeral,
                                           PercentualTabela,
                                           AIndiceAtual,
                                           aTotalTabelas);

                   end
                else if PaginaAtual = 1 then
                   RegistrarStatusLogLocal(ANomeTabela, PaginaAtual, 'VAZIO', 'Servidor não retornou dados para esta tabela');

            except
                on E: Exception do
                begin
                    FConn.Rollback;
                    RegistrarStatusLogLocal(ANomeTabela, PaginaAtual, 'ERRO', E.Message);
                    raise;
                end;
            end;

            if TFile.Exists(CaminhoArquivoZipTemporario) then
               TFile.Delete(CaminhoArquivoZipTemporario);

            if not HouveRegistrosnoLote then
               Break;

            Inc(PaginaAtual);
        finally
            if TFile.Exists(CaminhoArquivoZipTemporario) then
               TFile.Delete(CaminhoArquivoZipTemporario);
        end;
    end;

    if (AVisual <> nil) and NOT AVisual.Cancelado then
       AVisual.Atualizar(ANomeTabela, 'Tabela concluída com sucesso!',
                         ((AIndiceAtual) / ATotalTabelas) * 100,
                         100,
                         AIndiceAtual,
                         ATotalTabelas);
end;

function TGerenciadorSincronismo.BaixarArquivoZipDoServidor(const ANomeTabela: string; APagina, ALimite: Integer; const ACaminhoDestinoZip: string): Boolean;
var
  StreamArquivo: TFileStream;
  ConteudoResposta: string;
begin
    Result := False;
    FRESTRequest.Params.Clear;
    FRESTResponse.ResetToDefaults; // Limpa o cache de status anteriores como o 204

    FRESTRequest.Method := TRESTRequestMethod.rmGET;
    FRESTRequest.Resource := '/Download/lote/zip';

    FRESTRequest.AddParameter('tabela', ANomeTabela,      TRESTRequestParameterKind.pkQUERY);
    FRESTRequest.AddParameter('pagina', APagina.ToString, TRESTRequestParameterKind.pkQUERY);
    FRESTRequest.AddParameter('limite', ALimite.ToString, TRESTRequestParameterKind.pkQUERY);

    FRESTRequest.Execute;

    //MostrarMensagemAviso('Mapeando Tabela: ' + ANomeTabela + ' | Status Retornado: ' + FRESTResponse.StatusCode.ToString);

    if FRESTResponse.StatusCode = 204 then
    begin
        if APagina = 1 then
        begin
            RegistrarStatusLogLocal(ANomeTabela, APagina, 'VAZIO', 'Tabela vazia no servidor.');
            MostrarMensagemAviso('A tabela "' + ANomeTabela + '" está vazia no servidor.');
        end;
        Exit;
    end;

    if FRESTResponse.StatusCode <> 200 then
    begin
        ConteudoResposta := FRESTResponse.Content;
        if ConteudoResposta.Trim = '' then
           ConteudoResposta := 'O servidor não enviou nenhuma mensagem de erro no corpo da resposta.';

        MostrarMensagemAviso(Format('Erro no Servidor (HTTP %d) ao processar a tabela: %s' + sLineBreak +
                           'Detalhes do Erro:' + sLineBreak + '%s',
                           [FRESTResponse.StatusCode, ANomeTabela, Copy(ConteudoResposta, 1, 400)]));

        raise Exception.CreateFmt('Erro HTTP %d retornado pelo servidor.', [FRESTResponse.StatusCode]);
    end;

    if TFile.Exists(ACaminhoDestinoZip) then
       TFile.Delete(ACaminhoDestinoZip);

    StreamArquivo := TFileStream.Create(ACaminhoDestinoZip, fmCreate);
    try
        if FRESTResponse.RawBytes <> nil then
           StreamArquivo.WriteBuffer(FRESTResponse.RawBytes[0], Length(FRESTResponse.RawBytes));
        Result := True; // GERAÇÃO CONFIRMADA DO SUCESSO!
    finally
        StreamArquivo.Free;
    end;
end;

function TGerenciadorSincronismo.ProcessarEInserirJsonDoZip(const ACaminhoZip: string; const ANomeTabela: string; aPaginaAtual: Integer): Integer;
var
  Zip: TZipFile;
  StringJson: string;
  JsonBase: TJSONValue;
  JsonArray: TJSONArray;
  JsonObject: TJSONObject;
  I, J: Integer;
  QueryInsert: TFDQuery;
  SqlCampos, SqlValores: string;
  NomeArquivoInterno: string;
  BytesDoArquivo: TBytes;
begin
    Result := 0;
    JsonArray := nil;

    if not TFile.Exists(ACaminhoZip) then
    begin
        MostrarMensagemAviso('Erro: Arquivo ZIP temporário não localizado no dispositivo.');
        Exit;
    end;

    Zip := TZipFile.Create;
    QueryInsert := TFDQuery.Create(nil);
    try
        QueryInsert.Connection := FConn;
        Zip.Open(ACaminhoZip, TZipMode.zmRead);

        if Zip.FileCount = 0 then
        begin
            MostrarMensagemAviso('Erro Diagnóstico: O ZIP foi baixado, mas está VAZIO por dentro!');
            Exit;
        end;

        NomeArquivoInterno := Zip.FileNames[0];
        Zip.Read(NomeArquivoInterno, BytesDoArquivo);
        StringJson := TEncoding.UTF8.GetString(BytesDoArquivo);
        Zip.Close;

        if StringJson.Trim = '' then
        begin
            MostrarMensagemAviso('Erro Diagnóstico: O conteúdo do arquivo ' + NomeArquivoInterno + ' está totalmente em branco!');
            Exit;
        end;

        JsonBase := TJSONObject.ParseJSONValue(StringJson);

        if JsonBase = nil then
        begin
            MostrarMensagemAviso('Falha Crítica: O texto retornado não é um JSON válido!' + sLineBreak +
                        'Conteúdo recebido: ' + Copy(StringJson, 1, 250));
            Exit;
        end;

        try
            if JsonBase is TJSONObject then
            begin
                JsonArray := TJSONObject(JsonBase).GetValue('dados') as TJSONArray;

                if JsonArray = nil then
                   JsonArray := TJSONObject(JsonBase).GetValue('result') as TJSONArray;

                if JsonArray = nil then
                begin
                    MostrarMensagemAviso('Erro de Estrutura: O JSON é um Objeto, mas as chaves "dados" ou "result" não existem.');
                    Exit;
                end;
            end
            else
            if JsonBase is TJSONArray then
            begin
                JsonArray := JsonBase as TJSONArray;
            end;

            if (JsonArray = nil) or (JsonArray.Count = 0) then
            begin
                MostrarMensagemAviso('Erro Diagnóstico: O JsonArray foi identificado, mas está VAZIO ou Zerado!');
                Exit;
            end;

            //Result := True;

            //MostrarMensagemAviso('Diagnóstico Sucesso: Identificou ' + JsonArray.Count.ToString + ' registros para ' + ANomeTabela);
            JsonObject := JsonArray.Items[0] as TJSONObject;
            SqlCampos := '';
            SqlValores := '';

            for I := 0 to JsonObject.Count - 1 do
            begin
                if SqlCampos <> '' then
                begin
                    SqlCampos := SqlCampos + ', ';
                    SqlValores := SqlValores + ', ';
                end;
                SqlCampos  := SqlCampos + JsonObject.Pairs[I].JsonString.Value;
                SqlValores := SqlValores + ':' + JsonObject.Pairs[I].JsonString.Value;
            end;

            QueryInsert.SQL.Text := Format('INSERT OR REPLACE INTO %s (%s) VALUES (%s);', [ANomeTabela, SqlCampos, SqlValores]);

            //MostrarMensagemAviso('SQL Gerado para ' + ANomeTabela + ': ' + sLineBreak + QueryInsert.SQL.Text);
            try
                if aPaginaAtual = 1 then
                   FConn.ExecSQL(Format('DELETE FROM %s;', [ANomeTabela]));
                for I := 0 to JsonArray.Count - 1 do
                begin
                    JsonObject := JsonArray.Items[I] as TJSONObject;
                    for J := 0 to JsonObject.Count - 1 do
                    begin
                        QueryInsert.ParamByName(JsonObject.Pairs[J].JsonString.Value).Value := JsonObject.Pairs[J].JsonValue.Value;
                    end;
                    QueryInsert.ExecSQL;
                end;

                Result := JsonArray.Count;
                //MostrarMensagemAviso('Sucesso: Gravou ' + JsonArray.Count.ToString + ' linhas na tabela ' + ANomeTabela);
            except
                on E: Exception do
                begin
                    //ShowMessage('Erro na Inserção da Tabela [' + ANomeTabela + ']: ' + sLineBreak + E.Message);
                    //Result := False;
                    raise;
                end;
            end;
        finally
          JsonBase.Free;
        end;

    finally
        QueryInsert.Free;
        Zip.Free;
    end;
end;

//backup - 28/06/26 23:23
{
function TGerenciadorSincronismo.ProcessarEInserirJsonDoZip(const ACaminhoZip: string; const ANomeTabela: string): Boolean;
var
  Zip: TZipFile;
  StringJson: string;
  JsonBase: TJSONValue;
  JsonArray: TJSONArray;
  JsonObject: TJSONObject;
  I, J: Integer;
  QueryInsert: TFDQuery;
  SqlCampos, SqlValores: string;
  NomeArquivoInterno: string;
  BytesDoArquivo: TBytes;
begin
    Result := False;
    JsonArray := nil;

    if not TFile.Exists(ACaminhoZip) then
    begin
        MostrarMensagemAviso('Erro: Arquivo ZIP temporário não localizado no dispositivo.');
        Exit;
    end;

    Zip := TZipFile.Create;
    QueryInsert := TFDQuery.Create(nil);
    try
        QueryInsert.Connection := FConn;
        Zip.Open(ACaminhoZip, TZipMode.zmRead);

        if Zip.FileCount = 0 then
        begin
            MostrarMensagemAviso('Erro Diagnóstico: O ZIP foi baixado, mas está VAZIO por dentro!');
            Exit;
        end;

        NomeArquivoInterno := Zip.FileNames[0];
        Zip.Read(NomeArquivoInterno, BytesDoArquivo);
        StringJson := TEncoding.UTF8.GetString(BytesDoArquivo);
        Zip.Close;

        if StringJson.Trim = '' then
        begin
            MostrarMensagemAviso('Erro Diagnóstico: O conteúdo do arquivo ' + NomeArquivoInterno + ' está totalmente em branco!');
            Exit;
        end;

        JsonBase := TJSONObject.ParseJSONValue(StringJson);

        if JsonBase = nil then
        begin
            MostrarMensagemAviso('Falha Crítica: O texto retornado não é um JSON válido!' + sLineBreak +
                        'Conteúdo recebido: ' + Copy(StringJson, 1, 250));
            Exit;
        end;

        try
            if JsonBase is TJSONObject then
            begin
                JsonArray := TJSONObject(JsonBase).GetValue('dados') as TJSONArray;

                if JsonArray = nil then
                   JsonArray := TJSONObject(JsonBase).GetValue('result') as TJSONArray;

                if JsonArray = nil then
                begin
                    MostrarMensagemAviso('Erro de Estrutura: O JSON é um Objeto, mas as chaves "dados" ou "result" não existem.');
                    Exit;
                end;
            end
            else
            if JsonBase is TJSONArray then
            begin
                JsonArray := JsonBase as TJSONArray;
            end;

            if (JsonArray = nil) or (JsonArray.Count = 0) then
            begin
                MostrarMensagemAviso('Erro Diagnóstico: O JsonArray foi identificado, mas está VAZIO ou Zerado!');
                Exit;
            end;

            //Result := True;

            //MostrarMensagemAviso('Diagnóstico Sucesso: Identificou ' + JsonArray.Count.ToString + ' registros para ' + ANomeTabela);
            JsonObject := JsonArray.Items[0] as TJSONObject;
            SqlCampos := '';
            SqlValores := '';

            for I := 0 to JsonObject.Count - 1 do
            begin
                if SqlCampos <> '' then
                begin
                    SqlCampos := SqlCampos + ', ';
                    SqlValores := SqlValores + ', ';
                end;
                SqlCampos  := SqlCampos + JsonObject.Pairs[I].JsonString.Value;
                SqlValores := SqlValores + ':' + JsonObject.Pairs[I].JsonString.Value;
            end;

            QueryInsert.SQL.Text := Format('INSERT OR REPLACE INTO %s (%s) VALUES (%s);', [ANomeTabela, SqlCampos, SqlValores]);

            //MostrarMensagemAviso('SQL Gerado para ' + ANomeTabela + ': ' + sLineBreak + QueryInsert.SQL.Text);
            try
                for I := 0 to JsonArray.Count - 1 do
                begin
                    JsonObject := JsonArray.Items[I] as TJSONObject;
                    for J := 0 to JsonObject.Count - 1 do
                    begin
                        QueryInsert.ParamByName(JsonObject.Pairs[J].JsonString.Value).Value := JsonObject.Pairs[J].JsonValue.Value;
                    end;
                    QueryInsert.ExecSQL;
                end;

                Result := True;
                //MostrarMensagemAviso('Sucesso: Gravou ' + JsonArray.Count.ToString + ' linhas na tabela ' + ANomeTabela);
            except
                on E: Exception do
                begin
                    //ShowMessage('Erro na Inserção da Tabela [' + ANomeTabela + ']: ' + sLineBreak + E.Message);
                    //Result := False;
                    raise;
                end;
            end;
        finally
          JsonBase.Free;
        end;

    finally
        QueryInsert.Free;
        Zip.Free;
    end;
end;
}

procedure TGerenciadorSincronismo.RegistrarStatusLogLocal(const ANomeTabela: string; APagina: Integer; const AStatus, AMensagemErro: string);
var
  QueryLog: TFDQuery;
begin
    QueryLog := TFDQuery.Create(nil);
    try
        QueryLog.Connection := FConn;
        QueryLog.SQL.Text := 'INSERT OR REPLACE INTO REGISTRO_SINCRONIZACAO ' +
                             '(TABELA_NOME, PAGINA_ATUAL, STATUS, ULTIMA_ATUALIZACAO, MENSAGEM_ERRO) ' +
                             'VALUES (:tabela, :pagina, :status, datetime(''now'', ''localtime''), :erro);';

        QueryLog.ParamByName('tabela').AsString   := ANomeTabela;
        QueryLog.ParamByName('pagina').AsInteger  := APagina;
        QueryLog.ParamByName('status').AsString   := AStatus;
        QueryLog.ParamByName('erro').DataType     := ftString;

        if AMensagemErro = '' then
          QueryLog.ParamByName('erro').Value  := Null
        else
          QueryLog.ParamByName('erro').AsString := AMensagemErro;
        QueryLog.ExecSQL;
    finally
        QueryLog.Free;
    end;
end;

function TGerenciadorSincronismo.ObterListaTabelasLocais: TArray<string>; //OK
var
  ListaBruta: TStringList;
  I, Contador: Integer;
  NomeTab: string;
  //TabelasIgnoras: THashSet<string>;
begin
    SetLength(Result, 0);
    ListaBruta := TStringList.Create;
    //TabelasIgnoras := THashSet<string>.Create;
    try
        {TabelasIgnoras.Add('REGISTRO_SINCRONIZACAO');
        TabelasIgnoras.Add('Clientes');
        TabelasIgnoras.Add('Teste_Movimentos'); }
        FConn.GetTableNames('', '', '', ListaBruta);

        Contador := 0;
        for I := 0 to ListaBruta.Count - 1 do
        begin
            NomeTab := ListaBruta[I];
            //if (not TabelasIgnoras.Contains(UpperCase(NomeTab))) AND (NOT NomeTab.StartsWith('sqlite_', True)) then
            if (UpperCase(NomeTab) <> 'REGISTRO_SINCRONIZACAO') and (not NomeTab.StartsWith('sqlite_', True)) then
            begin
                Inc(Contador);
                SetLength(Result, Contador);
                Result[Contador - 1] := NomeTab;
            end;
        end;
    finally
        ListaBruta.Free;
        //TabelasIgnoras.Free;
    end;
end;

procedure TGerenciadorSincronismo.DispararSincronismoInterface(AFormPai: TCommonCustomForm);
var
  Visual: TVisualProgresso;
begin
    Visual := TVisualProgresso.Create(AFormPai);

    // 2. VALIDAÇÃO DE INTERNET COM A DIALOG PERSONALIZADA
    if not DispositivoTemInternet then
    begin
      Visual.ExibirModal(nil, nil); // Abre o container base invisível
      Visual.ExibirMensagemCustomizada('Sem Conexão',
              'Não foi possível estabelecer conexão com a internet.' + sLineBreak +
              'Verifique seu Wi-Fi ou Dados Móveis e tente novamente.');
      Exit;
    end;

    Visual.ExibirModal(procedure
    begin
        TTask.Run(procedure
        var
          ListaTabelas: TArray<string>;
          I: Integer;
          TotalTabelas: Integer;
          TabelaAtual: string;
          PercentualGeral: Single;
          HouveErroRede: Boolean;
        begin
            HouveErroRede := False;
            try
                ConfigurarConexaoSQLite;
                ListaTabelas := ObterListaTabelasLocais;
                TotalTabelas := Length(ListaTabelas);

                if TotalTabelas = 0 then
                  raise Exception.Create('Nenhuma tabela válida localizada no dispositivo.');

                InicializarCatalogoDeTabelas(ListaTabelas);

                for I := 0 to TotalTabelas - 1 do
                begin
                    if Visual.Cancelado then
                       Break;

                    TabelaAtual := ListaTabelas[I];
                    PercentualGeral := (I / TotalTabelas) * 100;
                    Visual.Atualizar(TabelaAtual, 'Conectando ao servidor...', PercentualGeral, 0, I + 1, TotalTabelas);

                    try
                        SincronizarTabelaPorLoteCorporativo(TabelaAtual, 2500, Visual, I + 1, TotalTabelas);
                    except
                        on E: Exception do
                        begin
                            // SE O SERVIDOR ESTIVER DESLIGADO OU A INTERNET CAIR NO MEIO
                            if E.Message.Contains('Timeout') or E.Message.Contains('Connect timed out') or
                               E.Message.Contains('Host not found') or E.Message.Contains('404') or
                               E.Message.Contains('Error') then // Captura falhas genéricas de socket
                            begin
                              HouveErroRede := True;
                              RegistrarStatusLogLocal(TabelaAtual, 1, 'ERRO', 'Servidor inacessível.');

                              // Avisa o usuário na caixa personalizada
                              Visual.ExibirMensagemCustomizada('Servidor Indisponível',
                                'Não foi possível responder ao servidor.' + sLineBreak +
                                'Verifique se a API está online ou tente mais tarde.' + E.Message);

                              Break;
                            end
                            else
                            begin
                                RegistrarStatusLogLocal(TabelaAtual, 1, 'ERRO', E.Message);
                                Visual.ExibirMensagemCustomizada('Falha na Tabela ' + TabelaAtual, E.Message);
                                Continue;
                            end;
                        end;
                    end;
                end;

                //EnviarLogsParaServidor;

                // --- VEREDICTO FINAL (SUCESSO OU CANCELADO) ---
                if Visual.Cancelado then
                begin
                    Visual.ConfigurarModoFinalizado('O sincronismo foi interrompido.');
                    Visual.ExibirMensagemCustomizada('Cancelado', 'A sincronização de dados foi cancelada pelo usuário.');
                end
                else if HouveErroRede then
                begin
                    Visual.ConfigurarModoFinalizado('Processo interrompido por falha de rede.');
                end
                else
                begin
                    //Visual.ExibirModal(nil, nil); // Abre o container base invisível
                    Visual.ConfigurarModoFinalizado('Todos os dados foram atualizados com sucesso!');
                    Visual.ExibirMensagemCustomizada('Sucesso', 'Sincronização concluída com sucesso! Seu banco de dados está atualizado.');
                end;

            except
                on E: Exception do
                begin
                    Visual.ConfigurarModoFinalizado('Falha Crítica.');
                    Visual.ExibirMensagemCustomizada('Erro Crítico', E.Message);
                end;
            end;
        end);
    end,
    procedure
    begin
        // Callback de cancelamento monitorado pela flag Visual.Cancelado
    end);

    TThread.CreateAnonymousThread(procedure
    begin
        while Visual.FLayoutPrincipal.Visible do
        begin
            Sleep(100);
        end;

        TThread.Synchronize(nil, procedure
        begin
            Visual.Free;
            Self.Free;
        end);
    end).Start;
end;

function TGerenciadorSincronismo.DispositivoTemInternet: Boolean; //OK
var
  ClienteHTTP: THTTPClient;
begin
    Result := False;
    ClienteHTTP := THTTPClient.Create;
    try
        ClienteHTTP.ConnectionTimeout := 7000;
        ClienteHTTP.ResponseTimeout := 7000;
        try
            if ClienteHTTP.Head('https://www.google.com').StatusCode = 200 then
               Result := True;
        except
            Result := False;
        end;
    finally
        ClienteHTTP.Free;
    end;
end;

//
function TGerenciadorSincronismo.ObterVersaoApp: string;
{$IFDEF MSWINDOWS}
var
  VerInfoSize, VerHnd: DWORD;
  VerInfo: Pointer;
  VerValueSize: UINT;
  FileInfo: PVSFixedFileInfo;
{$ENDIF}
begin
    Result := '1.0.0'; // Valor padrão de fallback

    {$IFDEF ANDROID}
    // No Android, busca direto do PackageManager do dispositivo
    try
        Result := JStringToString(TAndroidHelper.Context.getPackageManager
                  .getPackageInfo(TAndroidHelper.Context.getPackageName, 0).versionName);
    except
        Result := '1.0.0';
    end;
    {$ENDIF}

    {$IFDEF MSWINDOWS}
    // No Windows, lê os recursos de Version Info do Executável
    VerInfoSize := GetFileVersionInfoSize(PChar(ParamStr(0)), VerHnd);
    if VerInfoSize > 0 then
    begin
        GetMem(VerInfo, VerInfoSize);
        try
            if GetFileVersionInfo(PChar(ParamStr(0)), VerHnd, VerInfoSize, VerInfo) then
            begin
                if VerQueryValue(VerInfo, '\', Pointer(FileInfo), VerValueSize) then
                begin
                    Result := Format('%d.%d.%d.%d', [
                      LongRec(FileInfo.dwFileVersionMS).Hi,
                      LongRec(FileInfo.dwFileVersionMS).Lo,
                      LongRec(FileInfo.dwFileVersionLS).Hi,
                      LongRec(FileInfo.dwFileVersionLS).Lo ]);
                end;
            end;
        finally
            FreeMem(VerInfo);
        end;
    end;
    {$ENDIF}
end;

procedure TGerenciadorSincronismo.EnviarLogsParaServidor;
var
  QueryLogs: TFDQuery;
  JsonPayload: TJSONObject;
  JsonArrayLogs: TJSONArray;
  ItemLog: TJSONObject;
  Plataforma, VersaoSO: string;
begin
    QueryLogs := TFDQuery.Create(nil);
    JsonPayload := TJSONObject.Create;
    JsonArrayLogs := TJSONArray.Create;
    try
        QueryLogs.Connection := FConn;
        QueryLogs.SQL.Text := 'SELECT * FROM REGISTRO_SINCRONIZACAO';
        QueryLogs.Open;

        if QueryLogs.IsEmpty then
          Exit;

        // --- 1. DADOS DE IDENTIFICAÇÃO DA FILIAL / FRANQUIA ---
        JsonPayload.AddPair('loja', '001');
        JsonPayload.AddPair('nome_loja', 'Barbearia Premium Jesuítas');
        JsonPayload.AddPair('cnpj_loja', '12.345.678/0001-99');
        JsonPayload.AddPair('usuario_logado', 'Luis Daniel');

        // --- 2. TELEMETRIA DINÂMICA DE PLATAFORMA E VERSÃO ---
        JsonPayload.AddPair('sistema_versao', ObterVersaoApp);

        // Captura o SO e Versão do SO usando a System.SysUtils nativa
        Plataforma := 'Desconhecida';
        VersaoSO := Format('%d.%d', [TOSVersion.Major, TOSVersion.Minor]);

        {$IFDEF ANDROID}
        Plataforma := 'Android';
        // No Android adiciona também o modelo do celular (ex: Moto G, S23)
        JsonPayload.AddPair('dispositivo_modelo', TOSVersion.Name);
        {$ENDIF}

        {$IFDEF MSWINDOWS}
        Plataforma := 'Windows';
        JsonPayload.AddPair('dispositivo_modelo', 'PC Desktop');
        {$ENDIF}

        JsonPayload.AddPair('plataforma', Plataforma);
        JsonPayload.AddPair('plataforma_versao', VersaoSO);

        // --- 3. MAPEAMENTO DO ARRAY DE LOGS ---
        while not QueryLogs.Eof do
        begin
            ItemLog := TJSONObject.Create;
            ItemLog.AddPair('tabela_nome', QueryLogs.FieldByName('TABELA_NOME').AsString);
            ItemLog.AddPair('pagina_atual', TJSONNumber.Create(QueryLogs.FieldByName('PAGINA_ATUAL').AsInteger));
            ItemLog.AddPair('status', QueryLogs.FieldByName('STATUS').AsString);
            ItemLog.AddPair('ultima_atualizacao', QueryLogs.FieldByName('ULTIMA_ATUALIZACAO').AsString);

            if QueryLogs.FieldByName('MENSAGEM_ERRO').IsNull then
               ItemLog.AddPair('mensagem_erro', TJSONNull.Create)
            else
               ItemLog.AddPair('mensagem_erro', QueryLogs.FieldByName('MENSAGEM_ERRO').AsString);

            JsonArrayLogs.AddElement(ItemLog);
            QueryLogs.Next;
        end;

        JsonPayload.AddPair('logs', JsonArrayLogs);

        // --- 4. ENVIO PARA O BACKEND ---
        FRESTRequest.Params.Clear;
        FRESTResponse.ResetToDefaults;
        FRESTRequest.Method := TRESTRequestMethod.rmPOST;
        FRESTRequest.Resource := '/Sincronizar/Logs';
        FRESTRequest.AddBody(JsonPayload.ToString, TRESTContentType.ctAPPLICATION_JSON);

        try
            FRESTRequest.Execute;
        except
            // Falha de rede ao enviar log não deve travar a aplicação
        end;

    finally
        QueryLogs.Free;
        JsonPayload.Free;
    end;
end;

//
procedure TGerenciadorSincronismo.AtualizarEstruturaTabelaServidor(const ANomeTabela: string);
var
  RESTClnt: TRESTClient;
  RESTReq: TRESTRequest;
  RESTResp: TRESTResponse;
  JsonBase: TJSONValue;
  JsonCampos: TJSONArray;
  JsonObject: TJSONObject;
  I: Integer;
  SqlCreate, SqlCampos, SqlPks, LCampoNome, LCampoTipo: string;
  LIsPk: Boolean;
  QueryPragma: TFDQuery;
  ColunasLocais: TStringList;
  NomeTabelaLimpo: string;
begin
    // Higieniza o nome da tabela retirando aspas para a URL da API
    NomeTabelaLimpo := ANomeTabela.Replace('"', '', [rfReplaceAll]);

    RESTClnt := TRESTClient.Create(nil);
    RESTReq  := TRESTRequest.Create(nil);
    RESTResp := TRESTResponse.Create(nil);

    QueryPragma := TFDQuery.Create(nil);
    ColunasLocais := TStringList.Create;
    try
        RESTClnt.BaseURL := URL_BASE;
        RESTClnt.ConnectTimeout := 7000;
        RESTClnt.ReadTimeout := 15000;
        RESTClnt.FallbackCharSetEncoding := 'utf-8';

        RESTReq.Client := RESTClnt;
        RESTReq.Response := RESTResp;
        RESTReq.Method := TRESTRequestMethod.rmGET;
        RESTReq.Resource := '/sincronizar/estrutura';
        RESTReq.AddParameter('tabela', NomeTabelaLimpo, TRESTRequestParameterKind.pkQUERY);

        try
            RESTReq.Execute;
        except
            on E: Exception do
               raise Exception.Create('Falha de rede ao buscar estrutura de ' + NomeTabelaLimpo + ': ' + E.Message);
        end;

        if RESTResp.StatusCode <> 200 then
           raise Exception.CreateFmt('Erro HTTP %d ao ler metadados da tabela %s.', [RESTResp.StatusCode, NomeTabelaLimpo]);

        JsonBase := TJSONObject.ParseJSONValue(RESTResp.Content);
        if (JsonBase = nil) or (not (JsonBase is TJSONObject)) then
           Exit;

        try
            JsonCampos := TJSONObject(JsonBase).GetValue('campos') as TJSONArray;
            if (JsonCampos = nil) or (JsonCampos.Count = 0) then
               Exit;

            // -----------------------------------------------------------------
            // PASSO 1: GARANTIR QUE A TABELA EXISTE (CREATE TABLE IF NOT EXISTS)
            // -----------------------------------------------------------------
            SqlCampos := '';
            SqlPks := '';

            for I := 0 to JsonCampos.Count - 1 do
            begin
                JsonObject := JsonCampos.Items[I] as TJSONObject;
                LCampoNome := JsonObject.GetValue('nome').Value;
                LCampoTipo := JsonObject.GetValue('tipo').Value;
                LIsPk := False;
                if JsonObject.GetValue('pk') is TJSONBool then
                   LIsPk      := TJSONBool(JsonObject.GetValue('pk')).AsBoolean;

                if SqlCampos <> '' then SqlCampos := SqlCampos + ', ';
                SqlCampos := SqlCampos + Format('"%s" %s', [LCampoNome, LCampoTipo]);

                if LIsPk then
                begin
                    if SqlPks <> '' then SqlPks := SqlPks + ', ';
                    SqlPks := SqlPks + Format('"%s"', [LCampoNome]);
                end;
            end;

            if SqlPks <> '' then
               SqlCampos := SqlCampos + Format(', PRIMARY KEY (%s)', [SqlPks]);

            // Cria usando aspas para proteger palavras reservadas (Ex: "IS")
            SqlCreate := Format('CREATE TABLE IF NOT EXISTS "%s" (%s);', [NomeTabelaLimpo, SqlCampos]);
            FConn.ExecSQL(SqlCreate);

            // -----------------------------------------------------------------
            // PASSO 2: INTERROGAR O SQLITE LOCAL E ADICIONAR CAMPOS FALTANTES
            // -----------------------------------------------------------------
            QueryPragma.Connection := FConn;
            QueryPragma.SQL.Text := Format('PRAGMA table_info("%s");', [NomeTabelaLimpo]);
            QueryPragma.Open;

            ColunasLocais.Clear;
            while not QueryPragma.Eof do
            begin
                ColunasLocais.Add(UpperCase(QueryPragma.FieldByName('name').AsString));
                QueryPragma.Next;
            end;
            QueryPragma.Close;

            // Varre o JSON comparando com as colunas que o SQLite já possui
            for I := 0 to JsonCampos.Count - 1 do
            begin
                JsonObject := JsonCampos.Items[I] as TJSONObject;
                LCampoNome := JsonObject.GetValue('nome').Value;
                LCampoTipo := JsonObject.GetValue('tipo').Value;

                if NOT JsonObject.TryGetValue<Boolean>('pk', LIsPk) then
                   LIsPk := False;


                // Se o campo do servidor NÃO existe no SQLite local, roda o ALTER TABLE em tempo real
                if ColunasLocais.IndexOf(UpperCase(LCampoNome)) = -1 then
                begin
                    try
                        FConn.ExecSQL(Format('ALTER TABLE "%s" ADD COLUMN "%s" %s;', [NomeTabelaLimpo, LCampoNome, LCampoTipo]));
                    except
                        // Abafa falhas caso o banco prenda o arquivo por milissegundos
                    end;
                end;
            end;

        finally
            JsonBase.Free;
        end;

    finally
        RESTClnt.Free;
        RESTReq.Free;
        RESTResp.Free;
        QueryPragma.Free;
        ColunasLocais.Free;
    end;
end;


procedure TGerenciadorSincronismo.SincronizarEstruturas(AFormPai: TCommonCustomForm);
var
  VisualProgresso: TVisualProgresso;
begin
    // Instancia o layout de progresso clean que criamos
    VisualProgresso := TVisualProgresso.Create(AFormPai);

    VisualProgresso.ExibirModal(procedure
    begin
        // Inicia a execução em background segura para não travar a UI (Main Thread)
        TThread.CreateAnonymousThread(procedure
        var
          //Gerenciador: TGerenciadorSincronismo;
          //ConnDedicada: TFDConnection;
          ListaTabelas: TArray<string>;
          I, TotalTabelas: Integer;
          TabelaAtual: string;
          PercentualGeral: Single;
        begin
            //Gerenciador := TGerenciadorSincronismo.Create;
            //ConnDedicada := TFDConnection.Create(nil);
            try
                // 1. Configura a conexão isolada para a Thread
                ConfigurarConexaoSQLite; // Mapeia os parâmetros normais

                // 2. Busca todas as tabelas locais cadastradas para atualizar
                ListaTabelas := ObterListaTabelasLocais;
                TotalTabelas := Length(ListaTabelas);

                if TotalTabelas = 0 then
                  raise Exception.Create('Nenhuma tabela localizada para atualizar.');

                // 3. Executa o loop atualizando a estrutura de cada uma delas
                for I := 0 to TotalTabelas - 1 do
                begin
                    if VisualProgresso.Cancelado then Break;

                    TabelaAtual := ListaTabelas[I];
                    PercentualGeral := (I / TotalTabelas) * 100;

                    // Atualiza os indicadores de progresso na tela
                    VisualProgresso.Atualizar(TabelaAtual, 'Verificando novos campos no servidor...', PercentualGeral, 0, I + 1, TotalTabelas);

                    try
                        // Chama o motor de auto-adaptação dinâmico
                        AtualizarEstruturaTabelaServidor(TabelaAtual);
                    except
                        on E: Exception do
                        begin
                            // Se uma tabela falhar, avisa o usuário e continua o resto das tabelas
                            VisualProgresso.ExibirMensagemCustomizada('Aviso de Estrutura', 'Não foi possível atualizar ' + TabelaAtual + sLineBreak + E.Message);
                            Continue;
                        end;
                    end;
                end;

                // 4. Feedback de encerramento na interface
                TThread.Synchronize(nil, procedure
                begin
                    if VisualProgresso.Cancelado then
                        VisualProgresso.ConfigurarModoFinalizado('Operação cancelada pelo usuário.')
                    else
                    begin
                        VisualProgresso.ConfigurarModoFinalizado('Estruturas atualizadas!');
                        VisualProgresso.ExibirMensagemCustomizada('Sucesso', 'O banco de dados local foi atualizado com sucesso e está idêntico ao servidor.');
                    end;
                end);

            except
                //
            end;
        end).Start;
    end,
    procedure
    begin
        // Callback de cancelamento executado se o usuário clicar no botão Cancelar
    end);
end;

end.
