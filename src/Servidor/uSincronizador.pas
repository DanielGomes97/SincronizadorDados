unit uSincronizador;

interface
uses
   System.SysUtils,
   System.Variants,
   System.Classes,
   Data.DB,
   Data.Win.ADODB,
   System.JSON,
   Dialogs,
   System.Zip;

type
   TSincronizarDados = class
     private
        function ObterConexao: TADOConnection;

     public
        constructor Create;
        destructor  Destroy;
        function SelecionarTodas: TJSONArray;
        // Função universal: aceita qualquer tabela e devolve um Stream com o ZIP
        function ExportarTabelaParaZipStream(const ANomeTabela: string): TStream;
        function ExportarTabelasParaZipStream(const ANomeTabela: string; APagina, ALimite: Integer): TStream;

        procedure ProcessarEGravarLogsAparelho(const AJsonRaw: string);
        function ObterEstruturaTabela(const ANomeTabela: string): TJSONObject;
   end;

implementation

{ TSincronizarDados }
constructor TSincronizarDados.Create;
begin

end;

destructor TSincronizarDados.Destroy;
begin

end;

function TSincronizarDados.ExportarTabelaParaZipStream(const ANomeTabela: string): TStream;
var
  Query: TADOQuery;
  ConteudoTexto: TStringList;
  LinhaCabecalho: string;
  LinhaDados: string;
  I: Integer;
  Zip: TZipFile;
  StreamTextoInput: TStringStream;
  StreamZipOutput: TMemoryStream;
begin
    // Criamos um MemoryStream para guardar o ZIP direto na memória RAM,
    // evitando a necessidade de criar arquivos físicos temporários no HD do servidor!
    StreamZipOutput := TMemoryStream.Create;
    ConteudoTexto := TStringList.Create;
    Query := TADOQuery.Create(nil);
    try
        Query.Connection := ObterConexao;// AConexao;
        // Query dinâmica e universal utilizando o nome da tabela passado por parâmetro
        Query.SQL.Text := 'SELECT * FROM ' + ANomeTabela;
        Query.Open;

        if not Query.IsEmpty then
        begin
            // --- 1. MONTAR O CABEÇALHO DINAMICAMENTE ---
            LinhaCabecalho := '';
            for I := 0 to Query.FieldCount - 1 do
            begin
                LinhaCabecalho := LinhaCabecalho + Query.Fields[I].FieldName + ';';
            end;
            // Remove o último ponto e vírgula sobrando
            if LinhaCabecalho <> '' then
               Delete(LinhaCabecalho, Length(LinhaCabecalho), 1);

            ConteudoTexto.Add(LinhaCabecalho);

            // --- 2. MONTAR AS LINHAS DE DADOS DINAMICAMENTE ---
            Query.First;
            while not Query.Eof do
            begin
                LinhaDados := '';
                for I := 0 to Query.FieldCount - 1 do
                begin
                    // O .AsString extrai o valor de qualquer tipo de dado (int, varchar, datetime) tratado como texto
                    LinhaDados := LinhaDados + Query.Fields[I].AsString + ';';
                end;

                if LinhaDados <> '' then
                   Delete(LinhaDados, Length(LinhaDados), 1);

                ConteudoTexto.Add(LinhaDados);
                Query.Next;
            end;
        end;

        // --- 3. COMPACTAR DIRETAMENTE EM MEMÓRIA ---
        // Convertemos a nossa StringList em um Stream de Texto usando UTF8 para manter acentuações corretas
        try
            StreamTextoInput := TStringStream.Create(ConteudoTexto.Text, TEncoding.UTF8);
            try
                Zip := TZipFile.Create;
                try
                    // Abre o MemoryStream de saída para escrita do ZIP
                    Zip.Open(StreamZipOutput, zmWrite);

                    // Adiciona o Stream de texto direto para dentro do zip (Sem criar arquivos no HD!)
                    // Parâmetros: (Stream com os dados, Nome que o arquivo terá dentro do .zip)
                    Zip.Add(StreamTextoInput, ANomeTabela + '.txt');

                    Zip.Close;
                finally
                    Zip.Free;
                end;
            finally
                StreamTextoInput.Free;
            end;
            // Reposiciona o ponteiro do Stream do Zip para o início, permitindo que o WebModule consiga lê-lo
            StreamZipOutput.Position := 0;
            // Devolve o Stream do Zip vivo
            Result := StreamZipOutput;
        except
            // Caso aconteça um erro no meio do processo, limpa o stream de saída para evitar vazamento
            StreamZipOutput.Free;
            raise;
        end;
    finally
        Query.Free;
        ConteudoTexto.Free;
    end;
end;

function TSincronizarDados.ObterConexao: TADOConnection;
var
  LADOConexao: TADOConnection;
begin
    LADOConexao := TADOConnection.Create(nil);
    try
        LADOConexao.LoginPrompt := False;
        LADOConexao.ConnectionString := 'Provider=MSOLEDBSQL;' +
                                        'Persist Security Info=False;' +
                                        'Initial Catalog=VG;' +
                                        'Data Source=DANIEL-PC;' +
                                        'User ID=sa;' +
                                        'Password=66662182;' +
                                        'Use Procedure for Prepare=1;' +
                                        'Auto Translate=True;' +
                                        'Packet Size=4096;' +
                                        'Workstation ID=DANIEL-PC' +
                                        'Use Encryption for Data=False;' +
                                        'Tag with column collation when possible=False;' +
                                        'MARS Connection=True;' +
                                        'DataTypeCompatibility=0;' +
                                        'TrustServerCertificate=True;' +
                                        'Application Intent=READWRITE;';

        LADOConexao.Connected := True;
        Result := LADOConexao;
    except
    on E: Exception do
    begin
        ShowMessage(E.Message);
        LADOConexao.Free;
        raise;
    end;
    end;
end;


function TSincronizarDados.SelecionarTodas: TJSONArray;
var
  LFQuery: TADOQuery;
  LProdutos: TJSONArray;
  LProduto : TJSONObject;
begin
    LProdutos := TJSONArray.Create;
    LFQuery := TADOQuery.Create(nil);
    try
        LFQuery.Connection := ObterConexao;
        LFQuery.SQL.Add('SELECT * FROM PRODUTO');
        LFQuery.Open;
        LFQuery.First;
        while NOT LFQuery.EOF do
        begin
            LProduto := TJSONObject.Create;
            LProduto.AddPair('ID', TJSONNumber.Create(LFQuery.FieldByName('ID').AsInteger));
            LProduto.AddPair('NOME', LFQuery.FieldByName('NOME').AsString);
            LProduto.AddPair('DESCRICAO', LFQuery.FieldByName('DESCRICAO').AsString);
            LProduto.AddPair('VALOR', TJSONNumber.Create(LFQuery.FieldByName('VALOR').AsInteger));

            LProdutos.AddElement(LProduto);
            LFQuery.Next;
        end;
        Result := LProdutos;
    finally
        LFQuery.Free;
    end;
end;

function TSincronizarDados.ExportarTabelasParaZipStream(const ANomeTabela: string; APagina, ALimite: Integer): TStream;
var
  Query: TADOQuery;
  JsonArray: TJSONArray;
  JsonObject: TJSONObject;
  I, OffsetValue: Integer;
  Zip: TZipFile;
  StreamTextoInput: TStringStream;
  StreamZipOutput: TMemoryStream;
begin
  StreamZipOutput := TMemoryStream.Create;
  Query := TADOQuery.Create(nil);
  JsonArray := TJSONArray.Create; // Container que guardará a lista de registros

  try
    Query.Connection := ObterConexao;

    // Se APagina e ALimite forem maiores que zero, aplica paginação nativa do SQL Server
    if (APagina > 0) and (ALimite > 0) then
    begin
      OffsetValue := (APagina - 1) * ALimite;
      Query.SQL.Text := Format('SELECT * FROM %s ORDER BY (SELECT NULL) OFFSET %d ROWS FETCH NEXT %d ROWS ONLY',
        [ANomeTabela, OffsetValue, ALimite]);
    end
    else
    begin
      // Carga total (caso não passem parâmetros de lote)
      Query.SQL.Text := 'SELECT * FROM ' + ANomeTabela;
    end;

    Query.Open;

    if Query.IsEmpty then
    begin
        raise EListError.Create('TABELA_VAZIA');
    end;

    Query.First;
    while not Query.Eof do
    begin
      JsonObject := TJSONObject.Create;

      // Loop pelos campos gerando chaves e valores para o objeto JSON
      for I := 0 to Query.FieldCount - 1 do
      begin
        JsonObject.AddPair(Query.Fields[I].FieldName, Query.Fields[I].AsString);
      end;

      JsonArray.AddElement(JsonObject);
      Query.Next;
    end;

    // --- COMPACTAÇÃO EM MEMÓRIA RAM ---
    try
      // Convertemos o JsonArray gerado em String UTF8 legítima
      StreamTextoInput := TStringStream.Create(JsonArray.ToJSON, TEncoding.UTF8);
      try
        Zip := TZipFile.Create;
        try
          Zip.Open(StreamZipOutput, zmWrite);

          // Mudamos a extensão de .txt para .json para bater com a leitura do cliente
          Zip.Add(StreamTextoInput, ANomeTabela + '.json');

          Zip.Close;
        finally
          Zip.Free;
        end;
      finally
        StreamTextoInput.Free;
      end;

      StreamZipOutput.Position := 0;
      Result := StreamZipOutput;
    except
      StreamZipOutput.Free;
      raise;
    end;
  finally
    Query.Free;
    JsonArray.Free; // Ao destruir o Array base, ele limpa todos os objetos filhos da memória
  end;
end;

procedure TSincronizarDados.ProcessarEGravarLogsAparelho(const AJsonRaw: string);
var
  JsonBase: TJSONObject;
  JsonArrayLogs: TJSONArray;
  ItemLog: TJSONObject;
  I: Integer;
  QueryInsert: TADOQuery;

  // Dados do cabeçalho
  Loja, NomeLoja, CnpjLoja, Usuario, VersaoApp, Plataforma, Modelo: string;
begin
  JsonBase := TJSONObject.ParseJSONValue(AJsonRaw) as TJSONObject;
  if not Assigned(JsonBase) then
    raise Exception.Create('JSON inválido ou corrompido recebido no servidor.');

  QueryInsert := TADOQuery.Create(nil);
  try
    // Vincula à sua conexão ADO do servidor (TADOConnection)
    QueryInsert.Connection := ObterConexao;

    // Extrai o cabeçalho do JSON
    Loja       := JsonBase.GetValue<string>('loja', '');
    NomeLoja   := JsonBase.GetValue<string>('nome_loja', '');
    CnpjLoja   := JsonBase.GetValue<string>('cnpj_loja', '');
    Usuario    := JsonBase.GetValue<string>('usuario_logado', '');
    VersaoApp  := JsonBase.GetValue<string>('sistema_versao', '');
    Plataforma := JsonBase.GetValue<string>('plataforma', '');
    Modelo     := JsonBase.GetValue<string>('dispositivo_modelo', 'N/A');

    JsonArrayLogs := JsonBase.GetValue<TJSONArray>('logs');

    if Assigned(JsonArrayLogs) and (JsonArrayLogs.Count > 0) then
    begin
      // O código ganha uma legibilidade excelente quebrando as linhas
      QueryInsert.SQL.Text :=     'INSERT INTO LOGS_SINCRONIZACAO_CENTRAL ( ' +
        '  LOJA_COD, LOJA_NOME, CNPJ, USUARIO, VERSAO_APP, PLATAFORMA, ' +
        '  MODELO_DISPOSITIVO, TABELA_NOME, PAGINA, STATUS, DATA_HORA, MENSAGEM_ERRO ' +
        ') VALUES ( ' +
        '  :loja, :nome_loja, :cnpj, :user, :versao, :plat, ' +
        '  :modelo, :tabela, :pag, :status, :data_hora, :erro ' +
        ')';

      // Varre a lista de tabelas inserindo no SQL Server
      for I := 0 to JsonArrayLogs.Count - 1 do
      begin
        ItemLog := JsonArrayLogs.Items[I] as TJSONObject;

        // No TADOQuery usamos Parameters.ParamByName
        QueryInsert.Parameters.ParamByName('loja').Value      := Loja;
        QueryInsert.Parameters.ParamByName('nome_loja').Value := NomeLoja;
        QueryInsert.Parameters.ParamByName('cnpj').Value      := CnpjLoja;
        QueryInsert.Parameters.ParamByName('user').Value      := Usuario;
        QueryInsert.Parameters.ParamByName('versao').Value    := VersaoApp;
        QueryInsert.Parameters.ParamByName('plat').Value      := Plataforma;
        QueryInsert.Parameters.ParamByName('modelo').Value    := Modelo;

        QueryInsert.Parameters.ParamByName('tabela').Value    := ItemLog.GetValue<string>('tabela_nome', '');
        QueryInsert.Parameters.ParamByName('pag').Value       := ItemLog.GetValue<Integer>('pagina_atual', 0);
        QueryInsert.Parameters.ParamByName('status').Value    := ItemLog.GetValue<string>('status', '');
        QueryInsert.Parameters.ParamByName('data_hora').Value := ItemLog.GetValue<string>('ultima_atualizacao', '');

        // Tratamento correto de campos nulos para o SQL Server via ADO
        if ItemLog.Values['mensagem_erro'] is TJSONNull then
          QueryInsert.Parameters.ParamByName('erro').Value := Null
        else
          QueryInsert.Parameters.ParamByName('erro').Value := ItemLog.GetValue<string>('mensagem_erro', '');

        QueryInsert.ExecSQL;
      end;
    end;

  finally
    QueryInsert.Free;
    JsonBase.Free;
  end;
end;

function TSincronizarDados.ObterEstruturaTabela(const ANomeTabela: string): TJSONObject;
var
  QueryMeta: TADOQuery;
  QueryPK: TADOQuery;
  JsonCampos: TJSONArray;
  JsonItem: TJSONObject;
  TipoNativo: string;
  TipoSQLite: string;
begin
    Result := TJSONObject.Create;
    JsonCampos := TJSONArray.Create;

    QueryMeta := TADOQuery.Create(nil);
    QueryPK   := TADOQuery.Create(nil);
    try
        QueryMeta.Connection := ObterConexao; //AConnSQLServer;
        QueryPK.Connection   := ObterConexao; //AConnSQLServer;

        // 1. Busca colunas e tipos do SQL Server
        QueryMeta.SQL.Text :=
          'SELECT COLUMN_NAME, LOWER(DATA_TYPE) as DATA_TYPE ' +
          'FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = :Tab';
        QueryMeta.Parameters.ParamByName('Tab').Value := ANomeTabela;
        QueryMeta.Open;

        if QueryMeta.IsEmpty then
        begin
            Result.AddPair('error', Format('Tabela %s nao localizada.', [ANomeTabela]));
            Exit;
        end;

        // 2. Busca quais colunas são PK no SQL Server
        QueryPK.SQL.Text :=
          'SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.KEY_COLUMN_USAGE ' +
          'WHERE OBJECT_PROPERTY(OBJECT_ID(CONSTRAINT_SCHEMA + ''.'' + CONSTRAINT_NAME), ''IsPrimaryKey'') = 1 ' +
          'AND TABLE_NAME = :Tab';
        QueryPK.Parameters.ParamByName('Tab').Value := ANomeTabela;
        QueryPK.Open;

        // 3. Loop de conversão de tipos (SQL Server -> SQLite)
        while not QueryMeta.Eof do
        begin
            TipoNativo := QueryMeta.FieldByName('DATA_TYPE').AsString;
            TipoSQLite := 'TEXT'; // Fallback padrão seguro

            if (TipoNativo = 'int') or (TipoNativo = 'bigint') or
               (TipoNativo = 'smallint') or (TipoNativo = 'tinyint') or (TipoNativo = 'bit') then
                TipoSQLite := 'INTEGER'
            else if (TipoNativo = 'decimal') or (TipoNativo = 'numeric') or
                    (TipoNativo = 'float') or (TipoNativo = 'real') or
                    (TipoNativo = 'money') or (TipoNativo = 'smallmoney') then
                TipoSQLite := 'REAL'
            else if (TipoNativo = 'image') or (TipoNativo = 'binary') {or (TipoNbinary = 'varbinary')} then
                TipoSQLite := 'BLOB'
            else
                TipoSQLite := 'TEXT';

            JsonItem := TJSONObject.Create;
            JsonItem.AddPair('nome', QueryMeta.FieldByName('COLUMN_NAME').AsString);
            JsonItem.AddPair('tipo', TipoSQLite);
            JsonItem.AddPair('pk', TJSONBool.Create(QueryPK.Locate('COLUMN_NAME', QueryMeta.FieldByName('COLUMN_NAME').AsString, [])));

            JsonCampos.AddElement(JsonItem);
            QueryMeta.Next;
        end;

        Result.AddPair('tabela', ANomeTabela);
        Result.AddPair('campos', JsonCampos);

    finally
        QueryMeta.Free;
        QueryPK.Free;
    end;
end;

end.
