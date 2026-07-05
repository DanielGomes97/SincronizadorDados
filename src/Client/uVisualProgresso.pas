unit uVisualProgresso;

interface

uses
  System.SysUtils, System.Classes, FMX.Types, FMX.Controls, FMX.Objects,
  FMX.Graphics, FMX.Layouts, FMX.StdCtrls, System.UITypes, FMX.Forms, FMX.Effects;

const
  // --- PALETA MONOCROMÁTICA PREMIUM (CLEAN & MODERNO) ---
  COLOR_PRIMARY     = $FF1C1B1F; // Preto Carbono Material (Foco Principal / Botão Ativo)
  COLOR_MUTED       = $FF79747E; // Cinza Neutro Médio (Legendas e Contadores)
  COLOR_BODY        = $FF49454F; // Grafite Comercial (Corpo de Textos)
  COLOR_LIGHT       = $FFFFFFFF; // Branco Puro (Fundo de Cards e Texto de Botões)

  // Estados sem saturação de cores chamativas
  COLOR_STATE_DARK  = $FF121212; // Preto Puro para Destaques de Erros/Cancelado
  //COLOR_STATE_LIGHT = $FFF4F4F6; // Cinza Ultra Claro para Fundos secundários
  COLOR_OVERLAY     = $C4121212; // Overlay de fundo sutil (Opacidade controlada e leve)

  COLOR_TXT_DARK    = $FF1C1B1F; // Adicionado de volta para garantir a compilação
  //COLOR_TXT_MUTED   = $FF79747E; // Cinza de apoio para legendas
  //COLOR_TXT_BODY    = $FF49454F; // Grafite Comercial para mensagens
  COLOR_TXT_LIGHT   = $FFFFFFFF; // Branco para o texto de dentro dos botões

type
  TVisualProgresso = class
  private
    FFormRef: TCommonCustomForm;
    FFundoEscuro: TRectangle;
    FCard: TRectangle;
    FShadowEffect: TShadowEffect;

    FLayoutHeader: TLayout;
    FLblTitulo: TLabel;
    FLblContadorTabelas: TLabel;

    FLblPorcentagem: TLabel;
    FLblMensagem: TLabel;

    FBtnAcao: TRectangle;
    FTxtBotao: TText;

    FLayoutDialog: TLayout;
    FFundoDialog: TRectangle;
    FCardDialog: TRectangle;
    FLblTituloDialog: TLabel;
    FLblMensagemDialog: TLabel;
    FBtnOkDialog: TRectangle;
    FTxtOkDialog: TText;

    FCancelado: Boolean;
    FOnIniciar: TProc;
    FOnCancelar: TProc;

    procedure BotaoAcaoClick(Sender: TObject);
    procedure BotaoOkDialogClick(Sender: TObject);
    procedure AjustarDimensoesResponsivas;
  public
    FLayoutPrincipal: TLayout;
    constructor Create(AFormPai: TCommonCustomForm);
    destructor Destroy; override;

    procedure ExibirModal(AOnIniciar: TProc; AOnCancelar: TProc);
    procedure Esconder;
    procedure ConfigurarModoExecucao;
    procedure ConfigurarModoFinalizado(const AMensagemSucessoGeral: string);
    procedure Atualizar(const ATabelaAtual: string; const AMensagemPersonalizada: string; APercentualGeral, APercentualTabela: Single; AIndiceAtual, ATotalTabelas: Integer);
    procedure ExibirMensagemCustomizada(const ATitulo, AMensagem: string);

    property Cancelado: Boolean read FCancelado;
  end;

implementation

constructor TVisualProgresso.Create(AFormPai: TCommonCustomForm);
begin
    FCancelado := False;
    FFormRef := AFormPai;

    FLayoutPrincipal := TLayout.Create(AFormPai);
    FLayoutPrincipal.Parent := AFormPai;
    FLayoutPrincipal.Align := TAlignLayout.Contents;
    FLayoutPrincipal.Visible := False;

    FFundoEscuro := TRectangle.Create(AFormPai);
    FFundoEscuro.Parent := FLayoutPrincipal;
    FFundoEscuro.Align := TAlignLayout.Contents;
    FFundoEscuro.Fill.Color := COLOR_OVERLAY;
    FFundoEscuro.Stroke.Kind := TBrushKind.None;

    FCard := TRectangle.Create(AFormPai);
    FCard.Parent := FLayoutPrincipal;
    FCard.Align := TAlignLayout.Center;
    FCard.Height := 285;
    FCard.XRadius := 16; // Cantos limpos e suavizados
    FCard.YRadius := 16;
    FCard.Fill.Color := COLOR_LIGHT;
    FCard.Stroke.Kind := TBrushKind.None;

    FShadowEffect := TShadowEffect.Create(AFormPai);
    FShadowEffect.Parent := FCard;
    FShadowEffect.Direction := 90;
    FShadowEffect.Distance := 4;
    FShadowEffect.Opacity := 0.08; // Sombra extremamente sutil e clean
    FShadowEffect.Softness := 0.8;

    FLayoutHeader := TLayout.Create(AFormPai);
    FLayoutHeader.Parent := FCard;
    FLayoutHeader.Align := TAlignLayout.Top;
    FLayoutHeader.Height := 58;
    FLayoutHeader.Margins.Top := 22;
    FLayoutHeader.Margins.Left := 20;
    FLayoutHeader.Margins.Right := 20;

    FLblTitulo := TLabel.Create(AFormPai);
    FLblTitulo.Parent := FLayoutHeader;
    FLblTitulo.Align := TAlignLayout.Top;
    FLblTitulo.Height := 26;
    FLblTitulo.StyledSettings := [TStyledSetting.Family];
    FLblTitulo.TextSettings.Font.Size := 19;
    FLblTitulo.TextSettings.Font.Style := [TFontStyle.fsBold];
    FLblTitulo.TextSettings.FontColor := COLOR_TXT_DARK;
    FLblTitulo.TextSettings.HorzAlign := TTextAlign.Center;
    FLblTitulo.Text := 'Sincronizador de Dados';

    FLblContadorTabelas := TLabel.Create(AFormPai);
    FLblContadorTabelas.Parent := FLayoutHeader;
    FLblContadorTabelas.Align := TAlignLayout.Top;
    FLblContadorTabelas.Height := 18;
    FLblContadorTabelas.Margins.Top := 4;
    FLblContadorTabelas.StyledSettings := [TStyledSetting.Family];
    FLblContadorTabelas.TextSettings.Font.Size := 14;
    FLblContadorTabelas.TextSettings.FontColor := COLOR_MUTED;
    FLblContadorTabelas.TextSettings.HorzAlign := TTextAlign.Center;
    FLblContadorTabelas.Text := 'Pronto para iniciar';

    FBtnAcao := TRectangle.Create(AFormPai);
    FBtnAcao.Parent := FCard;
    FBtnAcao.Align := TAlignLayout.Bottom;
    FBtnAcao.Height := 52;
    FBtnAcao.Margins.Left := 24;
    FBtnAcao.Margins.Right := 24;
    FBtnAcao.Margins.Bottom := 22;
    FBtnAcao.Margins.Top := 12;
    FBtnAcao.XRadius := 8; // Cantos mais retos e corporativos nos botões
    FBtnAcao.YRadius := 8;
    FBtnAcao.Fill.Color := COLOR_PRIMARY;
    FBtnAcao.Stroke.Kind := TBrushKind.None;
    FBtnAcao.Tag := 0;
    FBtnAcao.HitTest := True;
    FBtnAcao.OnClick := BotaoAcaoClick;

    FTxtBotao := TText.Create(AFormPai);
    FTxtBotao.Parent := FBtnAcao;
    FTxtBotao.Align := TAlignLayout.Contents;
    FTxtBotao.TextSettings.Font.Size := 15;
    FTxtBotao.TextSettings.Font.Style := [TFontStyle.fsBold];
    FTxtBotao.TextSettings.FontColor := COLOR_TXT_LIGHT;
    FTxtBotao.TextSettings.HorzAlign := TTextAlign.Center;
    FTxtBotao.Text := 'Iniciar Sincronismo';
    FTxtBotao.HitTest := False;

    FLblMensagem := TLabel.Create(AFormPai);
    FLblMensagem.Parent := FCard;
    FLblMensagem.Align := TAlignLayout.Bottom;
    FLblMensagem.Height := 40;
    FLblMensagem.Margins.Left := 20;
    FLblMensagem.Margins.Right := 20;
    FLblMensagem.Margins.Bottom := 12;
    FLblMensagem.StyledSettings := [TStyledSetting.Family];
    FLblMensagem.TextSettings.Font.Size := 14;
    FLblMensagem.TextSettings.FontColor := COLOR_BODY;
    FLblMensagem.TextSettings.HorzAlign := TTextAlign.Center;
    FLblMensagem.TextSettings.VertAlign := TTextAlign.Center;
    FLblMensagem.Text := 'Clique no botão abaixo para começar.';

    FLblPorcentagem := TLabel.Create(AFormPai);
    FLblPorcentagem.Parent := FCard;
    FLblPorcentagem.Align := TAlignLayout.Client;
    FLblPorcentagem.StyledSettings := [TStyledSetting.Family];
    FLblPorcentagem.TextSettings.Font.Size := 54; // Fonte limpa, robusta e imponente
    FLblPorcentagem.TextSettings.Font.Style := [TFontStyle.fsBold];
    FLblPorcentagem.TextSettings.FontColor := COLOR_PRIMARY;
    FLblPorcentagem.TextSettings.HorzAlign := TTextAlign.Center;
    FLblPorcentagem.TextSettings.VertAlign := TTextAlign.Center;
    FLblPorcentagem.Text := '0%';

    // --- DIALOG POPUP DE MENSAGENS (MONOCROMÁTICO CLEAN) ---
    FLayoutDialog := TLayout.Create(AFormPai);
    FLayoutDialog.Parent := FLayoutPrincipal;
    FLayoutDialog.Align := TAlignLayout.Contents;
    FLayoutDialog.Visible := False;

    FFundoDialog := TRectangle.Create(AFormPai);
    FFundoDialog.Parent := FLayoutDialog;
    FFundoDialog.Align := TAlignLayout.Contents;
    FFundoDialog.Fill.Color := TAlphaColorRec.Black;
    FFundoDialog.Opacity := 0.25; // Overlay interno da dialog super discreto
    FFundoDialog.Stroke.Kind := TBrushKind.None;

    FCardDialog := TRectangle.Create(AFormPai);
    FCardDialog.Parent := FLayoutDialog;
    FCardDialog.Align := TAlignLayout.Center;
    FCardDialog.Height := 225;
    FCardDialog.XRadius := 16;
    FCardDialog.YRadius := 16;
    FCardDialog.Fill.Color := COLOR_LIGHT;
    FCardDialog.Stroke.Kind := TBrushKind.None;

    FLblTituloDialog := TLabel.Create(AFormPai);
    FLblTituloDialog.Parent := FCardDialog;
    FLblTituloDialog.Align := TAlignLayout.Top;
    FLblTituloDialog.Height := 34;
    FLblTituloDialog.Margins.Top := 22;
    FLblTituloDialog.Margins.Left := 20;
    FLblTituloDialog.Margins.Right := 20;
    FLblTituloDialog.StyledSettings := [TStyledSetting.Family];
    FLblTituloDialog.TextSettings.Font.Size := 20;
    FLblTituloDialog.TextSettings.Font.Style := [TFontStyle.fsBold];
    FLblTituloDialog.TextSettings.FontColor := COLOR_TXT_DARK;
    FLblTituloDialog.TextSettings.HorzAlign := TTextAlign.Center;

    FBtnOkDialog := TRectangle.Create(AFormPai);
    FBtnOkDialog.Parent := FCardDialog;
    FBtnOkDialog.Align := TAlignLayout.Bottom;
    FBtnOkDialog.Height := 50;
    FBtnOkDialog.Margins.Left := 22;
    FBtnOkDialog.Margins.Right := 22;
    FBtnOkDialog.Margins.Bottom := 20;
    FBtnOkDialog.XRadius := 8;
    FBtnOkDialog.YRadius := 8;
    FBtnOkDialog.Fill.Color := COLOR_PRIMARY; // Botão OK Sempre Preto Carbono Clean
    FBtnOkDialog.Stroke.Kind := TBrushKind.None;
    FBtnOkDialog.OnClick := BotaoOkDialogClick;

    FTxtOkDialog := TText.Create(AFormPai);
    FTxtOkDialog.Parent := FBtnOkDialog;
    FTxtOkDialog.Align := TAlignLayout.Contents;
    FTxtOkDialog.TextSettings.Font.Size := 16;
    FTxtOkDialog.TextSettings.Font.Style := [TFontStyle.fsBold];
    FTxtOkDialog.TextSettings.FontColor := COLOR_TXT_LIGHT;
    FTxtOkDialog.TextSettings.HorzAlign := TTextAlign.Center;
    FTxtOkDialog.Text := 'OK';
    FTxtOkDialog.HitTest := False;

    FLblMensagemDialog := TLabel.Create(AFormPai);
    FLblMensagemDialog.Parent := FCardDialog;
    FLblMensagemDialog.Align := TAlignLayout.Client;
    FLblMensagemDialog.Margins.Left := 20;
    FLblMensagemDialog.Margins.Right := 20;
    FLblMensagemDialog.Margins.Top := 4;
    FLblMensagemDialog.Margins.Bottom := 6;
    FLblMensagemDialog.StyledSettings := [TStyledSetting.Family];
    FLblMensagemDialog.TextSettings.Font.Size := 15;
    FLblMensagemDialog.TextSettings.FontColor := COLOR_BODY;
    FLblMensagemDialog.TextSettings.HorzAlign := TTextAlign.Center;
    FLblMensagemDialog.TextSettings.VertAlign := TTextAlign.Center;
end;

procedure TVisualProgresso.AjustarDimensoesResponsivas;
var
  LarguraDisponivel: Single;
begin
    LarguraDisponivel := FFormRef.Width;

    if (LarguraDisponivel - 60) < 350 then
    begin
        FCard.Width := LarguraDisponivel - 60;
        FCardDialog.Width := LarguraDisponivel - 60;
    end
    else
    begin
        FCard.Width := 340;
        FCardDialog.Width := 340;
    end;
end;

destructor TVisualProgresso.Destroy;
begin
    FLayoutPrincipal.Free;
    inherited;
end;

procedure TVisualProgresso.ExibirModal(AOnIniciar: TProc; AOnCancelar: TProc);
begin
    FOnIniciar := AOnIniciar;
    FOnCancelar := AOnCancelar;
    FCancelado := False;
    AjustarDimensoesResponsivas;
    FBtnAcao.Tag := 0;
    FBtnAcao.Enabled := True;
    FBtnAcao.Fill.Color := COLOR_PRIMARY;
    FTxtBotao.Text := 'Iniciar Sincronismo';

    FLblTitulo.Text := 'Sincronizador de Dados';
    FLblContadorTabelas.Text := 'Pronto para sincronizar';
    FLblPorcentagem.Text := '0%';
    FLblPorcentagem.TextSettings.FontColor := COLOR_PRIMARY;
    FLblMensagem.Text := 'Clique no botão abaixo para iniciar o processo.';
    FLblMensagem.TextSettings.FontColor := COLOR_BODY;
    FCard.Visible := True;
    FLayoutPrincipal.Visible := True;
    FLayoutPrincipal.BringToFront;
end;

procedure TVisualProgresso.ConfigurarModoExecucao;
begin
    FBtnAcao.Fill.Color := COLOR_STATE_DARK;
    FTxtBotao.Text := 'Cancelar Sincronismo';
    FLblContadorTabelas.Text := 'Iniciando varreduras...';
    FLblPorcentagem.Text := '0%';
    FLblPorcentagem.TextSettings.FontColor := COLOR_PRIMARY;
end;

procedure TVisualProgresso.ConfigurarModoFinalizado(const AMensagemSucessoGeral: string);
begin
    TThread.Synchronize(nil, procedure
    begin
        FLblContadorTabelas.Text := 'Processo finalizado';
        FLblPorcentagem.Text := '100%';
        FLblPorcentagem.TextSettings.FontColor := COLOR_PRIMARY;

        FLblMensagem.TextSettings.FontColor := COLOR_BODY;
        FLblMensagem.Text := AMensagemSucessoGeral;

        FBtnAcao.Fill.Color := COLOR_PRIMARY;
        FTxtBotao.Text := 'Concluir';
        FBtnAcao.Tag := 1;
        FBtnAcao.Enabled := True;
    end);
end;

procedure TVisualProgresso.Esconder;
begin
    FLayoutPrincipal.Visible := False;
end;

procedure TVisualProgresso.Atualizar(const ATabelaAtual: string; const AMensagemPersonalizada: string; APercentualGeral, APercentualTabela: Single; AIndiceAtual, ATotalTabelas: Integer);
begin
    TThread.Synchronize(nil, procedure
    begin
        FLblPorcentagem.TextSettings.FontColor := COLOR_PRIMARY;
        FLblTitulo.Text := 'Sincronizando: ' + ATabelaAtual;
        FLblContadorTabelas.Text := Format('Tabela %d de %d (%d%%)', [AIndiceAtual, ATotalTabelas, Trunc(APercentualTabela)]);
        FLblPorcentagem.Text := Format('%d%%', [Trunc(APercentualGeral)]);
        FLblMensagem.TextSettings.FontColor := COLOR_BODY;
        if AMensagemPersonalizada <> '' then
            FLblMensagem.Text := AMensagemPersonalizada
        else
            FLblMensagem.Text := 'Armazenando dados...';
    end);
end;

procedure TVisualProgresso.ExibirMensagemCustomizada(const ATitulo, AMensagem: string);
begin
    TThread.Synchronize(nil, procedure
    begin
        AjustarDimensoesResponsivas;

        FCard.Visible := False;
        FLblTituloDialog.Text := ATitulo;
        FLblMensagemDialog.Text := AMensagem;
        FBtnOkDialog.Fill.Color := COLOR_PRIMARY;
        FLblTituloDialog.TextSettings.FontColor := COLOR_TXT_DARK;
        FLayoutDialog.Visible := True;
        FLayoutDialog.BringToFront;
    end);
end;

procedure TVisualProgresso.BotaoAcaoClick(Sender: TObject);
begin
    if FBtnAcao.Tag = 1 then
    begin
        Esconder;
    end
    else
    begin
        if FTxtBotao.Text.StartsWith('Iniciar') then
        begin
            ConfigurarModoExecucao;
            if Assigned(FOnIniciar) then
               FOnIniciar();
        end
        else
        begin
            FCancelado := True;
            FBtnAcao.Enabled := False;
            FLblMensagem.TextSettings.FontColor := COLOR_MUTED;
            FLblMensagem.Text := 'Aguardando encerramento...';

            if Assigned(FOnCancelar) then
               FOnCancelar();
        end;
    end;
end;

procedure TVisualProgresso.BotaoOkDialogClick(Sender: TObject);
begin
    FLayoutDialog.Visible := False;
    if (FLblTituloDialog.Text = 'Sucesso') or
       (FLblTituloDialog.Text = 'Cancelado') or
       (FLblTituloDialog.Text = 'Sem Conexão') or
       (FLblTituloDialog.Text = 'Servidor Indisponível') or
       (FCancelado) then
    begin
       Esconder;
    end
    else
    begin
        FCard.Visible := True;
    end;
end;

end.
