//+------------------------------------------------------------------+
//| KAIROS_v1_2_0.mq5                                                |
//| Nome: KAIROS                       Versao: 1.2.0                 |
//| Proprietario do codigo: SGUTIE (Projeto @SGUTIE)                 |
//| Referencia: Galatas 6:9 (no tempo proprio colheremos)            |
//| Base: derivado do RoboTrader v1.6.3 (ver especificacao)           |
//| FASE 0 (coleta): registra TODOS os candidatos de gatilho M15 com |
//| o valor de TODAS as verificacoes e o R com custo. Sem pesos,     |
//| sem score, sem tabela de risco. Envio real removido do build.    |
//| O que e: EA para MetaTrader 5. Gatilho de price action no tempo  |
//| operacional (M2, M5 ou M15). Direcao dada por media em tempo de  |
//| referencia maior e selecionavel. Gestao de risco, limites,       |
//| filtros de spread, swap e noticias, registro em CSV.             |
//| Quando mexer: o cabecalho e so identificacao. Parametros nos inputs. |
//| Manual: Manual_KAIROS_v1_2_0.md (a elaborar)                     |
//| Historico de alteracoes: Diario_de_Bordo_KAIROS.md               |
//+------------------------------------------------------------------+
#property copyright "Projeto @SGUTIE"
#property version   "1.20"
#property description "KAIROS v1.2.0 (fase 0, coleta) - proprietario: SGUTIE"
#property description "Manual completo: Manual_KAIROS_v1_2_0.md (a elaborar)"
#property description "1) Copie RiscoComum.mqh para a mesma pasta do .mq5 e compile (F7)"
#property description "2) Um grafico por simbolo, no tempo operacional (InpTFOperacional). Fase 0: InpDryRun = true"
#property description "3) Ligue o Algotrading e confira no Experts: modo=DryRun, dono eleito e linha DIAG_INDEXACAO"
#property description "4) Fase 0 nao envia ordens reais: o envio real nao existe neste build"
#property description "5) CSV de candidatos em MQL5\\Files\\<InpCsvPasta> (ver diario para apontar para Downloads)"
#property strict

#include "RiscoComum.mqh"   // D20: modulo compartilhado de noticias (mesma pasta do .mq5)

#define KAIROS_VERSAO "1.2.0"

// FASE 0: com esta definicao o envio real nao e compilado (OrderSend fica fora do build)
// e o EA se recusa a iniciar se InpDryRun = false ou InpEnableRealTrading = true.
// Para reativar o envio real em versao futura, remova esta linha (so apos o Bloco F).
#define FASE0_BLOQUEIA_REAL

// Correcao de indexacao (v1.2.0): os arrays de CopyRates/CopyBuffer do codigo herdado eram NAO-SERIE,
// entao [1] era a vela em formacao (shift 0) e rates[2] nao era a vela anterior ao sinal.
// Com true, os arrays passam a ser serie: [0] = vela em formacao, [1] = ultima vela fechada, [2] = anterior.
// Com false, volta ao comportamento legado (so para comparacao com v1.0.0/v1.1.0 e com o Salomao).
#define INDEXACAO_SERIE true

// Constantes da coleta (fase 0). Nao sao inputs de proposito: fixam o desenho antes de ver dados.
#define ESTR_FRACTAL_N     2      // fractal de topo/fundo do H4: N velas de cada lado (so dado bruto)
#define ESTR_VARREDURA     150    // velas fechadas do H4 varridas em busca de topos e fundos
#define ATR_REL_JANELA     100    // velas do tempo operacional usadas na media do ATR (atr_rel)
#define PERS_CAP           20     // maximo de fechamentos do H4 contados para a persistencia
#define MAX_CAND_ABERTAS   5000   // candidatos acompanhados ao mesmo tempo

#define CSV_CAND_HEADER "timestamp_utc;simbolo;direcao;ordem_no_dia;h4_zona_range;h4_inclinacao;h4_persistencia;m15_media_op;m15_gatilho_tipo;m15_gatilho_sombra_atr;m15_gatilho_corpo_atr;atr_rel;spread_no_momento;r_resultado_com_custo;resultado_barrado_por;h4_tendencia;h4_incl_norm;h4_persist_n;m15_dist_media_op_atr;h4_topo_1;h4_topo_2;h4_fundo_1;h4_fundo_2;r_bruto;custo_r;desfecho"

// r4.3c: convencoes de log (nao alteram a logica de entrada, saida, lote ou bloqueio)
#define CONVENCAO_SPREAD   "ask_bid_in_level_out_spread_embedded"

//==================================================================
// CONSTANTES
//==================================================================
#define SCHEMA_VERSION   1
#define LOCK_NAME        "Kairos_Lock"
#define MAX_TICKETS      64
#define PICO_SAVE_SEC    60
#define MAX_SHADOWS      20000
#define SIM_BALANCE_INICIAL 10000.0   // r4.3e P1, decisao 1 do PO
#define SWAP_DIAS_ANO 365.0           // v1.6.2: base do swap em modo juros (validar com o broker)
enum ENUM_PAINEL_LADO { PAINEL_DIREITA = 0, PAINEL_ESQUERDA = 1 };   // v1.6.2
enum ENUM_TIPO_MEDIA { MEDIA_EMA = 0, MEDIA_SMA = 1 };             // KAIROS: tipo da media
#define PAINEL_Y_ESQ 170              // v1.6.2: y do painel quando a esquerda (abaixo do alerta de noticia, y=110)

// Tag da configuracao (tempo operacional, referencia, media, banda e flags ligadas).
// Entra no nome de todos os arquivos para que testes diferentes nao compartilhem estado nem log.
// Sufixo: _BASE (nenhuma flag) ou combinacao de _MOP, _INC<N>, _PER<N>. Definida no inicio do OnInit.
// A versao do EA nao entra na tag: trocar de versao nao zera o estado.
string g_cfg_tag = "";
string NomeStateFile()    { return "Kairos_state_ACCOUNT_" + g_cfg_tag + ".json"; }
string NomeStateTmp()     { return "Kairos_state_ACCOUNT_" + g_cfg_tag + ".tmp"; }
string NomeLogUnificado() { return "Kairos_log_ACCOUNT_" + g_cfg_tag + ".csv"; }

//==================================================================
// INPUTS (v1.6.2: descricoes em portugues simples, padrao O que e / Na pratica / Quando mexer)
// Padrao de cada input: O que e / Na pratica / Quando mexer.
// Obs.: o MQL5 nao tem campo "comment" no input. A descricao curta
// fica no comentario ao lado de cada linha (// ...).
//==================================================================

// O que e: numero que identifica as ordens do KAIROS no MT5 e no historico.
// Na pratica: ordens com magic 20261201 sao do KAIROS. Padrao do KAIROS: 20261201. Nao usar o magic 20261113 (KAIROS) na mesma conta sem outro numero.
// Quando mexer: so se rodar dois EAs na mesma conta; cada um precisa de um numero diferente.
input long   InpMagicNumber           = 20261201;   // Identificacao das ordens (padrao KAIROS: 20261201)

// O que e: percentual do saldo arriscado em cada operacao (distancia ate o stop).
// Na pratica: saldo de 10.000 USD com 0,5 = arrisco 50 USD no stop de cada trade.
// Quando mexer: aumentar eleva o lote e a perda por trade; diminuir faz o contrario.
input double InpRiskPercent           = 0.5;        // Risco por operacao (% do saldo)

// O que e: perda diaria maxima em % sobre a base do dia, para bloquear novas entradas.
// Na pratica: base de 10.000 USD com 2,0 = bloqueia se o equity cair para 9.800 USD no dia.
// Quando mexer: valor menor para mais cedo em dia ruim; maior aceita mais perda no dia.
input double InpMaxDailyDD            = 2.0;        // Perda diaria maxima (%) que bloqueia entradas

// O que e: queda maxima em % sobre o pico de equity, para bloquear entradas.
// Na pratica: pico de 10.000 USD com 5,0 = bloqueia em 9.500 USD. O bloqueio total
// nao e liberado sozinho pelo reset diario.
// Quando mexer: so depois de revisar o historico; o bloqueio total exige acao manual.
input double InpMaxTotalDD            = 5.0;        // Queda maxima (%) sobre o pico que bloqueia de vez

// O que e: numero maximo de entradas por dia.
// Na pratica: com 2, depois de duas entradas o EA nao abre mais nada ate o dia seguinte.
//             A coleta de candidatos (sombras estendidas) NAO e limitada por este valor.
// Quando mexer: mais entradas aumentam a exposicao do dia; menos filtra mais.
input int    InpMaxTradesPerDay       = 2;          // Entradas maximas por dia

// O que e: chave entre simulacao (true) e envio de ordens reais (false).
// Na pratica: na fase 0 o EA so inicia com true. O envio real nao existe neste build.
// Quando mexer: nao mexer na fase 0.
input bool   InpDryRun                = true;       // Simulacao (true) ou envio real (false)

// O que e: quantas vezes o ATR do tempo operacional o spread pode chegar antes de bloquear a entrada.
// Na pratica: com ATR de 2,00 e 0,10, o limite e 0,20 de preco; spread acima disso cancela o sinal.
// Quando mexer: menor = mais rigido com spread alto; maior = aceita spreads mais largos.
input double InpSpreadAtrMultiplier   = 0.10;       // Limite de spread em multiplos do ATR

// NAO USADO no codigo atual. Reservado para reconciliacao de ordens reais (decisao D7).
// O que e: intervalo planejado, em segundos, para conferir ordens reais contra o arquivo.
// Na pratica: hoje este valor nao faz nada.
// Quando mexer: nao mexer agora; so tera efeito quando a reconciliacao (Bloco F) for implementada.
input int    InpReconcileIntervalSec  = 5;          // NAO USADO no codigo atual (reservado para D7)

// O que e: tempo, em segundos, depois do qual uma trava de outra instancia e considerada abandonada.
// Na pratica: se uma instancia ficar 10 s com a trava sem atualizar, a proxima assume.
// Quando mexer: valor baixo pode liberar trava de instancia ainda ativa; alto atrasa a retomada apos queda.
input int    InpLockTimeoutSec        = 10;         // Tempo (s) para considerar a trava abandonada

// O que e: liga o bloqueio de entrada quando o swap noturno fica caro demais.
// Na pratica: com true, se o swap custar mais de 20% do lucro esperado do TP, a entrada e bloqueada.
// Quando mexer: false aceita operacoes com swap alto; util para comparar sem o filtro.
// O limiar de 20% ainda e fixo no codigo (sera configuravel no Bloco D).
input bool   InpSwapFilter            = true;       // Filtro de swap noturno (true liga)

// O que e: hora do servidor em que o swap e cobrado (virada do dia para o calculo).
// Na pratica: com 0, a virada acontece a meia-noite do servidor.
// Quando mexer: so ajuste se o broker cobrar swap em outro horario; errar desalinha o calculo do swap.
input int    InpRolloverHour          = 0;          // Hora do servidor em que o swap e cobrado

// O que e: hora do servidor que marca o inicio de Londres. Usada so na estatistica de stops por faixa.
// Na pratica: stops entre 10h e 14h (com NY em 15h) entram na faixa "londres" do relatorio.
// Quando mexer: nao altera entradas nem saidas, so o relatorio. Deve ser menor que InpNYStartH.
input int    InpLondonStartH          = 10;         // Hora de inicio de Londres (so relatorio)

// O que e: hora do servidor que marca o inicio de Nova York. Usada so na estatistica de stops por faixa.
// Na pratica: a partir de 15h (padrao) os stops entram na faixa "ny_tarde" do relatorio.
// Quando mexer: nao altera operacoes, so o relatorio. Deve ser maior que InpLondonStartH.
input int    InpNYStartH              = 15;         // Hora de inicio de NY (so relatorio)

// O que e: desenha no grafico as operacoes simuladas (setas, SL, TP e resultado).
// Na pratica: com true, cada trade aparece no grafico com a etiqueta de resultado.
// Quando mexer: false deixa o grafico mais limpo; nao afeta nenhuma decisao.
input bool   InpDrawTrades            = true;       // Desenhar operacoes no grafico

// O que e: exige que o pin bar tenha corpo na direcao do sinal.
// Na pratica: pin bar de alta so vale se o candle fechar acima da abertura.
// Quando mexer: false aceita pin bar com corpo contrario (mais sinais, em geral mais fracos).
//               Com true, o pin bar descartado vira apenas registro de sombra.
input bool   InpPinBodyDirFilter      = true;       // Exigir corpo na direcao do pin bar

// O que e: permissao para envio real. NAO E LIMITE DE POSICOES. Use InpMaxOpenPositions para isso.
// Na pratica: na fase 0 o EA nao inicia com true. O envio real nao existe neste build.
// Quando mexer: nao mexer na fase 0.
input bool   InpEnableRealTrading     = false;      // Permissao para envio real (bloqueada na fase 0)

// O que e: maximo de posicoes abertas ao mesmo tempo com este Magic Number (D14).
// Na pratica: com 1, enquanto houver uma posicao aberta nenhuma outra entrada e enviada.
// Quando mexer: aumentar permite mais posicoes simultaneas; sempre conferir o risco agregado.
input int    InpMaxOpenPositions      = 1;          // Maximo de posicoes simultaneas permitidas com este Magic Number

// O que e: risco total maximo, em % do saldo, somando todas as posicoes abertas (D14).
// Na pratica: com 2,0 e saldo de 10.000 USD, o total de risco aberto nao pode passar de 200 USD.
// Quando mexer: diminuir reduz a exposicao total; aumentar so depois de testar em M15/H4.
input double InpMaxAggregateRiskPercent = 2.0;      // Risco maximo total em % do saldo somando todas as posicoes abertas

// O que e: maximo de posicoes abertas com este Magic Number em um unico ativo (D15).
// Na pratica: com 1, o XAUUSD so aceita uma posicao por vez, mesmo que o limite da conta seja maior.
// Quando mexer: aumentar permite empilhar entradas no mesmo ativo; use junto com InpMaxAggregateRiskPercent.
input int    InpMaxOpenPositionsPerSymbol = 1;   // Maximo de posicoes simultaneas por ativo com este Magic Number

// O que e: grau minimo de noticia que bloqueia entradas automaticas (D20). 0 = desligado.
// Na pratica: 3 bloqueia so eventos de alta importancia do calendario; 1 bloqueia baixa e acima.
// Quando mexer: menor = mais bloqueios; sem efeito no Strategy Tester (o calendario nao existe la).
input int    InpNoticiasGrauMinimo    = 3;          // Grau de noticia que bloqueia (0 = desligado, 1 baixa, 2 moderada, 3 alta)

// O que e: minutos antes e depois do evento em que as entradas ficam bloqueadas (D20).
// Na pratica: com 10, nada entra entre 10 min antes e 10 min depois do evento.
// Quando mexer: aumentar protege mais, mas reduz as janelas de operacao; nao afeta a gestao de posicoes abertas.
input int    InpNoticiasJanelaMin     = 10;         // Minutos antes e depois do evento sem novas entradas

// O que e: liga o painel de acompanhamento no grafico (D21, apenas leitura, sem efeito nas decisoes).
// Na pratica: com true, aparece no canto superior direito o estado do robo, atualizado a cada segundo.
// Quando mexer: desligue se o painel atrapalhar a leitura do grafico; nao muda nenhuma operacao.
input bool   InpPainelMostrar         = true;       // Mostra o painel de acompanhamento (somente leitura)
// O que e: lado da tela em que o painel aparece (v1.6.2).
// Na pratica: direita = canto superior direito (padrao); esquerda = canto superior esquerdo, abaixo do alerta de noticia.
// Quando mexer: escolha conforme a area livre do grafico; nao afeta nenhuma decisao.
input ENUM_PAINEL_LADO InpPainelLado = PAINEL_DIREITA;   // Lado do painel: direita ou esquerda

// PRESETS (nao e seletor: ajuste os inputs de tempo, media e banda)
//   Salomao (equivalente ao robo original): M15 / H4 / EMA 200 / banda 0,10
//   KAIROS (padrao do projeto):              M5  / H1 / EMA 200 / banda 0,10
// Os arquivos de estado e log levam a configuracao no nome (ex.: Kairos_sim_EURUSD_M15_H4_EMA200_B100_BASE.json).
// O que e: tempo do grafico em que o gatilho (pin bar ou engolfo) e o stop sao calculados.
// Na pratica: M2, M5 ou M15. Qualquer outro valor aborta a inicializacao.
// Quando mexer: M2 e so para pesquisa (regra de scalping da mesa, ver especificacao).
input ENUM_TIMEFRAMES InpTFOperacional = PERIOD_M5;   // Tempo operacional: M2, M5 ou M15

// O que e: tempo do grafico em que a direcao (media de referencia) e calculada.
// Na pratica: deve ser maior que o operacional. Razao entre os dois fora de 12 a 16 gera aviso no log.
// Quando mexer: para M5 use H1; para M15 use H4 (preset Salomao); para M2 use M30 (ver especificacao, item 3).
input ENUM_TIMEFRAMES InpTFReferencia = PERIOD_H1;   // Tempo de referencia (direcao)

// O que e: tipo da media de referencia (tempo de referencia, define a tendencia).
// Na pratica: EMA (exponencial) ou SMA (aritmetica). O KAIROS usava EMA.
// Quando mexer: teste SMA para comparar com a EMA; o padrao e a EMA do KAIROS.
input ENUM_TIPO_MEDIA InpMediaTipo = MEDIA_EMA;   // Tipo da media de referencia

// O que e: periodo da media de referencia (tempo de referencia, define a tendencia).
// Na pratica: 200 e o padrao do KAIROS. Presets para teste: MME 9, MMA 20, MMA 50, MME 200.
// Quando mexer: mude junto com o tipo; o periodo define quantos candles de referencia entram na media.
input int    InpMediaPeriodo = 200;   // Periodo da media de referencia (200 = padrao)

// O que e: largura da zona RANGE em volta da media de referencia (tempo de referencia), em multiplos do ATR de referencia.
// Na pratica: fechamento dentro da faixa = RANGE (sem entrada). Padrao 0,10. Com 0, nao ha zona RANGE:
//             a tendencia vira ALTA ou BAIXA em qualquer fechamento fora da media.
// Quando mexer: use a regra da especificacao (item 5): calibrar pela fracao de candles em RANGE, nao pelo resultado de trading.
input double InpBandaAtr = 0.10;   // Zona RANGE em volta da media de referencia (x ATR de referencia)

// O que e: flag que ativa a confluencia pela media do tempo operacional (teste).
// Na pratica: com true, venda exige fechamento do tempo operacional ABAIXO da media operacional;
//             compra exige fechamento ACIMA. Sinal que nao cumpre vira "bloqueado_media_operacional" e nao entra.
//             O valor da verificacao e gravado no CSV mesmo com a flag desligada (campo = off).
// Quando mexer: false = comportamento sem confluencia (padrao). Com true, a tag dos arquivos ganha _MOP.
input bool   InpExigirMediaOperacional = false;   // Teste: exige o fechamento operacional do mesmo lado da media operacional

// O que e: tipo da media do tempo operacional usada pela verificacao acima.
// Na pratica: EMA (padrao, a roxa do grafico). SMA e a outra opcao.
// Quando mexer: afeta o valor gravado no CSV mesmo com a flag desligada.
input ENUM_TIPO_MEDIA InpMediaOperacionalTipo = MEDIA_EMA;   // Tipo da media do tempo operacional (verificacao M15)

// O que e: periodo da media do tempo operacional usada pela verificacao acima.
// Na pratica: 200 (padrao). No M15 cobre cerca de dois dias de pregao.
// Quando mexer: afeta o valor gravado no CSV mesmo com a flag desligada. Minimo 2.
input int    InpMediaOperacionalPeriodo = 200;   // Periodo da media do tempo operacional (verificacao M15)

// O que e: flag que ativa a verificacao de inclinacao da media de referencia (PRE-REGISTRADO, defaults fixos).
// Na pratica: com true, venda exige EMA do H4 atual < EMA de N velas atras - k x ATR do H4; compra, o simetrico.
//             Sinal que nao cumpre vira "bloqueado_inclinacao". Tag ganha _INC<N>.
// Quando mexer: padrao false. NAO alterar N e k antes da analise (pre-registrados).
input bool   InpExigirInclinacaoRef = false;   // Teste: exige media de referencia inclinada no sentido do sinal

// O que e: numero de velas do H4 para tras na comparacao da inclinacao (PRE-REGISTRADO = 5).
// Na pratica: compara a media da ultima vela fechada com a media de N velas antes dela. Entre 1 e 50.
// Quando mexer: nao alterar.
input int    InpInclinacaoN = 5;   // Inclinacao: velas para tras (pre-registrado: 5)

// O que e: inclinacao minima, em multiplos do ATR do H4 (PRE-REGISTRADO = 0,1).
// Na pratica: diferenca normalizada da media precisa passar de k para a verificacao ficar ok.
// Quando mexer: nao alterar.
input double InpInclinacaoK = 0.1;   // Inclinacao: minimo em x ATR do H4 (pre-registrado: 0,1)

// O que e: flag que ativa a verificacao de persistencia no tempo de referencia (PRE-REGISTRADO, defaults fixos).
// Na pratica: com true, venda exige os ultimos N fechamentos do H4 abaixo da linha de decisao; compra, acima.
//             Sinal que nao cumpre vira "bloqueado_persistencia". Tag ganha _PER<N>.
// Quando mexer: padrao false. NAO alterar N antes da analise (pre-registrado).
input bool   InpExigirPersistenciaRef = false;   // Teste: exige N fechamentos seguidos do H4 do mesmo lado

// O que e: numero de fechamentos do H4 exigidos na persistencia (PRE-REGISTRADO = 3).
// Na pratica: entre 1 e 20.
// Quando mexer: nao alterar.
input int    InpPersistenciaN = 3;   // Persistencia: fechamentos do H4 (pre-registrado: 3)

// O que e: slippage estimado, em pips, usado no custo do R registrado.
// Na pratica: pip = 10 pontos em simbolos de 3 ou 5 digitos; nos demais, 1 ponto. Aplicado na entrada e na saida.
// Quando mexer: ajuste por classe de ativo quando houver medicao real. Padrao 0,2.
input double InpSlippagePips = 0.2;   // Slippage estimado em pips (entra no custo do R)

// O que e: subpasta de MQL5\Files onde o CSV de candidatos e gravado.
// Na pratica: o MT5 so grava dentro de MQL5\Files. Para o arquivo aparecer em Downloads, crie uma juncao
//             (mklink /J) com este nome apontando para a pasta Downloads (ver diario de bordo).
// Quando mexer: vazio grava na raiz de MQL5\Files.
input string InpCsvPasta = "Kairos_coleta";   // Subpasta do CSV de candidatos (dentro de MQL5\Files)

// O que e: usa virgula como separador decimal no CSV de candidatos (Excel em portugues).
// Na pratica: true = 0,153; false = 0.153 (melhor para pandas sem ajuste).
// Quando mexer: o separador de campos e sempre ponto e virgula.
input bool   InpCsvDecimalVirgula = true;   // CSV com virgula decimal (true) ou ponto (false)

// O que e: ATR multiplicador do stop, usado por padrao em todo simbolo (Bloco D).
// Na pratica: com 1,5 e ATR de 10 pontos, o stop fica a 15 pontos da entrada (antes do piso de ATR).
// Quando mexer: aumentar alarga o stop e reduz o lote; ativos com sobrescrita no codigo (XAUUSD, US30, US100) nao usam este valor.
input double InpAtrMultSL             = 1.5;        // Multiplicador de ATR para o stop (padrao de todo simbolo)

// O que e: relacao risco/retorno do alvo, usada por padrao em todo simbolo (Bloco D).
// Na pratica: com 2,0 e stop de 15 pontos, o alvo fica a 30 pontos.
// Quando mexer: aumentar o alvo reduz a taxa de acerto necessaria; ativos com sobrescrita no codigo nao usam este valor.
input double InpRR                    = 2.0;        // Relacao risco/retorno do alvo (padrao de todo simbolo)

// O que e: comissao ida e volta por lote para simbolos que nao estao na tabela explicita (Bloco D).
// Na pratica: com 0, o EA ignora comissao em simbolos novos; com 5, desconta 5 USD por lote no calculo do lote.
// Quando mexer: preencha com a comissao real da corretora para cada simbolo novo; grava aviso no log.
input double InpDefaultCommissionPerLot = 0.0;      // Comissao padrao (USD por lote) para simbolos fora da tabela


//==================================================================
// TIPOS E ESTADO GLOBAL
//==================================================================
struct ShadowTrade
{
   long     id;
   int      tipo;           // 1 = compra, -1 = venda
   datetime t_open;
   double   entry;
   // Definicao NOVA (com piso de ATR, spec 2.6)
   double   dist_new;
   double   sl_new;
   double   tp_new;
   int      st_new;         // 0 aberta, 1 SL, 2 TP
   double   r_new;
   bool     atr_floor;      // true se o piso de ATR foi o que definiu a distancia
   // Definicao ANTIGA (sem piso de ATR, como no r4.2)
   double   dist_old;
   double   sl_old;
   double   tp_old;
   int      st_old;         // 0 aberta, 1 SL, 2 TP, 3 invalida (distancia <= 0)
   double   r_old;
   // Populacao A: registrada sem bloqueio e sem limite diario atingido
   bool     pop_a;
   double   spread_open;   // r4.3b: spread (preco) na abertura
   datetime t_close;       // r4.3c: instante em que ambas as definicoes fecharam
   datetime next_roll;     // r4.3c: proxima virada de swap (log)
   double   swap_usd;      // r4.3c: swap acumulado por 1 lote de referencia (signed)
   int      noites;        // r4.3c: viradas cobradas
   int      triplo;        // r4.3c: 1 se houve virada tripla
};

// Fase 0: candidato acompanhado em R (sombra estendida). Nao consome limite diario, posicoes nem risco.
struct CandShadow
{
   long     id;
   int      tipo;           // 1 = compra, -1 = venda
   datetime t_open;
   double   entry;
   double   sl;
   double   tp;
   double   dist;           // risco inicial em preco
   double   custo_preco;    // custo total em preco: 2 x (spread no momento + slippage)
   int      st;             // 0 aberta, 1 SL, 2 TP
   string   s_pre;          // campos 1..13 do CSV, cada um seguido de ';'
   string   s_pos;          // campos 15..23 do CSV, separados por ';'
};

struct RoboState
{
   int    schema_version;
   long   account_login;
   bool   modo_dryrun;
   double saldo_inicial_conta;
   double lucro_realizado_total_inicial;
   double lucro_realizado_total;
   double pico_equity;
   double equity_inicio_dia;
   string data_inicio_dia;
   string data_inicio_dia_sim;   // r4.3e P1 desvio 2: dia do simbolo
   double equity_inicio_dia_sim;  // r4.3e P1 desvio 2: base do dia do simbolo
   int    trades_hoje;
   double lucro_realizado_dia;
   bool   block_trading;
   string motivo_bloqueio;
   int    n_tickets_reais;
   long   tickets_reais[MAX_TICKETS];
   int    n_tickets_simulados;
   long   tickets_simulados[MAX_TICKETS];
   string last_update_timestamp;
   string instance_id;
   string sim_owner_instance_id;

   double   sim_balance;
   double   sim_equity;
   double   sim_initial_balance;   // D17: saldo de partida do simbolo (= saldo base da conta)
   double   saldo_base_simulacao;  // D17: saldo real da conta na criacao do estado (base unica)
   long     sim_next_id;
   long     sim_ticket_id[MAX_TICKETS];
   double   sim_ticket_preco_entrada[MAX_TICKETS];
   double   sim_ticket_sl[MAX_TICKETS];
   double   sim_ticket_tp[MAX_TICKETS];
   double   sim_ticket_lote[MAX_TICKETS];
   int      sim_ticket_tipo[MAX_TICKETS];
   datetime sim_ticket_data_abertura[MAX_TICKETS];

   long     sim_ticket_next_roll[MAX_TICKETS];
   int      sim_ticket_noites[MAX_TICKETS];
   int      sim_ticket_triplo[MAX_TICKETS];
   double   sim_ticket_swap_usd[MAX_TICKETS];
};

RoboState g_state;
bool      g_persist_enabled = false;
bool      g_pico_dirty      = false;
bool      g_save_pending    = false;
datetime  g_last_save_time  = 0;
string    g_my_instance_id  = "";

// r4.3a: sombras
ShadowTrade g_sh[];
long   g_sh_next_id    = 1;
long   g_disc_buy      = 0;   // descartados de compra (registrados, inclusive com bloqueio)
long   g_disc_sell     = 0;   // descartados de venda
long   g_sh_cheia      = 0;   // descartados nao guardados por falta de espaco

// Fase 0: candidatos acompanhados
CandShadow g_cs[];
long   g_cs_next_id      = 1;
long   g_cs_fechadas_pend = 0;   // fechadas ainda nao removidas do array
long   g_cs_total        = 0;    // candidatos criados
long   g_cs_gravadas     = 0;    // linhas gravadas no CSV (fechadas ou abertas no fim)
long   g_cs_csv_falha    = 0;    // linhas que nao entraram no CSV
long   g_cs_cheia        = 0;    // candidatos nao acompanhados por falta de espaco

// r4.3a: falhas de escrita de CSV (linhas que nao entraram em algum arquivo)
long   g_log_perdido   = 0;

// Resumo da execucao
long   g_res_fechados = 0;
long   g_res_cruzados = 0;
double g_res_bruto    = 0.0;
double g_res_swap     = 0.0;

// Contadores do filtro de swap
long   g_sw_avaliadas  = 0;
long   g_sw_bloqueadas = 0;
double g_sw_custo_sum  = 0.0;

// SL e TP por hora do servidor e por faixa
int g_sl_hora[24];
int g_tp_hora[24];
int g_sl_faixa[3];
int g_tp_faixa[3];

// Handles de indicadores
int g_h_media_ref  = INVALID_HANDLE;   // media do tempo de referencia (tendencia)
int g_h_atr_ref  = INVALID_HANDLE;
int g_h_atr_op = INVALID_HANDLE;
int g_h_media_op = INVALID_HANDLE;     // media do tempo operacional (verificacao M15)
// KAIROS: tempos efetivos (copiados dos inputs na inicializacao)
ENUM_TIMEFRAMES g_tf_op  = PERIOD_M5;
ENUM_TIMEFRAMES g_tf_ref = PERIOD_H1;
// KAIROS: monitor de scalping (aproximado, reinicia com o EA). Lucro liquido das simulacoes fechadas.
double g_sc_liq_curto = 0.0;
double g_sc_liq_total = 0.0;
long   g_sc_n_curto   = 0;
long   g_sc_n_total   = 0;
double g_ult_dur_min  = 0.0;   // KAIROS: duracao do ultimo trade simulado fechado (min)

//==================================================================
// ENUMS E ESTRUTURAS DE ANALISE
//==================================================================
enum ENUM_TREND
{
   TREND_UP   = 1,
   TREND_DOWN = -1,
   TREND_RANGE = 0
};

enum ENUM_SIGNAL
{
   SIGNAL_NONE = 0,
   SIGNAL_BUY  = 1,
   SIGNAL_SELL = -1
};

struct AnalysisResult
{
   ENUM_TREND  trend;
   ENUM_SIGNAL signal;
   double      sl_estrutural;
   double      distancia_sl;
   double      atr_op;
   double      preco_entrada;
   // r4.3a: candidato a sombra, independente de haver sinal
   bool        has_shadow;
   int         sh_tipo;
   double      sh_entry;
   double      sh_sl;
   double      sh_atr;
};

// Fase 0: leitura do ultimo candle fechado do tempo operacional (sinal) e do anterior, nas duas direcoes.
struct Padroes
{
   bool   ok;
   double atr_op;
   double open_s;
   double high_s;
   double low_s;
   double close_s;
   double open_a;
   double high_a;
   double low_a;
   double close_a;
   double corpo;
   double tamanho_total;
   double sombra_inf;
   double sombra_sup;
   bool   body_up;
   bool   body_dn;
   bool   pin_buy_shape;
   bool   pin_sell_shape;
   bool   pin_buy;
   bool   pin_sell;
   bool   eng_buy;
   bool   eng_sell;
};

// Fase 0: valores brutos das verificacoes, independentes de flag e de direcao.
struct CtxVerif
{
   ENUM_TREND h4_trend;
   bool   dados_h4;
   double incl_norm;       // (EMA atual - EMA de N velas atras) / ATR do H4
   int    pers_buy;        // fechamentos seguidos do H4 acima da linha de decisao (maximo PERS_CAP)
   int    pers_sell;       // fechamentos seguidos do H4 abaixo da linha de decisao (maximo PERS_CAP)
   bool   dados_op;
   double close_op;
   double ema_op;
   double atr_op;
   double mop_dist;        // (fechamento M15 - media operacional) / ATR do tempo operacional
   bool   dados_atrrel;
   double atr_rel;         // ATR atual / media do ATR (ATR_REL_JANELA velas)
   string estrutura;       // topo1;topo2;fundo1;fundo2 (dado bruto, sem ok/falha)
};

// Fase 0: resultado de cada verificacao para uma direcao.
struct VerifDir
{
   bool zona_ok;
   bool incl_ok;
   bool pers_ok;
   bool mop_ok;
};

string g_asset_base      = "";
double g_atr_mult_sl     = 0.0;
double g_rr              = 0.0;
double g_tick_value_loss = 0.0;
double g_tick_size       = 0.0;
double g_lock_owned      = 0.0;
double g_comissao_usd_lote = 0.0; // r4.3d: comissao do simbolo, pela tabela explicita

//==================================================================
// LOG CSV (r4.3a: unificado + por simbolo, 5 tentativas)
//==================================================================
string SanitizeCSV(string s)
{
   StringReplace(s, ",", ";");
   StringReplace(s, "\r", " ");
   StringReplace(s, "\n", " ");
   return s;
}

string SymbolLogFile()
{
   return "Kairos_log_" + _Symbol + "_" + g_cfg_tag + ".csv";
}

// Escreve uma linha. Retorna false se nao conseguiu abrir o arquivo em 5 tentativas.
bool WriteCsvRow(const string fname, const string ts, const string modulo,
                 const string motivo, const string decisao,
                 const string lote_s, const string preco_s, const string erro)
{
   int h = INVALID_HANDLE;
   for(int t = 0; t < 5 && h == INVALID_HANDLE; t++)
   {
      h = FileOpen(fname, FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI, ',');
      if(h == INVALID_HANDLE) Sleep(50 * (1 << t));
   }
   if(h == INVALID_HANDLE) return false;

   FileSeek(h, 0, SEEK_END);
   if(FileSize(h) == 0)
      FileWrite(h, "timestamp", "ativo", "modulo", "motivo", "decisao",
                "lote_calculado", "preco_atual", "erro");

   FileWrite(h, ts, _Symbol, modulo, motivo, decisao, lote_s, preco_s, erro);
   FileClose(h);
   return true;
}

string   g_ult_seg   = "";        // painel: ultimo motivo SEG gravado
datetime g_ult_seg_t = 0;

void LogCSV(const string modulo, const string motivo, const string decisao,
            const double lote, const double preco, const string erro = "")
{
   string ts = TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS);
   string m  = SanitizeCSV(modulo);
   string mo = SanitizeCSV(motivo);
   string d  = SanitizeCSV(decisao);
   string lt = DoubleToString(lote, 8);
   string pr = DoubleToString(preco, _Digits);
   string er = SanitizeCSV(erro);
   if(modulo == "SEG") { g_ult_seg = mo + " (" + d + ") " + StringSubstr(er, 0, 80); g_ult_seg_t = TimeCurrent(); }

   if(!WriteCsvRow(NomeLogUnificado(), ts, m, mo, d, lt, pr, er)) g_log_perdido++;
   if(!WriteCsvRow(SymbolLogFile(), ts, m, mo, d, lt, pr, er)) g_log_perdido++;

   Print("[", ts, "] ", _Symbol, " | ", modulo, " | ", motivo, " | ", decisao, " | ", erro);
}

//------------------------------------------------------------------
// Fase 0: CSV de candidatos (separador ';', cabecalho na primeira linha)
//------------------------------------------------------------------
string CsvNum(const double x, const int d)
{
   string s = DoubleToString(x, d);
   if(InpCsvDecimalVirgula) StringReplace(s, ".", ",");
   return s;
}

string CandCsvPath()
{
   string nome = "Kairos_candidatos_" + _Symbol + "_" + g_cfg_tag + ".csv";
   if(StringLen(InpCsvPasta) > 0) return InpCsvPasta + "\\" + nome;
   return nome;
}

// Grava uma linha (ou so garante o cabecalho, se linha vazia). Retorna false se nao conseguiu abrir o arquivo.
bool CandCsvEscreve(const string linha)
{
   string path = CandCsvPath();
   int h = INVALID_HANDLE;
   for(int t = 0; t < 5 && h == INVALID_HANDLE; t++)
   {
      h = FileOpen(path, FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ);
      if(h == INVALID_HANDLE) Sleep(50 * (1 << t));
   }
   if(h == INVALID_HANDLE) return false;
   FileSeek(h, 0, SEEK_END);
   if(FileSize(h) == 0) FileWriteString(h, CSV_CAND_HEADER + "\r\n");
   if(StringLen(linha) > 0) FileWriteString(h, linha + "\r\n");
   FileClose(h);
   return true;
}

void CandGrava(const string linha)
{
   if(CandCsvEscreve(linha)) g_cs_gravadas++;
   else { g_cs_csv_falha++; Print("CSV_CANDIDATOS | falha ao gravar em ", CandCsvPath(), " erro=", GetLastError()); }
}

//==================================================================
// DESENHO NO GRAFICO
//==================================================================
string TradeObjName(const long id, const string suf) { return "RT_" + IntegerToString(id) + "_" + suf; }
void DeleteTradeObj(const string name) { if(ObjectFind(0, name) >= 0) ObjectDelete(0, name); }

void DrawOpenTrade(const int i)
{
   if(!InpDrawTrades) return;
   long id = g_state.sim_ticket_id[i]; int tipo = g_state.sim_ticket_tipo[i];
   datetime t0 = g_state.sim_ticket_data_abertura[i]; double pe = g_state.sim_ticket_preco_entrada[i];
   double sl = g_state.sim_ticket_sl[i]; double tp = g_state.sim_ticket_tp[i]; datetime t1 = TimeCurrent();

   string n_ent = TradeObjName(id, "ENT"); string n_sl = TradeObjName(id, "SL"); string n_tp = TradeObjName(id, "TP");
   DeleteTradeObj(n_ent); DeleteTradeObj(n_sl); DeleteTradeObj(n_tp);

   ENUM_OBJECT tipo_seta = (tipo == 1) ? OBJ_ARROW_BUY : OBJ_ARROW_SELL;
   color cor_seta = (tipo == 1) ? clrLime : clrRed;

   if(ObjectCreate(0, n_ent, tipo_seta, 0, t0, pe)) { ObjectSetInteger(0, n_ent, OBJPROP_COLOR, cor_seta); ObjectSetInteger(0, n_ent, OBJPROP_WIDTH, 2); }
   if(ObjectCreate(0, n_sl, OBJ_TREND, 0, t0, sl, t1, sl)) { ObjectSetInteger(0, n_sl, OBJPROP_COLOR, clrTomato); ObjectSetInteger(0, n_sl, OBJPROP_STYLE, STYLE_DASH); ObjectSetInteger(0, n_sl, OBJPROP_RAY_RIGHT, false); ObjectSetInteger(0, n_sl, OBJPROP_BACK, true); }
   if(ObjectCreate(0, n_tp, OBJ_TREND, 0, t0, tp, t1, tp)) { ObjectSetInteger(0, n_tp, OBJPROP_COLOR, clrDodgerBlue); ObjectSetInteger(0, n_tp, OBJPROP_STYLE, STYLE_DASH); ObjectSetInteger(0, n_tp, OBJPROP_RAY_RIGHT, false); ObjectSetInteger(0, n_tp, OBJPROP_BACK, true); }
   ChartRedraw(0);
}

void DrawCloseTrade(const long id, const datetime t0, const int tipo, const double pe, const double sl, const double tp, const double preco_saida, const string motivo, const double liquido)
{
   if(!InpDrawTrades) return;
   datetime t1 = TimeCurrent();
   string n_sl = TradeObjName(id, "SL"); string n_tp = TradeObjName(id, "TP"); string n_fim = TradeObjName(id, "FIM"); string n_txt = TradeObjName(id, "TXT");
   DeleteTradeObj(n_sl); DeleteTradeObj(n_tp);
   if(ObjectCreate(0, n_sl, OBJ_TREND, 0, t0, sl, t1, sl)) { ObjectSetInteger(0, n_sl, OBJPROP_COLOR, clrTomato); ObjectSetInteger(0, n_sl, OBJPROP_STYLE, STYLE_DASH); ObjectSetInteger(0, n_sl, OBJPROP_RAY_RIGHT, false); }
   if(ObjectCreate(0, n_tp, OBJ_TREND, 0, t0, tp, t1, tp)) { ObjectSetInteger(0, n_tp, OBJPROP_COLOR, clrDodgerBlue); ObjectSetInteger(0, n_tp, OBJPROP_STYLE, STYLE_DASH); ObjectSetInteger(0, n_tp, OBJPROP_RAY_RIGHT, false); }
   DeleteTradeObj(n_fim);
   ENUM_OBJECT tipo_fim = (motivo == "TP") ? OBJ_ARROW_CHECK : OBJ_ARROW_STOP;
   color cor_fim = (motivo == "TP") ? clrDodgerBlue : clrTomato;
   if(ObjectCreate(0, n_fim, tipo_fim, 0, t1, preco_saida)) ObjectSetInteger(0, n_fim, OBJPROP_COLOR, cor_fim);
   DeleteTradeObj(n_txt);
   if(ObjectCreate(0, n_txt, OBJ_TEXT, 0, t1, preco_saida))
   {
      string txt = "ID " + IntegerToString(id) + " " + motivo + " " + DoubleToString(liquido, 2) + " USD";
      ObjectSetString(0, n_txt, OBJPROP_TEXT, txt); ObjectSetString(0, n_txt, OBJPROP_FONT, "Arial");
      ObjectSetInteger(0, n_txt, OBJPROP_FONTSIZE, 8); ObjectSetInteger(0, n_txt, OBJPROP_COLOR, (liquido >= 0.0) ? clrLime : clrRed);
   }
   ChartRedraw(0);
}

void RedrawOpenTrades() { if(InpDrawTrades) for(int i = 0; i < g_state.n_tickets_simulados; i++) DrawOpenTrade(i); }

double ValorPorPontoCorreto(const string sym, bool &ok);

// v1.4 (D18): valor por unidade de preco por lote para a simulacao, pelo OrderCalcProfit.
// Se falhar, usa o ultimo valor valido deste simbolo e avisa no log (no maximo 1 aviso por minuto).
// Sem valor atual nem anterior: ok = false. O chamador nao fecha trade nem cobra swap nesse tick.
double g_vpp_cache = 0.0;
datetime g_vpp_log_t = 0;
double VppSimulacao(bool &ok)
{
   bool ok_now = false;
   double v = ValorPorPontoCorreto(_Symbol, ok_now);
   if(ok_now) { g_vpp_cache = v; ok = true; return v; }
   if(g_vpp_cache > 0.0)
   {
      if(TimeCurrent() - g_vpp_log_t >= 60)
      {
         g_vpp_log_t = TimeCurrent();
         LogCSV("SEG", "simulacao", "aviso", 0, 0, "MOTIVO: OrderCalcProfit falhou na simulacao; usando ultimo valor valido " + DoubleToString(g_vpp_cache, 4));
      }
      ok = true;
      return g_vpp_cache;
   }
   ok = false;
   if(TimeCurrent() - g_vpp_log_t >= 60)
   {
      g_vpp_log_t = TimeCurrent();
      LogCSV("SEG", "simulacao", "bloqueado", 0, 0, "MOTIVO: OrderCalcProfit falhou na simulacao; sem valor anterior");
   }
   return 0.0;
}

//==================================================================
// MODULO 10: SWAP
//==================================================================
datetime NextRolloverAfter(const datetime t)
{
   MqlDateTime dt; TimeToStruct(t, dt); dt.hour = InpRolloverHour; dt.min = 0; dt.sec = 0;
   datetime cand = StructToTime(dt); if(cand <= t) cand += 86400; return cand;
}
bool IsTripleRollover(const datetime roll) { MqlDateTime dt; TimeToStruct(roll, dt); return (dt.day_of_week == (int)SymbolInfoInteger(_Symbol, SYMBOL_SWAP_ROLLOVER3DAYS)); }
bool IsWeekendRollover(const datetime roll) { MqlDateTime dt; TimeToStruct(roll, dt); return (dt.day_of_week == 0 || dt.day_of_week == 6); }
bool SwapModeSupported()
{
   long mode = SymbolInfoInteger(_Symbol, SYMBOL_SWAP_MODE);
   return (mode == SYMBOL_SWAP_MODE_DISABLED || mode == SYMBOL_SWAP_MODE_POINTS || mode == SYMBOL_SWAP_MODE_CURRENCY_SYMBOL || mode == SYMBOL_SWAP_MODE_INTEREST_CURRENT);
}
double SwapUsdPerLot(const double sw)
{
   long mode = SymbolInfoInteger(_Symbol, SYMBOL_SWAP_MODE);
   if(mode == SYMBOL_SWAP_MODE_DISABLED) return 0.0;
   if(mode == SYMBOL_SWAP_MODE_POINTS)
   {
      bool ok_sw = false; double vpp = VppSimulacao(ok_sw);
      if(!ok_sw) return 0.0;
      return sw * SymbolInfoDouble(_Symbol, SYMBOL_POINT) * vpp;
   }
   if(mode == SYMBOL_SWAP_MODE_CURRENCY_SYMBOL) return sw;
   if(mode == SYMBOL_SWAP_MODE_INTEREST_CURRENT)
   {
      // v1.6.2: sw = taxa anual em % sobre o nocional (preco x valor por unidade por lote).
      // Diario = nocional_USD x taxa% / 365. Sinal preservado (taxa negativa = custo).
      // HIPOTESE A VALIDAR: base de 365 dias e conferencia contra o swap cobrado no extrato.
      bool ok_j = false; double vpp_j = VppSimulacao(ok_j);
      if(!ok_j) return 0.0;
      double px_j = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      double nocional_usd_lote = px_j * vpp_j;
      return nocional_usd_lote * sw / 100.0 / SWAP_DIAS_ANO;
   }
   return 0.0;
}
void LogSwapInfo()
{
   double sl = SymbolInfoDouble(_Symbol, SYMBOL_SWAP_LONG); double ss = SymbolInfoDouble(_Symbol, SYMBOL_SWAP_SHORT);
   long mode = SymbolInfoInteger(_Symbol, SYMBOL_SWAP_MODE); long tri = SymbolInfoInteger(_Symbol, SYMBOL_SWAP_ROLLOVER3DAYS);
   LogCSV("M10", "swap_info", "info", 0, 0, "mode=" + IntegerToString(mode) + " long=" + DoubleToString(sl, 4) + " short=" + DoubleToString(ss, 4) + " triplo_dow=" + IntegerToString(tri) + " rollover_h=" + IntegerToString(InpRolloverHour) + " usd_lote_long=" + DoubleToString(SwapUsdPerLot(sl), 4) + " usd_lote_short=" + DoubleToString(SwapUsdPerLot(ss), 4) + " sem_fds=on filtro=" + (InpSwapFilter ? "on" : "off"));
}

//==================================================================
// MODULO 9: PERSISTENCIA (sem alteracao em relacao ao r4.2)
//==================================================================
string DayKey(const datetime t) { return TimeToString(t, TIME_DATE); }
datetime StartOfServerDay() { MqlDateTime dt; TimeToStruct(TimeCurrent(), dt); dt.hour = 0; dt.min = 0; dt.sec = 0; return StructToTime(dt); }

bool ScanHistoryMagic(const long magic, const datetime desde, double &lucro_total, double &lucro_desde, int &entradas_desde)
{
   lucro_total = 0.0; lucro_desde = 0.0; entradas_desde = 0;
   if(!HistorySelect(0, TimeCurrent())) return false;
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
   {
      ulong tk = HistoryDealGetTicket(i); if(tk == 0) continue;
      if(HistoryDealGetInteger(tk, DEAL_MAGIC) != magic) continue;
      datetime t = (datetime)HistoryDealGetInteger(tk, DEAL_TIME);
      ENUM_DEAL_ENTRY entry = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(tk, DEAL_ENTRY);
      if(entry == DEAL_ENTRY_IN) { if(t >= desde) entradas_desde++; continue; }
      if(entry == DEAL_ENTRY_OUT || entry == DEAL_ENTRY_OUT_BY)
      {
         double pnl = HistoryDealGetDouble(tk, DEAL_PROFIT) + HistoryDealGetDouble(tk, DEAL_COMMISSION) + HistoryDealGetDouble(tk, DEAL_SWAP);
         lucro_total += pnl; if(t >= desde) lucro_desde += pnl;
      }
   }
   return true;
}

int CountOpenPositionsMagic(const long magic)
{
   int n = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--) { ulong tk = PositionGetTicket(i); if(tk == 0) continue; if(PositionGetInteger(POSITION_MAGIC) == magic) n++; }
   return n;
}

// v1.3 (D15): contagem de posicoes do magic em um simbolo especifico (sobrecarga)
int CountOpenPositionsMagic(const long magic, const string sym)
{
   int n = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i); if(tk == 0) continue;
      if(PositionGetInteger(POSITION_MAGIC) != magic) continue;
      if(PositionGetString(POSITION_SYMBOL) != sym) continue;
      n++;
   }
   return n;
}

string BoolStr(const bool b) { return b ? "true" : "false"; }
string JKeyStr(const string k, const string v) { return "  \"" + k + "\": \"" + v + "\",\n"; }
string JKeyRaw(const string k, const string v) { return "  \"" + k + "\": " + v + ",\n"; }
string JKeyStrLast(const string k, const string v) { return "  \"" + k + "\": \"" + v + "\"\n"; } // ultima chave: SEM virgula
bool JsonHasKey(const string json, const string key) { return StringFind(json, "\"" + key + "\"") >= 0; }

string JsonGetScalar(const string json, const string key)
{
   string pat = "\"" + key + "\""; int p = StringFind(json, pat); if(p < 0) return "";
   p = StringFind(json, ":", p + StringLen(pat)); if(p < 0) return "";
   string rest = StringSubstr(json, p + 1); StringTrimLeft(rest); if(StringLen(rest) == 0) return "";
   if(StringGetCharacter(rest, 0) == '"') { int q = StringFind(rest, "\"", 1); if(q < 0) return ""; return StringSubstr(rest, 1, q - 1); }
   int end = StringLen(rest); int c;
   c = StringFind(rest, ","); if(c >= 0 && c < end) end = c;
   c = StringFind(rest, "}"); if(c >= 0 && c < end) end = c;
   c = StringFind(rest, "]"); if(c >= 0 && c < end) end = c;
   string v = StringSubstr(rest, 0, end); StringTrimLeft(v); StringTrimRight(v); return v;
}

bool JsonGetLongArray(const string json, const string key, long &out[], int &n)
{
   n = 0; ArrayResize(out, 0); string pat = "\"" + key + "\""; int p = StringFind(json, pat); if(p < 0) return false;
   int s = StringFind(json, "[", p); if(s < 0) return false; int e = StringFind(json, "]", s); if(e < 0) return false;
   string inner = StringSubstr(json, s + 1, e - s - 1); string parts[]; int cnt = StringSplit(inner, ',', parts);
   for(int i = 0; i < cnt; i++) { string t = parts[i]; StringTrimLeft(t); StringTrimRight(t); if(StringLen(t) == 0) continue; ArrayResize(out, n + 1); out[n] = StringToInteger(t); n++; }
   return true;
}
bool JsonGetDoubleArray(const string json, const string key, double &out[], int &n)
{
   n = 0; ArrayResize(out, 0); string pat = "\"" + key + "\""; int p = StringFind(json, pat); if(p < 0) return false;
   int s = StringFind(json, "[", p); if(s < 0) return false; int e = StringFind(json, "]", s); if(e < 0) return false;
   string inner = StringSubstr(json, s + 1, e - s - 1); string parts[]; int cnt = StringSplit(inner, ',', parts);
   for(int i = 0; i < cnt; i++) { string t = parts[i]; StringTrimLeft(t); StringTrimRight(t); if(StringLen(t) == 0) continue; ArrayResize(out, n + 1); out[n] = StringToDouble(t); n++; }
   return true;
}
bool JsonGetIntArray(const string json, const string key, int &out[], int &n)
{
   n = 0; ArrayResize(out, 0); string pat = "\"" + key + "\""; int p = StringFind(json, pat); if(p < 0) return false;
   int s = StringFind(json, "[", p); if(s < 0) return false; int e = StringFind(json, "]", s); if(e < 0) return false;
   string inner = StringSubstr(json, s + 1, e - s - 1); string parts[]; int cnt = StringSplit(inner, ',', parts);
   for(int i = 0; i < cnt; i++) { string t = parts[i]; StringTrimLeft(t); StringTrimRight(t); if(StringLen(t) == 0) continue; ArrayResize(out, n + 1); out[n] = (int)StringToInteger(t); n++; }
   return true;
}

double SimFloatingPnl();
bool LockAcquireEspera(const int tentativas, const int pausa_ms);   // v1.6.2
void StateClear(RoboState &s);
// ---- r4.3e P1: JSON do simbolo (9.2.1) ----
string SimFileName()   { return "Kairos_sim_" + g_asset_base + "_" + g_cfg_tag + ".json"; }
string SimTmpName()    { return "Kairos_sim_" + g_asset_base + "_" + g_cfg_tag + ".tmp"; }

string StateToSymJson(const RoboState &s)
{
   string j = "{\n";
   j += JKeyRaw("schema_version", IntegerToString(s.schema_version));
   j += JKeyStr("symbol", g_asset_base);
   j += JKeyRaw("modo_dryrun", BoolStr(s.modo_dryrun));
   j += JKeyRaw("sim_balance", DoubleToString(s.sim_balance, 8));
   j += JKeyRaw("sim_equity", DoubleToString(s.sim_equity, 8));
   j += JKeyRaw("sim_initial_balance", DoubleToString(s.sim_initial_balance, 8));
   j += JKeyRaw("sim_next_id", IntegerToString(s.sim_next_id));
   j += JKeyRaw("trades_hoje", IntegerToString(s.trades_hoje));
   j += JKeyRaw("lucro_realizado_dia", DoubleToString(s.lucro_realizado_dia, 8));
   j += JKeyRaw("lucro_realizado_total", DoubleToString(s.lucro_realizado_total, 8));
   j += JKeyRaw("data_inicio_dia", "\"" + s.data_inicio_dia_sim + "\"");
   j += JKeyRaw("equity_inicio_dia", DoubleToString(s.equity_inicio_dia_sim, 8));
   j += JKeyRaw("BLOCK_TRADING", BoolStr(s.block_trading));
   j += JKeyStr("motivo_bloqueio", s.motivo_bloqueio);
   j += "  \"tickets_simulados\": ["; for(int i = 0; i < s.n_tickets_simulados; i++) { if(i > 0) j += ", "; j += IntegerToString(s.tickets_simulados[i]); } j += "],\n";
   j += "  \"sim_ticket_id\": ["; for(int i = 0; i < s.n_tickets_simulados; i++) { if(i > 0) j += ", "; j += IntegerToString(s.sim_ticket_id[i]); } j += "],\n";
   j += "  \"sim_ticket_preco_entrada\": ["; for(int i = 0; i < s.n_tickets_simulados; i++) { if(i > 0) j += ", "; j += DoubleToString(s.sim_ticket_preco_entrada[i], 8); } j += "],\n";
   j += "  \"sim_ticket_sl\": ["; for(int i = 0; i < s.n_tickets_simulados; i++) { if(i > 0) j += ", "; j += DoubleToString(s.sim_ticket_sl[i], 8); } j += "],\n";
   j += "  \"sim_ticket_tp\": ["; for(int i = 0; i < s.n_tickets_simulados; i++) { if(i > 0) j += ", "; j += DoubleToString(s.sim_ticket_tp[i], 8); } j += "],\n";
   j += "  \"sim_ticket_lote\": ["; for(int i = 0; i < s.n_tickets_simulados; i++) { if(i > 0) j += ", "; j += DoubleToString(s.sim_ticket_lote[i], 8); } j += "],\n";
   j += "  \"sim_ticket_tipo\": ["; for(int i = 0; i < s.n_tickets_simulados; i++) { if(i > 0) j += ", "; j += IntegerToString(s.sim_ticket_tipo[i]); } j += "],\n";
   j += "  \"sim_ticket_data_abertura\": ["; for(int i = 0; i < s.n_tickets_simulados; i++) { if(i > 0) j += ", "; j += IntegerToString((long)s.sim_ticket_data_abertura[i]); } j += "],\n";
   j += "  \"sim_ticket_next_roll\": ["; for(int i = 0; i < s.n_tickets_simulados; i++) { if(i > 0) j += ", "; j += IntegerToString(s.sim_ticket_next_roll[i]); } j += "],\n";
   j += "  \"sim_ticket_noites\": ["; for(int i = 0; i < s.n_tickets_simulados; i++) { if(i > 0) j += ", "; j += IntegerToString(s.sim_ticket_noites[i]); } j += "],\n";
   j += "  \"sim_ticket_triplo\": ["; for(int i = 0; i < s.n_tickets_simulados; i++) { if(i > 0) j += ", "; j += IntegerToString(s.sim_ticket_triplo[i]); } j += "],\n";
   j += "  \"sim_ticket_swap_usd\": ["; for(int i = 0; i < s.n_tickets_simulados; i++) { if(i > 0) j += ", "; j += DoubleToString(s.sim_ticket_swap_usd[i], 8); } j += "],\n";
   j += "  \"tickets_reais\": ["; for(int i = 0; i < s.n_tickets_reais; i++) { if(i > 0) j += ", "; j += IntegerToString(s.tickets_reais[i]); } j += "],\n";
   j += JKeyStr("last_update_timestamp", s.last_update_timestamp);
   j += JKeyStr("instance_id", s.instance_id);
   j += JKeyStr("sim_owner_instance_id", s.sim_owner_instance_id);   // D22
   j += JKeyRaw("pnl_flutuante", DoubleToString(SimFloatingPnl(), 8));
   j += "  \"preco_marcacao\": " + DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_BID), _Digits) + "\n";
   j += "}\n";
   return j;
}

// ---- r4.3e P1: JSON da conta (9.2.2, Decisoes A e B): sem sim_balance agregado ----
string StateToAccJson(const RoboState &s)
{
   string j = "{\n";
   j += JKeyRaw("schema_version", IntegerToString(s.schema_version));
   j += JKeyRaw("account_login", IntegerToString(s.account_login));
   j += JKeyRaw("modo_dryrun", BoolStr(s.modo_dryrun));
   j += JKeyRaw("saldo_inicial_conta", DoubleToString(s.saldo_inicial_conta, 8));
   j += JKeyRaw("saldo_base_simulacao", DoubleToString(s.saldo_base_simulacao, 8));
   j += JKeyRaw("pico_equity", DoubleToString(s.pico_equity, 8));
   j += JKeyRaw("data_inicio_dia_conta", "\"" + s.data_inicio_dia + "\"");
   j += JKeyRaw("equity_inicio_dia_conta", DoubleToString(s.equity_inicio_dia, 8));
   j += JKeyRaw("BLOCK_TRADING_conta", BoolStr(s.block_trading));
   j += JKeyStr("motivo_bloqueio_conta", s.motivo_bloqueio);
   j += JKeyRaw("base_dia_conta", DoubleToString(s.equity_inicio_dia, 8));
   j += JKeyStr("instancia_" + g_asset_base, s.instance_id);
   j += JKeyStr("last_update_timestamp_" + g_asset_base, s.last_update_timestamp);
   j += "  \"sim_owner_instance_id\": \"" + s.sim_owner_instance_id + "\"\n";
   j += "}\n";
   return j;
}

// Parse do arquivo do simbolo. Campos de conta nao sao lidos aqui.
bool ParseSymJson(const string json, RoboState &s)
{
   if(!JsonHasKey(json, "sim_balance") || StringFind(json, "}") < 0) return false;
   s.sim_balance = StringToDouble(JsonGetScalar(json, "sim_balance"));
   s.sim_equity = StringToDouble(JsonGetScalar(json, "sim_equity"));
   s.sim_initial_balance = StringToDouble(JsonGetScalar(json, "sim_initial_balance"));
   if(s.sim_initial_balance <= 0.0) s.sim_initial_balance = s.sim_balance;   // legado sem o campo
   s.sim_owner_instance_id = JsonGetScalar(json, "sim_owner_instance_id");   // D22: dono por simbolo
   s.last_update_timestamp = JsonGetScalar(json, "last_update_timestamp");
   s.sim_next_id = StringToInteger(JsonGetScalar(json, "sim_next_id"));
   s.trades_hoje = (int)StringToInteger(JsonGetScalar(json, "trades_hoje"));
   s.lucro_realizado_dia = StringToDouble(JsonGetScalar(json, "lucro_realizado_dia"));
   s.lucro_realizado_total = StringToDouble(JsonGetScalar(json, "lucro_realizado_total"));
   s.data_inicio_dia_sim = JsonGetScalar(json, "data_inicio_dia");
   s.equity_inicio_dia_sim = StringToDouble(JsonGetScalar(json, "equity_inicio_dia"));
   long tmp[]; int n = 0;
   if(!JsonGetLongArray(json, "sim_ticket_id", tmp, n) || n > MAX_TICKETS) return false;
   s.n_tickets_simulados = n;
   for(int i = 0; i < n; i++) s.sim_ticket_id[i] = tmp[i];
   double d[]; int nd = 0;
   if(JsonGetDoubleArray(json, "sim_ticket_preco_entrada", d, nd) && nd == n) for(int i = 0; i < n; i++) s.sim_ticket_preco_entrada[i] = d[i];
   if(JsonGetDoubleArray(json, "sim_ticket_sl", d, nd) && nd == n) for(int i = 0; i < n; i++) s.sim_ticket_sl[i] = d[i];
   if(JsonGetDoubleArray(json, "sim_ticket_tp", d, nd) && nd == n) for(int i = 0; i < n; i++) s.sim_ticket_tp[i] = d[i];
   if(JsonGetDoubleArray(json, "sim_ticket_lote", d, nd) && nd == n) for(int i = 0; i < n; i++) s.sim_ticket_lote[i] = d[i];
   int ti[];
   if(JsonGetIntArray(json, "sim_ticket_tipo", ti, nd) && nd == n) for(int i = 0; i < n; i++) s.sim_ticket_tipo[i] = ti[i];
   long tdt[];
   if(JsonGetLongArray(json, "sim_ticket_data_abertura", tdt, nd) && nd == n) for(int i = 0; i < n; i++) s.sim_ticket_data_abertura[i] = (datetime)tdt[i];
   long troll[];
   if(JsonGetLongArray(json, "sim_ticket_next_roll", troll, nd) && nd == n) for(int i = 0; i < n; i++) s.sim_ticket_next_roll[i] = troll[i];
   else for(int i = 0; i < n; i++) s.sim_ticket_next_roll[i] = (long)NextRolloverAfter(s.sim_ticket_data_abertura[i]);
   if(JsonGetIntArray(json, "sim_ticket_noites", ti, nd) && nd == n) for(int i = 0; i < n; i++) s.sim_ticket_noites[i] = ti[i];
   if(JsonGetIntArray(json, "sim_ticket_triplo", ti, nd) && nd == n) for(int i = 0; i < n; i++) s.sim_ticket_triplo[i] = ti[i];
   if(JsonGetDoubleArray(json, "sim_ticket_swap_usd", d, nd) && nd == n) for(int i = 0; i < n; i++) s.sim_ticket_swap_usd[i] = d[i];
   long tr[];
   if(JsonGetLongArray(json, "tickets_reais", tr, nd) && nd <= MAX_TICKETS) { s.n_tickets_reais = nd; for(int i = 0; i < nd; i++) s.tickets_reais[i] = tr[i]; }
   if(s.sim_next_id < 1) s.sim_next_id = 1;
   return true;
}

// Parse do arquivo da conta. Campos de simulacao nao sao lidos aqui.
bool ParseAccJson(const string json, RoboState &s)
{
   if(!JsonHasKey(json, "pico_equity") || !JsonHasKey(json, "BLOCK_TRADING_conta") || StringFind(json, "}") < 0) return false;
   if((int)StringToInteger(JsonGetScalar(json, "schema_version")) != SCHEMA_VERSION) return false;
   s.account_login = StringToInteger(JsonGetScalar(json, "account_login"));
   s.modo_dryrun = (JsonGetScalar(json, "modo_dryrun") == "true");
   s.saldo_inicial_conta = StringToDouble(JsonGetScalar(json, "saldo_inicial_conta"));
   s.saldo_base_simulacao = StringToDouble(JsonGetScalar(json, "saldo_base_simulacao"));
   if(s.saldo_base_simulacao <= 0.0) s.saldo_base_simulacao = s.saldo_inicial_conta;   // legado
   s.pico_equity = StringToDouble(JsonGetScalar(json, "pico_equity"));
   s.data_inicio_dia = JsonGetScalar(json, "data_inicio_dia_conta");
   s.equity_inicio_dia = StringToDouble(JsonGetScalar(json, "equity_inicio_dia_conta"));
   s.block_trading = (JsonGetScalar(json, "BLOCK_TRADING_conta") == "true");
   s.motivo_bloqueio = JsonGetScalar(json, "motivo_bloqueio_conta");
   s.sim_owner_instance_id = JsonGetScalar(json, "sim_owner_instance_id");
   return true;
}


void StateClear(RoboState &s)
{
   s.schema_version = SCHEMA_VERSION; s.account_login = 0; s.modo_dryrun = true; s.saldo_inicial_conta = 0.0;
   s.lucro_realizado_total_inicial = 0.0; s.lucro_realizado_total = 0.0; s.pico_equity = 0.0; s.equity_inicio_dia = 0.0;
   s.data_inicio_dia = ""; s.data_inicio_dia_sim = ""; s.equity_inicio_dia_sim = 0.0; s.trades_hoje = 0; s.lucro_realizado_dia = 0.0; s.block_trading = false; s.motivo_bloqueio = "";
   s.n_tickets_reais = 0; s.n_tickets_simulados = 0; s.last_update_timestamp = ""; s.instance_id = ""; s.sim_owner_instance_id = "";
   s.sim_balance = 0.0; s.sim_equity = 0.0; s.sim_initial_balance = 0.0; s.saldo_base_simulacao = 0.0; s.sim_next_id = 1;
   ArrayInitialize(s.tickets_reais, 0); ArrayInitialize(s.tickets_simulados, 0); ArrayInitialize(s.sim_ticket_id, 0);
   ArrayInitialize(s.sim_ticket_preco_entrada, 0.0); ArrayInitialize(s.sim_ticket_sl, 0.0); ArrayInitialize(s.sim_ticket_tp, 0.0);
   ArrayInitialize(s.sim_ticket_lote, 0.0); ArrayInitialize(s.sim_ticket_tipo, 0); ArrayInitialize(s.sim_ticket_data_abertura, 0);
   ArrayInitialize(s.sim_ticket_next_roll, 0); ArrayInitialize(s.sim_ticket_noites, 0); ArrayInitialize(s.sim_ticket_triplo, 0); ArrayInitialize(s.sim_ticket_swap_usd, 0.0);
}



bool ReadTextFile(const string name, string &out)
{
   out = ""; int h = FileOpen(name, FILE_READ | FILE_BIN); if(h == INVALID_HANDLE) return false;
   long sz = (long)FileSize(h); uchar buf[]; ArrayResize(buf, (int)sz); if(sz > 0) FileReadArray(h, buf, 0, (int)sz);
   FileClose(h); out = CharArrayToString(buf, 0, (int)sz); return true;
}
bool WriteRawFile(const string name, const string text)
{
   int h = FileOpen(name, FILE_WRITE | FILE_TXT | FILE_ANSI); if(h == INVALID_HANDLE) return false;
   uint written = FileWriteString(h, text); FileClose(h); return (written > 0);
}
bool WriteJsonAtomic(const string fin, const string ftmp, const string json)
{
   if(!WriteRawFile(ftmp, json)) return false;
   string chk = "";
   if(!ReadTextFile(ftmp, chk) || StringFind(chk, "schema_version") < 0 || StringFind(chk, "}") < 0)
   { FileDelete(ftmp); return false; }
   if(!WriteRawFile(fin, json)) return false;
   FileDelete(ftmp);
   return true;
}

bool StateCreate(RoboState &s)
{
   StateClear(s); datetime inicio_dia = StartOfServerDay(); double lucro_total = 0.0, lucro_dia = 0.0; int entradas_dia = 0;
   bool hist_ok = ScanHistoryMagic(InpMagicNumber, inicio_dia, lucro_total, lucro_dia, entradas_dia);
   s.account_login = AccountInfoInteger(ACCOUNT_LOGIN); s.modo_dryrun = InpDryRun; s.saldo_inicial_conta = AccountInfoDouble(ACCOUNT_BALANCE);
   s.lucro_realizado_total_inicial = lucro_total; s.lucro_realizado_total = lucro_total; s.pico_equity = AccountInfoDouble(ACCOUNT_BALANCE);
   s.equity_inicio_dia = s.modo_dryrun ? s.saldo_inicial_conta : AccountInfoDouble(ACCOUNT_EQUITY); s.data_inicio_dia = DayKey(TimeCurrent()); s.trades_hoje = entradas_dia;
   s.lucro_realizado_dia = lucro_dia; s.last_update_timestamp = TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS); s.instance_id = g_my_instance_id;
   s.saldo_base_simulacao = s.saldo_inicial_conta;   // D17: base unica = saldo real da conta
   s.sim_balance = s.saldo_base_simulacao; s.sim_initial_balance = s.saldo_base_simulacao;
   s.sim_equity = s.sim_balance; s.sim_next_id = 1; s.sim_owner_instance_id = "";
   s.data_inicio_dia_sim = s.data_inicio_dia; s.equity_inicio_dia_sim = s.sim_balance;
   if(!hist_ok) { s.block_trading = true; s.motivo_bloqueio = "reconciliacao"; LogCSV("M9", "criacao_json", "bloqueado", 0, 0, "HistorySelect falhou"); return true; }
   if(CountOpenPositionsMagic(InpMagicNumber) > 0) { s.block_trading = true; s.motivo_bloqueio = "reconciliacao"; LogCSV("M9", "criacao_json", "bloqueado", 0, 0, "posicoes abertas do magic sem JSON"); }
   return true;
}

bool LoadStateFromDisk(RoboState &d)
{
   StateClear(d);
   string a = "";
   if(!FileIsExist(NomeStateFile()) || !ReadTextFile(NomeStateFile(), a)) return false;
   if(!ParseAccJson(a, d)) return false;
   string b = "";
   if(FileIsExist(SimFileName()) && ReadTextFile(SimFileName(), b)) ParseSymJson(b, d);
   return true;
}

// r4.3e P1 (decisoes 1, 2, 3): soma dos sim_balance dos arquivos de simbolo PRESENTES.
// Cache de 5 s para os arquivos de outros simbolos; o simbolo proprio e sempre da memoria.
string g_agg_nomes[]; double g_agg_sb[]; double g_agg_pf[]; double g_agg_si[]; int g_agg_n = 0; datetime g_agg_t = 0;
// D17 (v1.3.2): contabilidade centralizada em DryRun.
// total_sim   = saldo_base_simulacao + soma(sim_balance - sim_initial_balance) de cada simbolo
// total_float = total_sim + soma(pnl_flutuante) de cada simbolo
// Cada simbolo usa o proprio sim_balance para o lote; o agregado usa so o resultado (delta).
// D23 (v1.6): contabilidade centralizada em DryRun, com simbolos LIDOS DO DISCO.
// Varre Kairos_sim_*.json da pasta MQL5\Files. Batimento com mais de 300 s = simbolo parado, ignorado.
// Varre apenas arquivos da MESMA configuracao (tag): testes com outro tempo, banda ou flags nao se misturam.
// total_sim   = saldo_base_simulacao + soma(sim_balance - sim_initial_balance) de cada simbolo ativo
// total_float = total_sim + soma(pnl_flutuante)
void AggregateSimBalance(double &total_sim, double &total_float, int &n_presentes)
{
   string prefixo = "Kairos_sim_";
   if(TimeCurrent() - g_agg_t >= 5)
   {
      g_agg_n = 0;
      ArrayResize(g_agg_nomes, 0); ArrayResize(g_agg_sb, 0); ArrayResize(g_agg_pf, 0); ArrayResize(g_agg_si, 0);
      string nome_arq = "";
      string sufixo = "_" + g_cfg_tag + ".json";
      long h = FileFindFirst(prefixo + "*" + sufixo, nome_arq);
      if(h != INVALID_HANDLE)
      {
         do
         {
            string sym = StringSubstr(nome_arq, StringLen(prefixo), StringLen(nome_arq) - StringLen(prefixo) - StringLen(sufixo));
            if(sym != g_asset_base)   // o proprio simbolo vem sempre da memoria
            {
               string t = "";
               if(ReadTextFile(nome_arq, t))
               {
                  datetime ts = StringToTime(JsonGetScalar(t, "last_update_timestamp"));
                  if(ts > 0 && (TimeCurrent() - ts) <= 300)
                  {
                     int k = g_agg_n;
                     ArrayResize(g_agg_nomes, k + 1); ArrayResize(g_agg_sb, k + 1);
                     ArrayResize(g_agg_pf, k + 1);    ArrayResize(g_agg_si, k + 1);
                     g_agg_nomes[k] = sym;
                     g_agg_sb[k] = StringToDouble(JsonGetScalar(t, "sim_balance"));
                     g_agg_si[k] = StringToDouble(JsonGetScalar(t, "sim_initial_balance"));
                     g_agg_pf[k] = StringToDouble(JsonGetScalar(t, "pnl_flutuante"));
                     g_agg_n++;
                  }
               }
            }
         } while(FileFindNext(h, nome_arq));
         FileFindClose(h);
      }
      g_agg_t = TimeCurrent();
   }

   double delta_sum = g_state.sim_balance - g_state.sim_initial_balance;
   double float_sum = SimFloatingPnl();
   n_presentes = 1;
   for(int k = 0; k < g_agg_n; k++)
   {
      delta_sum += g_agg_sb[k] - g_agg_si[k];
      float_sum += g_agg_pf[k];
      n_presentes++;
   }
   total_sim   = g_state.saldo_base_simulacao + delta_sum;
   total_float = total_sim + float_sum;
}

void LockEnsureExists() { if(!GlobalVariableCheck(LOCK_NAME)) GlobalVariableSet(LOCK_NAME, 0.0); }
bool LockAcquire()
{
   if(g_lock_owned > 0.0) return true; LockEnsureExists(); double now = (double)TimeGMT();
   if(GlobalVariableSetOnCondition(LOCK_NAME, now, 0.0)) { g_lock_owned = now; return true; }
   double held = GlobalVariableGet(LOCK_NAME);
   if(held > 0.0 && (now - held) > InpLockTimeoutSec) { if(GlobalVariableSetOnCondition(LOCK_NAME, now, held)) { LogCSV("M9", "lock_orfao", "liberado", 0, 0, "instance=" + g_my_instance_id + " idade_s=" + DoubleToString(now - held, 0)); g_lock_owned = now; return true; } }
   return false;
}
void LockRelease()
{
   if(g_lock_owned <= 0.0) return;
   if(!GlobalVariableSetOnCondition(LOCK_NAME, 0.0, g_lock_owned)) LogCSV("M9", "lock_perdido", "alerta", 0, 0, "instance=" + g_my_instance_id + " lock quebrado");
   g_lock_owned = 0.0;
}

int BlockRank(const string m)
{
   if(m == "manual") return 5; if(m == "total") return 4;
   if(m == "reconciliacao" || m == "json_invalido" || m == "escrita_concorrente" || m == "lock_falha") return 3;
   if(m == "diario") return 2; return 0;
}

void MergeAccount(RoboState &mem, const RoboState &disk)
{
   mem.saldo_inicial_conta = disk.saldo_inicial_conta;
   mem.saldo_base_simulacao = disk.saldo_base_simulacao;
   mem.pico_equity = MathMax(mem.pico_equity, disk.pico_equity);
   if(disk.data_inicio_dia > mem.data_inicio_dia)
   { mem.data_inicio_dia = disk.data_inicio_dia; mem.equity_inicio_dia = disk.equity_inicio_dia; }
   // D22: o dono da simulacao e por simbolo (JSON do simbolo); o campo da conta e so informativo
   bool disk_bloq = disk.block_trading;
   if(disk_bloq && disk.motivo_bloqueio == "diario" && disk.data_inicio_dia != mem.data_inicio_dia) disk_bloq = false;
   int rank_mem = mem.block_trading ? BlockRank(mem.motivo_bloqueio) : 0;
   int rank_disk = disk_bloq ? BlockRank(disk.motivo_bloqueio) : 0;
   if(rank_disk > rank_mem) { mem.block_trading = true; mem.motivo_bloqueio = disk.motivo_bloqueio; }
}

bool SaveState()
{
   if(!g_persist_enabled) return false;
   bool we_locked = (g_lock_owned <= 0.0);
   // v1.6.2: espera curta (~0,5 s) antes de adiar; SaveState roda no OnTick, por isso nao espera mais
   if(!LockAcquireEspera(10, 50)) { g_save_pending = true; LogCSV("M9", "save_adiado", "aguardando_lock", 0, 0, "instance=" + g_my_instance_id); return false; }
   if(FileIsExist(NomeStateFile()))
   {
      string raw = ""; RoboState disk;
      if(!ReadTextFile(NomeStateFile(), raw) || !ParseAccJson(raw, disk))
      {
         g_state.block_trading = true; g_state.motivo_bloqueio = "json_invalido"; g_persist_enabled = false;
         LogCSV("M9", "escrita_json", "bloqueado", 0, 0, "arquivo da conta corrompido; nao sobrescrito");
         if(we_locked) LockRelease();
         return false;
      }
      MergeAccount(g_state, disk);
   }
   g_state.last_update_timestamp = TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS);
   g_state.instance_id = g_my_instance_id;
   bool ok_conta = WriteJsonAtomic(NomeStateFile(), NomeStateTmp(), StateToAccJson(g_state));
   // D22: outra instancia nao grava o JSON do simbolo (evita sobrescrever o dono com copia antiga)
   bool ok_sim = (g_state.sim_owner_instance_id != g_my_instance_id) ? true
               : WriteJsonAtomic(SimFileName(), SimTmpName(), StateToSymJson(g_state));
   if(we_locked) LockRelease();
   if(!ok_conta || !ok_sim)
   {
      g_state.block_trading = true; g_state.motivo_bloqueio = "json_invalido"; g_save_pending = true;
      LogCSV("M9", "escrita_json", "falha", 0, 0, "conta=" + (ok_conta ? "ok" : "falha") + " simbolo=" + (ok_sim ? "ok" : "falha"));
      return false;
   }
   bool is_throttle = (g_pico_dirty && (TimeCurrent() - g_last_save_time >= PICO_SAVE_SEC));
   g_pico_dirty = false; g_save_pending = false; g_last_save_time = TimeCurrent();
   if(is_throttle) LogCSV("M9", "pico_save", "throttle", 0, g_state.pico_equity, "sucesso");
   return true;
}

// r4.3e P1, desvio 1 (9.6.2): reset da conta em secao critica estrita.
// Lock -> Reler -> Comparar -> Resetar -> Gravar -> Log -> Unlock. Timeout de 30 s.
bool AccountDailyResetCritical()
{
   string hoje = DayKey(TimeCurrent());
   if(g_state.data_inicio_dia == hoje) return false;     // caminho rapido em memoria
   bool got = false;
   for(int t = 0; t < 150 && !got; t++)                  // 150 x 200 ms = 30 s
   {
      if(LockAcquire()) got = true; else Sleep(200);
   }
   if(!got)
   {
      LogCSV("M9", "reset_conta", "lock_timeout", 0, 0, "reset adiado para o proximo tick");
      return false;
   }
   bool mudou = false;
   string raw = ""; RoboState disk;
   if(FileIsExist(NomeStateFile()) && ReadTextFile(NomeStateFile(), raw) && ParseAccJson(raw, disk))
   {
      if(disk.data_inicio_dia == hoje)
      {
         // outra instancia ja resetou: adota o dia e a base do disco
         g_state.data_inicio_dia = disk.data_inicio_dia;
         g_state.equity_inicio_dia = disk.equity_inicio_dia;
         if(g_state.block_trading && g_state.motivo_bloqueio == "diario_conta") { g_state.block_trading = false; g_state.motivo_bloqueio = ""; }
         LogCSV("M9", "reset_conta", "ja_resetado", 0, 0, "dia=" + hoje);
      }
      else
      {
         g_state.data_inicio_dia = hoje;
         g_state.equity_inicio_dia = g_state.modo_dryrun ? EquityClosedForRisk() : AccountInfoDouble(ACCOUNT_EQUITY);
         if(g_state.block_trading && (g_state.motivo_bloqueio == "diario" || g_state.motivo_bloqueio == "diario_conta"))
         { g_state.block_trading = false; g_state.motivo_bloqueio = ""; }
         WriteJsonAtomic(NomeStateFile(), NomeStateTmp(), StateToAccJson(g_state));
         LogCSV("M9", "reset_conta", "aplicado", 0, 0, "nova data: " + hoje);
         mudou = true;
      }
   }
   else
   {
      LogCSV("M9", "reset_conta", "arquivo_ilegivel", 0, 0, "reset local sem gravacao");
      g_state.data_inicio_dia = hoje;
      g_state.equity_inicio_dia = g_state.modo_dryrun ? EquityClosedForRisk() : AccountInfoDouble(ACCOUNT_EQUITY);
      mudou = true;
   }
   LockRelease();
   return mudou;
}

// Reset do simbolo (9.6.1): zera trades e lucro do dia e grava a base do dia do simbolo.
bool ApplyDailyReset(RoboState &s)
{
   string hoje = DayKey(TimeCurrent());
   bool mudou = false;
   if(s.data_inicio_dia_sim != hoje)
   {
      s.data_inicio_dia_sim = hoje; s.trades_hoje = 0; s.lucro_realizado_dia = 0.0;
      s.equity_inicio_dia_sim = s.modo_dryrun ? s.sim_balance : AccountInfoDouble(ACCOUNT_EQUITY);
      LogCSV("M9", "reset_diario", "simbolo_aplicado", 0, 0, "nova data: " + hoje);
      mudou = true;
   }
   if(AccountDailyResetCritical()) mudou = true;
   return mudou;
}

void SetCorruptBlock(const string detalhe) { StateClear(g_state); g_state.block_trading = true; g_state.motivo_bloqueio = "json_invalido"; g_persist_enabled = false; LogCSV("M9", "leitura_json", "bloqueado", 0, 0, detalhe); }

int InitPersistence()
{
   long login = AccountInfoInteger(ACCOUNT_LOGIN);
   // recuperacao de .tmp (conta e simbolo)
   if(FileIsExist(NomeStateTmp()))
   {
      string t = ""; RoboState tmp_s;
      if(ReadTextFile(NomeStateTmp(), t) && ParseAccJson(t, tmp_s) && WriteRawFile(NomeStateFile(), t))
      { FileDelete(NomeStateTmp()); LogCSV("M9", "recuperacao_tmp", "restaurado", 0, 0, "conta"); }
      else { SetCorruptBlock("tmp da conta incompleto"); return INIT_SUCCEEDED; }
   }
   if(FileIsExist(SimTmpName()))
   {
      string t = ""; RoboState tmp_s;
      if(ReadTextFile(SimTmpName(), t) && ParseSymJson(t, tmp_s) && WriteRawFile(SimFileName(), t))
      { FileDelete(SimTmpName()); LogCSV("M9", "recuperacao_tmp", "restaurado", 0, 0, "simbolo"); }
      else { SetCorruptBlock("tmp do simbolo incompleto"); return INIT_SUCCEEDED; }
   }
   LogCSV("M0", "init", "symbol=" + g_asset_base, 0, 0, "arquivo=" + SimFileName());
   LogCSV("M0", "init", "conta", 0, 0, "arquivo=" + NomeStateFile());

   if(!FileIsExist(NomeStateFile()))
   {
      StateCreate(g_state);
      g_persist_enabled = true;
      SaveState();
      LogCSV("M9", "criacao_json", "criado", 0, 0, "conta e simbolo " + g_asset_base);
   }
   else
   {
      string raw = "";
      StateClear(g_state);
      if(!ReadTextFile(NomeStateFile(), raw) || !ParseAccJson(raw, g_state))
      { SetCorruptBlock("arquivo da conta ilegivel"); return INIT_SUCCEEDED; }
      if(g_state.account_login != login) { LogCSV("M9", "leitura_json", "abortado", 0, 0, "conta de outro login"); return INIT_FAILED; }
      if(FileIsExist(SimFileName()))
      {
         string b = "";
         if(!ReadTextFile(SimFileName(), b) || !ParseSymJson(b, g_state))
         { SetCorruptBlock("arquivo do simbolo ilegivel"); return INIT_SUCCEEDED; }
      }
      else
      {
         g_state.sim_balance = g_state.saldo_base_simulacao; g_state.sim_initial_balance = g_state.saldo_base_simulacao;
         g_state.sim_equity = g_state.sim_balance;
         g_state.sim_next_id = 1; g_state.n_tickets_simulados = 0; g_state.trades_hoje = 0;
         g_state.lucro_realizado_dia = 0.0;
         g_state.data_inicio_dia_sim = DayKey(TimeCurrent()); g_state.equity_inicio_dia_sim = g_state.sim_balance;
         g_state.sim_owner_instance_id = "";   // D22: dono nasce vazio para simbolo novo
         LogCSV("M9", "criacao_json", "simbolo_criado", 0, 0, SimFileName());
      }
      g_persist_enabled = true;
      // Anexo B: divergencia de modo nao aborta; registra
      if(g_state.modo_dryrun != InpDryRun)
         LogCSV("M0", "init", "modo_divergente", 0, 0, "modo_json=" + BoolStr(g_state.modo_dryrun) + " modo_input=" + BoolStr(InpDryRun) + " divergencia=true");
      g_state.modo_dryrun = InpDryRun;
      if(ApplyDailyReset(g_state)) SaveState();
      LogCSV("M9", "leitura_json", "carregado", 0, 0, "");
   }
   // P1-T7: owner e agregado iniciais
   double s_agg = 0.0, f_agg = 0.0; int n_pres = 0;
   AggregateSimBalance(s_agg, f_agg, n_pres);
   LogCSV("M0", "init", "owner=" + g_state.sim_owner_instance_id, 0, 0, "arquivo_conta=" + NomeStateFile());
   LogCSV("M0", "init", "saldo_base_simulacao=" + DoubleToString(g_state.saldo_base_simulacao, 2), 0, 0,
          "agregado_inicial=" + DoubleToString(s_agg, 2) + " agregado_arquivos_presentes=" + IntegerToString(n_pres));
   return INIT_SUCCEEDED;
}

//==================================================================
// MODULO 8: CONFORMIDADE
//==================================================================
double ConsistencyFactor()
{
   if(g_state.saldo_inicial_conta <= 0.0) return 1.0;
   if(g_state.lucro_realizado_total <= 0.02 * g_state.saldo_inicial_conta) return 1.0;
   if(g_state.lucro_realizado_dia > 0.40 * g_state.lucro_realizado_total) return 0.5;
   return 1.0;
}

double SimFloatingPnl()
{
   bool ok_pf = false; double vpp = VppSimulacao(ok_pf);
   if(!ok_pf) return 0.0;
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID); double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK); double total = 0.0;
   for(int i = 0; i < g_state.n_tickets_simulados; i++) { double marca = (g_state.sim_ticket_tipo[i] == 1) ? bid : ask; total += (marca - g_state.sim_ticket_preco_entrada[i]) * g_state.sim_ticket_tipo[i] * g_state.sim_ticket_lote[i] * vpp; }
   return total;
}
double EquityFloatingForRisk()
{
   if(g_state.modo_dryrun) { double s, f; int n; AggregateSimBalance(s, f, n); return f; }
   return AccountInfoDouble(ACCOUNT_EQUITY);
}
double EquityClosedForRisk()
{
   if(g_state.modo_dryrun) { double s, f; int n; AggregateSimBalance(s, f, n); return s; }
   return AccountInfoDouble(ACCOUNT_BALANCE);
}

void Module8Evaluate(const double equity_flut, const double equity_fechado)
{
   if(equity_fechado <= 0.0) return;
   if(equity_fechado > g_state.pico_equity) { g_state.pico_equity = equity_fechado; g_pico_dirty = true; }
   if(g_state.pico_equity > 0.0 && equity_fechado <= g_state.pico_equity * (1.0 - InpMaxTotalDD / 100.0))
   {
      if(!(g_state.block_trading && g_state.motivo_bloqueio == "total")) { g_state.block_trading = true; g_state.motivo_bloqueio = "total"; LogCSV("M8", "drawdown_total", "bloqueado", 0, equity_fechado, "equity_fechado <= pico x (1 - DD)"); SaveState(); }
      return;
   }
   if(g_state.equity_inicio_dia > 0.0 && equity_flut <= g_state.equity_inicio_dia * (1.0 - InpMaxDailyDD / 100.0))
   {
      if(!g_state.block_trading) { g_state.block_trading = true; g_state.motivo_bloqueio = "diario"; LogCSV("M8", "perda_diaria", "bloqueado", 0, equity_flut, "equity_flut <= inicio_dia x (1 - DD)"); SaveState(); }
   }
}

//==================================================================
// MODULO 0: ORQUESTRADOR
//==================================================================
// v1.6 (Bloco D): qualquer simbolo. ATR e R:R globais (InpAtrMultSL, InpRR),
// com sobrescrita por prefixo para os ativos ja validados. Prefixo sem match usa o global.
bool ResolveAsset(const string sym)
{
   g_asset_base  = sym;
   g_atr_mult_sl = InpAtrMultSL;
   g_rr          = InpRR;
   if(StringFind(sym, "XAUUSD") == 0)      { g_atr_mult_sl = 1.5; g_rr = 2.0; }
   else if(StringFind(sym, "US30") == 0)   { g_atr_mult_sl = 1.5; g_rr = 1.5; }
   else if(StringFind(sym, "US100") == 0)  { g_atr_mult_sl = 1.5; g_rr = 2.0; }
   // Forex principal (EURUSD, GBPUSD, USDJPY...): sem sobrescrita ate definirmos os valores.
   // Usam InpAtrMultSL e InpRR.
   return true;
}

void LogTimezone()
{
   datetime srv = TimeCurrent(); datetime gmt = TimeGMT(); double off_h = (double)(srv - gmt) / 3600.0;
   LogCSV("M0", "fuso_servidor offset_h=" + DoubleToString(off_h, 2), "info", 0, 0, "servidor=" + TimeToString(srv, TIME_DATE | TIME_MINUTES) + " gmt=" + TimeToString(gmt, TIME_DATE | TIME_MINUTES) + " local=" + TimeToString(TimeLocal(), TIME_DATE | TIME_MINUTES));
}

bool ValidateSymbolAndAccount(string &msg)
{
   if(AccountInfoString(ACCOUNT_CURRENCY) != "USD") { msg = "Conta nao USD"; return false; }
   ResolveAsset(_Symbol);   // v1.6 (Bloco D): qualquer simbolo; calculo de lote e P&L usam OrderCalcProfit
   double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS); double ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tv <= 0.0 || ts <= 0.0) { msg = "Tick value/size invalido"; return false; }
   g_tick_value_loss = tv; g_tick_size = ts; return true;
}

//------------------------------------------------------------------
// MODULO 1: CONTEXTO (tempo de referencia)
// Tendencia: fechamento do tempo de referencia fora da zona RANGE em volta da media de referencia.
// Com INDEXACAO_SERIE, [1] e a ultima vela FECHADA do tempo de referencia.
//------------------------------------------------------------------
ENUM_TREND CheckContext()
{
   if(g_h_media_ref == INVALID_HANDLE || g_h_atr_ref == INVALID_HANDLE) return TREND_RANGE;
   MqlRates rates_ref[]; ArraySetAsSeries(rates_ref, INDEXACAO_SERIE);
   if(CopyRates(_Symbol, g_tf_ref, 0, 2, rates_ref) < 2) return TREND_RANGE;
   double close_ref = rates_ref[1].close;
   double ema_ref[]; ArraySetAsSeries(ema_ref, INDEXACAO_SERIE);
   if(CopyBuffer(g_h_media_ref, 0, 0, 2, ema_ref) < 2) return TREND_RANGE;
   double atr_ref[]; ArraySetAsSeries(atr_ref, INDEXACAO_SERIE);
   if(CopyBuffer(g_h_atr_ref, 0, 0, 2, atr_ref) < 2) return TREND_RANGE;
   double banda = InpBandaAtr * atr_ref[1];
   if(close_ref > ema_ref[1] + banda) return TREND_UP;
   else if(close_ref < ema_ref[1] - banda) return TREND_DOWN;
   return TREND_RANGE;
}

//------------------------------------------------------------------
// FASE 0: valores brutos das verificacoes (independentes de flag)
//------------------------------------------------------------------
void InitCtx(CtxVerif &c)
{
   c.h4_trend = TREND_RANGE;
   c.dados_h4 = false; c.incl_norm = 0.0; c.pers_buy = 0; c.pers_sell = 0;
   c.dados_op = false; c.close_op = 0.0; c.ema_op = 0.0; c.atr_op = 0.0; c.mop_dist = 0.0;
   c.dados_atrrel = false; c.atr_rel = 0.0;
   c.estrutura = "na;na;na;na";
}

// Dado bruto da estrutura do H4: ultimos dois topos e ultimos dois fundos (fractal de ESTR_FRACTAL_N velas).
// Retorna "topo1;topo2;fundo1;fundo2" ("na" quando nao ha). Sem ok/falha, sem flag.
string EstruturaRaw()
{
   const int N = ESTR_FRACTAL_N;
   MqlRates r[]; ArraySetAsSeries(r, true);   // r[0] = ultima vela fechada (shift 1)
   int got = CopyRates(_Symbol, g_tf_ref, 1, ESTR_VARREDURA, r);
   if(got < 2 * N + 1) return "na;na;na;na";
   double tops[2]; double funs[2];
   ArrayInitialize(tops, 0.0); ArrayInitialize(funs, 0.0);
   int nt = 0; int nf = 0;
   for(int k = N; k + N < got && (nt < 2 || nf < 2); k++)
   {
      bool is_top = true; bool is_fun = true;
      for(int j = 1; j <= N; j++)
      {
         if(r[k].high <= r[k - j].high || r[k].high <= r[k + j].high) is_top = false;
         if(r[k].low >= r[k - j].low || r[k].low >= r[k + j].low) is_fun = false;
      }
      if(is_top && nt < 2) { tops[nt] = r[k].high; nt++; }
      if(is_fun && nf < 2) { funs[nf] = r[k].low; nf++; }
   }
   string t1 = (nt >= 1) ? CsvNum(tops[0], _Digits) : "na";
   string t2 = (nt >= 2) ? CsvNum(tops[1], _Digits) : "na";
   string f1 = (nf >= 1) ? CsvNum(funs[0], _Digits) : "na";
   string f2 = (nf >= 2) ? CsvNum(funs[1], _Digits) : "na";
   return t1 + ";" + t2 + ";" + f1 + ";" + f2;
}

void ColetaContexto(CtxVerif &c, const ENUM_TREND trend)
{
   InitCtx(c);
   c.h4_trend = trend;

   // ---- referencia (H4): inclinacao e persistencia. Indice 0 = ultima vela fechada.
   int need = MathMax(PERS_CAP, InpInclinacaoN) + 1;
   double ema_h[]; double atr_h[]; MqlRates rh[];
   ArraySetAsSeries(ema_h, true); ArraySetAsSeries(atr_h, true); ArraySetAsSeries(rh, true);
   if(g_h_media_ref != INVALID_HANDLE && g_h_atr_ref != INVALID_HANDLE &&
      CopyBuffer(g_h_media_ref, 0, 1, need, ema_h) >= need &&
      CopyBuffer(g_h_atr_ref, 0, 1, need, atr_h) >= need &&
      CopyRates(_Symbol, g_tf_ref, 1, need, rh) >= need &&
      atr_h[0] > 0.0)
   {
      c.dados_h4 = true;
      c.incl_norm = (ema_h[0] - ema_h[InpInclinacaoN]) / atr_h[0];
      int n_s = 0;
      while(n_s < PERS_CAP && rh[n_s].close < ema_h[n_s] - InpBandaAtr * atr_h[n_s]) n_s++;
      int n_b = 0;
      while(n_b < PERS_CAP && rh[n_b].close > ema_h[n_b] + InpBandaAtr * atr_h[n_b]) n_b++;
      c.pers_sell = n_s;
      c.pers_buy = n_b;
   }

   // ---- operacional: distancia do ultimo fechamento a media operacional
   double m_op[]; double a_op[]; MqlRates r_op[];
   ArraySetAsSeries(m_op, true); ArraySetAsSeries(a_op, true); ArraySetAsSeries(r_op, true);
   if(g_h_media_op != INVALID_HANDLE && g_h_atr_op != INVALID_HANDLE &&
      CopyBuffer(g_h_media_op, 0, 1, 1, m_op) >= 1 &&
      CopyBuffer(g_h_atr_op, 0, 1, 1, a_op) >= 1 &&
      CopyRates(_Symbol, g_tf_op, 1, 1, r_op) >= 1 &&
      a_op[0] > 0.0)
   {
      c.dados_op = true;
      c.close_op = r_op[0].close;
      c.ema_op = m_op[0];
      c.atr_op = a_op[0];
      c.mop_dist = (c.close_op - c.ema_op) / c.atr_op;
   }

   // ---- regime de volatilidade: ATR atual / media do ATR
   double a_hist[]; ArraySetAsSeries(a_hist, true);
   if(g_h_atr_op != INVALID_HANDLE && CopyBuffer(g_h_atr_op, 0, 1, ATR_REL_JANELA, a_hist) >= ATR_REL_JANELA)
   {
      double soma = 0.0;
      for(int i = 0; i < ATR_REL_JANELA; i++) soma += a_hist[i];
      double media = soma / ATR_REL_JANELA;
      if(media > 0.0) { c.atr_rel = a_hist[0] / media; c.dados_atrrel = true; }
   }

   c.estrutura = EstruturaRaw();
}

// Resultado de cada verificacao para uma direcao (dir = 1 compra, -1 venda). Independe das flags.
void AvaliaVerif(const int dir, const CtxVerif &c, VerifDir &v)
{
   v.zona_ok = (dir == 1) ? (c.h4_trend == TREND_UP) : (c.h4_trend == TREND_DOWN);
   v.incl_ok = c.dados_h4 && ((dir == 1) ? (c.incl_norm > InpInclinacaoK) : (c.incl_norm < -InpInclinacaoK));
   int n_pers = (dir == 1) ? c.pers_buy : c.pers_sell;
   v.pers_ok = c.dados_h4 && (n_pers >= InpPersistenciaN);
   v.mop_ok = c.dados_op && ((dir == 1) ? (c.close_op > c.ema_op) : (c.close_op < c.ema_op));
}

//------------------------------------------------------------------
// MODULO 2: PRICE ACTION (tempo operacional)
// r4.3a: descartado = formato de pin bar valido cortado SO pelo filtro
// de corpo. Preenche has_shadow sempre que isso ocorrer, mesmo com
// engulfing valido no mesmo candle. Nao registra nada aqui.
// v1.2.0: o spread NAO e mais checado aqui (vai depois das confluencias, ver DecidePortoes).
//------------------------------------------------------------------
void InitAnalysis(AnalysisResult &r, const ENUM_TREND t)
{
   r.trend = t; r.signal = SIGNAL_NONE; r.sl_estrutural = 0.0; r.distancia_sl = 0.0; r.atr_op = 0.0; r.preco_entrada = 0.0;
   r.has_shadow = false; r.sh_tipo = 0; r.sh_entry = 0.0; r.sh_sl = 0.0; r.sh_atr = 0.0;
}

// Le o ultimo candle fechado (sinal) e o anterior do tempo operacional e avalia os padroes nas duas direcoes.
// Com INDEXACAO_SERIE: [1] = ultimo fechado (sinal), [2] = anterior. ATR = ATR da ultima vela fechada.
void AvaliaPadroes(Padroes &p)
{
   ZeroMemory(p);
   p.ok = false;
   if(g_h_atr_op == INVALID_HANDLE) return;

   MqlRates rates[]; ArraySetAsSeries(rates, INDEXACAO_SERIE);
   if(CopyRates(_Symbol, g_tf_op, 0, 3, rates) < 3) return;
   double atr_op[]; ArraySetAsSeries(atr_op, INDEXACAO_SERIE);
   if(CopyBuffer(g_h_atr_op, 0, 0, 2, atr_op) < 2) return;

   MqlRates cs = rates[1];
   MqlRates ca = rates[2];
   p.atr_op = atr_op[1];
   p.open_s = cs.open; p.high_s = cs.high; p.low_s = cs.low; p.close_s = cs.close;
   p.open_a = ca.open; p.high_a = ca.high; p.low_a = ca.low; p.close_a = ca.close;

   p.corpo = MathAbs(cs.close - cs.open);
   p.tamanho_total = cs.high - cs.low;
   p.sombra_inf = MathMin(cs.open, cs.close) - cs.low;
   p.sombra_sup = cs.high - MathMax(cs.open, cs.close);

   p.body_up = (cs.close > cs.open);
   p.body_dn = (cs.close < cs.open);

   p.pin_buy_shape  = (p.corpo < 0.3 * p.tamanho_total) && (p.sombra_inf >= 2 * p.corpo);
   p.pin_sell_shape = (p.corpo < 0.3 * p.tamanho_total) && (p.sombra_sup >= 2 * p.corpo);

   p.pin_buy  = p.pin_buy_shape  && (!InpPinBodyDirFilter || p.body_up);
   p.pin_sell = p.pin_sell_shape && (!InpPinBodyDirFilter || p.body_dn);

   p.eng_buy  = (ca.close < ca.open) && (cs.close > cs.open) && (cs.close > ca.open) && (cs.open < ca.close);
   p.eng_sell = (ca.close > ca.open) && (cs.close < cs.open) && (cs.close < ca.open) && (cs.open > ca.close);

   p.ok = true;
}

AnalysisResult CheckPriceAction(const ENUM_TREND trend, const Padroes &p)
{
   AnalysisResult res; InitAnalysis(res, trend);
   if(!p.ok) return res;
   res.atr_op = p.atr_op;

   // Definicao unica de descartado (r4.3a): formato valido, cortado so pelo filtro de corpo
   if(InpPinBodyDirFilter)
   {
      if(trend == TREND_UP && p.pin_buy_shape && !p.body_up)
      {
         res.has_shadow = true; res.sh_tipo = 1; res.sh_entry = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
         res.sh_sl = p.low_s; res.sh_atr = res.atr_op;
      }
      if(trend == TREND_DOWN && p.pin_sell_shape && !p.body_dn)
      {
         res.has_shadow = true; res.sh_tipo = -1; res.sh_entry = SymbolInfoDouble(_Symbol, SYMBOL_BID);
         res.sh_sl = p.high_s; res.sh_atr = res.atr_op;
      }
   }

   if(trend == TREND_UP && (p.pin_buy || p.eng_buy))
   {
      res.signal = SIGNAL_BUY; res.sl_estrutural = p.pin_buy ? p.low_s : p.low_a; res.preco_entrada = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   }
   else if(trend == TREND_DOWN && (p.pin_sell || p.eng_sell))
   {
      res.signal = SIGNAL_SELL; res.sl_estrutural = p.pin_sell ? p.high_s : p.high_a; res.preco_entrada = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   }

   if(res.signal == SIGNAL_NONE) return res;

   double dist_estrutural = (res.signal == SIGNAL_BUY) ? (res.preco_entrada - res.sl_estrutural) : (res.sl_estrutural - res.preco_entrada);
   double piso_atr = res.atr_op * g_atr_mult_sl;
   res.distancia_sl = MathMax(dist_estrutural, piso_atr);
   return res;
}

// Portao de spread (v1.2.0: chamado DEPOIS das confluencias). true = spread dentro do limite.
// Sempre devolve o spread do momento em preco (usado no CSV e no custo do R).
bool SpreadOk(const double atr_op, double &spread_preco, double &limite)
{
   double pt = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   double piso_spread = MathMax(2.0 * pt, SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * pt);
   spread_preco = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) * pt;
   limite = MathMax(piso_spread, InpSpreadAtrMultiplier * atr_op);
   return (spread_preco <= limite);
}

//------------------------------------------------------------------
// MODULO 6: LOTE
//------------------------------------------------------------------
double CalculateLotSize(double distancia_sl, ENUM_SIGNAL signal)
{
   double tick_value = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS); double tick_size = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   bool ok_lote = false;
   double valor_por_ponto = ValorPorPontoCorreto(_Symbol, ok_lote);   // v1.3.1 (D16)
   if(!ok_lote) { LogCSV("SEG", "lote", "abortado", 0, 0, "SEG: Falha no OrderCalcProfit"); return 0; }
   double saldo = EquityClosedForRisk();   // D18: DryRun = equity agregado; real = saldo da conta
   if(saldo <= 0) saldo = AccountInfoDouble(ACCOUNT_BALANCE);
   double risco_financeiro = saldo * (InpRiskPercent / 100.0) * ConsistencyFactor();
   double lote_bruto = risco_financeiro / (distancia_sl * valor_por_ponto);
   double volume_step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP); double volume_min = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double lote_final = MathFloor(lote_bruto / volume_step) * volume_step;
   if(lote_final < volume_min) { LogCSV("M6", "lote", "abortado", lote_final, 0, "Lote abaixo do minimo"); return 0; }
   double margem_livre = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   if(margem_livre * 0.30 < (lote_final * distancia_sl * valor_por_ponto)) { LogCSV("M6", "lote", "abortado", lote_final, 0, "Margem insuficiente"); return 0; }
   return lote_final;
}

//------------------------------------------------------------------
// MODULO 10: CHECAGEM DE SWAP NA ENTRADA
//------------------------------------------------------------------
bool CheckSwap(ENUM_SIGNAL signal, double lote, double distancia)
{
   if(signal == SIGNAL_NONE) return false;
   if(!SwapModeSupported())
   {
      // v1.6.2: com o filtro desligado, modo nao suportado nao bloqueia a entrada
      if(!InpSwapFilter) { LogCSV("M10", "swap", "nao_bloqueado", lote, 0, "modo nao suportado; filtro=off"); return true; }
      LogCSV("M10", "swap", "abortado", lote, 0, "modo nao suportado"); return false;
   }
   double swap_value = (signal == SIGNAL_BUY) ? SymbolInfoDouble(_Symbol, SYMBOL_SWAP_LONG) : SymbolInfoDouble(_Symbol, SYMBOL_SWAP_SHORT);
   if(swap_value >= 0.0) return true;
   datetime roll = NextRolloverAfter(TimeCurrent()); double coef = IsTripleRollover(roll) ? 3.0 : 1.0;
   double custo_usd = MathAbs(SwapUsdPerLot(swap_value)) * lote * coef;
   bool ok_cs = false; double vpp = ValorPorPontoCorreto(_Symbol, ok_cs); if(!ok_cs) vpp = 0.0;
   double lucro_tp = lote * distancia * g_rr * vpp;
   g_sw_avaliadas++; g_sw_custo_sum += custo_usd;
   if(!InpSwapFilter) { LogCSV("M10", "swap", "nao_bloqueado", lote, 0, "custo=" + DoubleToString(custo_usd, 2) + " filtro=off"); return true; }
   if(custo_usd > 0.20 * lucro_tp) { g_sw_bloqueadas++; LogCSV("M10", "swap", "abortado", lote, 0, "Swap abusivo: " + DoubleToString(custo_usd, 2)); return false; }
   return true;
}

//------------------------------------------------------------------
// MODULO 1/7: SOMBRA (r4.3a)
// Registra um pin bar descartado pelo filtro de corpo. Nao altera
// balance, trades_hoje, JSON, desenho ou bloqueio.
// Populacao A = registrada sem bloqueio e sem limite diario atingido.
//------------------------------------------------------------------
void RegisterShadow(const int tipo, const double entry, const double sl_est, const double atr)
{
   if(tipo == 1) g_disc_buy++; else g_disc_sell++;
   LogCSV("M2", "pin_body_dir_descartado", "filtro=on", 0, entry,
          "tipo=" + (tipo == 1 ? "COMPRA" : "VENDA") + " total_compra=" + IntegerToString(g_disc_buy) + " total_venda=" + IntegerToString(g_disc_sell));

   if(ArraySize(g_sh) >= MAX_SHADOWS) { g_sh_cheia++; return; }

   double dist_old = (tipo == 1) ? (entry - sl_est) : (sl_est - entry);
   double piso = atr * g_atr_mult_sl;
   double dist_new = MathMax(dist_old, piso);
   if(dist_new <= 0.0) return;

   double spread_ab = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) * SymbolInfoDouble(_Symbol, SYMBOL_POINT);

   ShadowTrade sh;
   sh.id = g_sh_next_id++;
   sh.tipo = tipo;
   sh.t_open = iTime(_Symbol, g_tf_op, 0);
   sh.t_close = 0;
   sh.entry = entry;
   sh.spread_open = spread_ab;
   sh.next_roll = NextRolloverAfter(sh.t_open);
   sh.swap_usd = 0.0; sh.noites = 0; sh.triplo = 0;

   sh.dist_new = dist_new;
   sh.sl_new = entry - tipo * dist_new;
   sh.tp_new = entry + tipo * dist_new * g_rr;
   sh.st_new = 0; sh.r_new = 0.0;
   sh.atr_floor = (dist_new > dist_old);

   sh.dist_old = dist_old;
   sh.sl_old = entry - tipo * dist_old;
   sh.tp_old = entry + tipo * dist_old * g_rr;
   sh.st_old = (dist_old > 0.0) ? 0 : 3; sh.r_old = 0.0;

   bool eleg = (!g_state.block_trading && g_state.trades_hoje < InpMaxTradesPerDay);
   sh.pop_a = eleg;

   int idx = ArraySize(g_sh); ArrayResize(g_sh, idx + 1); g_sh[idx] = sh;

   LogCSV("M2", "pin_body_dir_sombra", "aberta", 0, entry,
          "ID=" + IntegerToString(sh.id) + " entry=" + DoubleToString(sh.entry, _Digits) +
          " SL=" + DoubleToString(sh.sl_new, _Digits) + " TP=" + DoubleToString(sh.tp_new, _Digits) +
          " dist_new=" + DoubleToString(sh.dist_new, _Digits) + " dist_old=" + DoubleToString(sh.dist_old, _Digits) +
          " spread=" + DoubleToString(sh.spread_open, _Digits) +
          " atr_floor=" + (sh.atr_floor ? "on" : "off") + " pop_a=" + (sh.pop_a ? "sim" : "nao") +
          " convencao_spread=" + CONVENCAO_SPREAD);
}

// Decide se um nivel (SL ou TP) foi atingido nesta chamada. status: 0 nada, 1 SL, 2 TP.
void ShadowHit(const int tipo, const double sl, const double tp, const double bid, const double ask,
               const bool use_bar, const double hi, const double lo, int &status, double &px)
{
   status = 0; px = 0.0;
   if(tipo == 1)
   {
      if(bid <= sl || (use_bar && lo <= sl)) { status = 1; px = sl; }
      else if(bid >= tp || (use_bar && hi >= tp)) { status = 2; px = tp; }
   }
   else
   {
      if(ask >= sl || (use_bar && hi >= sl)) { status = 1; px = sl; }
      else if(ask <= tp || (use_bar && lo <= tp)) { status = 2; px = tp; }
   }
}

// Acompanha sombras abertas. Sem timeout: fecha so em SL ou TP.
void CheckShadows()
{
   int n = ArraySize(g_sh); if(n == 0) return;
   MqlRates rates[]; ArraySetAsSeries(rates, INDEXACAO_SERIE);
   bool candle_ok = (CopyRates(_Symbol, g_tf_op, 0, 2, rates) >= 2);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID); double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   bool ok_sh = false; double vpp = VppSimulacao(ok_sh);
   if(!ok_sh) vpp = 0.0;
   datetime now = TimeCurrent();

   for(int i = 0; i < n; i++)
   {
      bool new_open = (g_sh[i].st_new == 0);
      bool old_open = (g_sh[i].st_old == 0);
      if(!new_open && !old_open) continue;

      // r4.3c: swap por virada, somente enquanto a definicao nova estiver aberta (1 lote de referencia)
      if(new_open && vpp > 0.0)
      {
         while(now >= g_sh[i].next_roll)
         {
            datetime roll = g_sh[i].next_roll;
            if(!IsWeekendRollover(roll))
            {
               double sw = (g_sh[i].tipo == 1) ? SymbolInfoDouble(_Symbol, SYMBOL_SWAP_LONG) : SymbolInfoDouble(_Symbol, SYMBOL_SWAP_SHORT);
               double coef = IsTripleRollover(roll) ? 3.0 : 1.0;
               g_sh[i].swap_usd += SwapUsdPerLot(sw) * coef;
               if(coef > 1.0) g_sh[i].triplo = 1;
               g_sh[i].noites++;
            }
            g_sh[i].next_roll = roll + 86400;
         }
      }

      bool use_bar = candle_ok && (rates[1].time >= g_sh[i].t_open);
      double hi = use_bar ? rates[1].high : 0.0; double lo = use_bar ? rates[1].low : 0.0;

      if(new_open)
      {
         int s = 0; double px = 0.0;
         ShadowHit(g_sh[i].tipo, g_sh[i].sl_new, g_sh[i].tp_new, bid, ask, use_bar, hi, lo, s, px);
         if(s != 0)
         {
            g_sh[i].st_new = s;
            double dn = g_sh[i].dist_new;
            g_sh[i].r_new = (dn > 0.0) ? (px - g_sh[i].entry) * g_sh[i].tipo / dn : 0.0;
            double sp = g_sh[i].spread_open;
            double r_stress = (dn > 0.0) ? g_sh[i].r_new - sp / dn : g_sh[i].r_new;
            double r_swap = (dn > 0.0 && vpp > 0.0) ? g_sh[i].swap_usd / (dn * vpp) : 0.0;
            double r_com  = (dn > 0.0 && vpp > 0.0) ? -g_comissao_usd_lote / (dn * vpp) : 0.0;
            LogCSV("M2", "pin_body_dir_sombra", (s == 1) ? "fechada_SL" : "fechada_TP", 0, px,
                   "ID=" + IntegerToString(g_sh[i].id) +
                   " R_bruto=" + DoubleToString(g_sh[i].r_new, 3) +
                   " R_stress=" + DoubleToString(r_stress, 3) +
                   " R_swap=" + DoubleToString(r_swap, 3) +
                   " R_comissao=" + DoubleToString(r_com, 3) +
                   " spread_abertura=" + DoubleToString(sp, _Digits) +
                   " dist_new=" + DoubleToString(dn, _Digits) +
                   " noites=" + IntegerToString(g_sh[i].noites) +
                   " atr_floor=" + (g_sh[i].atr_floor ? "on" : "off") +
                   " pop_a=" + (g_sh[i].pop_a ? "sim" : "nao") +
                   " convencao_spread=" + CONVENCAO_SPREAD + " def=nova");
         }
      }
      if(old_open)
      {
         int s = 0; double px = 0.0;
         ShadowHit(g_sh[i].tipo, g_sh[i].sl_old, g_sh[i].tp_old, bid, ask, use_bar, hi, lo, s, px);
         if(s != 0)
         {
            g_sh[i].st_old = s;
            g_sh[i].r_old = (g_sh[i].dist_old > 0.0) ? (px - g_sh[i].entry) * g_sh[i].tipo / g_sh[i].dist_old : 0.0;
         }
      }
      if(g_sh[i].st_new != 0 && g_sh[i].st_old != 0 && g_sh[i].t_close == 0) g_sh[i].t_close = now;
   }
}

//------------------------------------------------------------------
// FASE 0: candidatos acompanhados em R (sombras estendidas)
// Todo candidato (gatilho M15 valido, em qualquer direcao) vira uma sombra, com o mesmo stop e alvo
// da entrada real, sem consumir limite diario, posicoes ou risco agregado. Nao envia ordem.
//------------------------------------------------------------------
// Chave do contador de candidatos por simbolo e dia UTC (chave curta: variavel global tem limite de 63 caracteres).
string ChaveOrdemDia()
{
   long h = 7;
   int n = StringLen(g_cfg_tag);
   for(int i = 0; i < n; i++) h = (h * 31 + (long)StringGetCharacter(g_cfg_tag, i)) % 2147483647;
   MqlDateTime dt; TimeToStruct(TimeGMT(), dt);
   return "KAIORD_" + IntegerToString(h) + "_" + _Symbol + "_" + IntegerToString(dt.year * 10000 + dt.mon * 100 + dt.day);
}

// Contador por simbolo/dia (UTC), independente de o candidato ter passado pelos portoes. Sobrevive a reinicio do EA.
int ProximaOrdemDia()
{
   string key = ChaveOrdemDia();
   double v = GlobalVariableCheck(key) ? GlobalVariableGet(key) : 0.0;
   v += 1.0;
   GlobalVariableSet(key, v);
   return (int)v;
}

// 1 pip em preco: 10 pontos em simbolos de 3 ou 5 digitos; 1 ponto nos demais.
double PipEmPreco()
{
   double pt = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   int dg = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   return (dg == 3 || dg == 5) ? 10.0 * pt : pt;
}

void CompactaCandidatos()
{
   int n = ArraySize(g_cs);
   int w = 0;
   for(int i = 0; i < n; i++)
   {
      if(g_cs[i].st == 0)
      {
         if(w != i) g_cs[w] = g_cs[i];
         w++;
      }
   }
   ArrayResize(g_cs, w);
   g_cs_fechadas_pend = 0;
}

// Grava a linha de um candidato sem desfecho (aberto no fim da execucao, ou nao acompanhado).
void CandEscreveSemFechar(const CandShadow &c, const string desfecho)
{
   double custo_r = (c.dist > 0.0) ? c.custo_preco / c.dist : 0.0;
   string linha = c.s_pre + ";" + c.s_pos + ";;" + CsvNum(custo_r, 3) + ";" + desfecho;
   CandGrava(linha);
}

// Fecha o candidato i em SL ou TP e grava a linha final. R = (resultado em preco - custo total) / risco inicial.
void CandFecha(const int i, const int st, const double px)
{
   double d = g_cs[i].dist;
   double res_preco = (px - g_cs[i].entry) * g_cs[i].tipo;
   double r_bruto = (d > 0.0) ? res_preco / d : 0.0;
   double custo_r = (d > 0.0) ? g_cs[i].custo_preco / d : 0.0;
   double r_com = r_bruto - custo_r;
   string linha = g_cs[i].s_pre + CsvNum(r_com, 3) + ";" + g_cs[i].s_pos + ";" + CsvNum(r_bruto, 3) + ";" + CsvNum(custo_r, 3) + ";" + ((st == 1) ? "SL" : "TP");
   CandGrava(linha);
}

// Acompanha candidatos abertos a cada tick (mesma regra de toque de SL/TP das sombras).
void CheckCandidatos()
{
   int n = ArraySize(g_cs); if(n == 0) return;
   MqlRates rates[]; ArraySetAsSeries(rates, INDEXACAO_SERIE);
   bool candle_ok = (CopyRates(_Symbol, g_tf_op, 0, 2, rates) >= 2);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID); double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   for(int i = 0; i < n; i++)
   {
      if(g_cs[i].st != 0) continue;
      bool use_bar = candle_ok && (rates[1].time >= g_cs[i].t_open);
      double hi = use_bar ? rates[1].high : 0.0; double lo = use_bar ? rates[1].low : 0.0;
      int s = 0; double px = 0.0;
      ShadowHit(g_cs[i].tipo, g_cs[i].sl, g_cs[i].tp, bid, ask, use_bar, hi, lo, s, px);
      if(s != 0)
      {
         g_cs[i].st = s;
         CandFecha(i, s, px);
         g_cs_fechadas_pend++;
      }
   }
   if(g_cs_fechadas_pend >= 200) CompactaCandidatos();
}

// KAIROS: texto do tempo grafico (ex.: "M5", "H1")
string TFTxt(const ENUM_TIMEFRAMES tf) { return StringSubstr(EnumToString(tf), 7); }

string LabelTendencia(const ENUM_TREND t) { return (t == TREND_UP) ? "ALTA" : ((t == TREND_DOWN) ? "BAIXA" : "RANGE"); }

// Cria o candidato (sombra estendida) para a direcao dir, com todas as verificacoes gravadas.
// barrado = primeiro filtro que barrou ("" se passou por todos). Ordem de atribuicao:
// h4_zona_range, h4_inclinacao, h4_persistencia, m15_media_op, spread, bloqueio_*, limite_diario, noticia, nao_dono,
// lote, swap, posicoes, drawdown, max_tickets, real_desabilitado.
void CriaCandidato(const int dir, const Padroes &p, const CtxVerif &c, const VerifDir &v,
                   const string barrado, const double spread_preco)
{
   double entry = (dir == 1) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   bool usa_pin = (dir == 1) ? p.pin_buy : p.pin_sell;
   double sl_est = (dir == 1) ? (usa_pin ? p.low_s : p.low_a) : (usa_pin ? p.high_s : p.high_a);
   double dist_est = (dir == 1) ? (entry - sl_est) : (sl_est - entry);
   double dist = MathMax(dist_est, p.atr_op * g_atr_mult_sl);
   if(dist <= 0.0) return;

   int ordem = ProximaOrdemDia();
   g_cs_total++;

   // custo: (spread no momento + slippage) aplicado na entrada e na saida
   double slip_preco = InpSlippagePips * PipEmPreco();
   double custo_total = 2.0 * (spread_preco + slip_preco);

   string ts = TimeToString(TimeGMT(), TIME_DATE | TIME_SECONDS);
   StringReplace(ts, ".", "-");

   int n_pers = (dir == 1) ? c.pers_buy : c.pers_sell;

   string f_incl = "off";
   if(InpExigirInclinacaoRef)
   {
      if(!c.dados_h4) f_incl = "na|falha";
      else f_incl = CsvNum(c.incl_norm, 3) + "|" + (v.incl_ok ? "ok" : "falha");
   }
   string f_pers = "off";
   if(InpExigirPersistenciaRef)
   {
      if(!c.dados_h4) f_pers = "na|falha";
      else f_pers = IntegerToString(n_pers) + "|" + (v.pers_ok ? "ok" : "falha");
   }
   string f_mop = "off";
   if(InpExigirMediaOperacional) f_mop = v.mop_ok ? "ok" : "falha";

   string f_tipo = usa_pin ? "pin" : "engolfo";
   double sombra = (dir == 1) ? p.sombra_inf : p.sombra_sup;
   string f_sombra = (p.atr_op > 0.0) ? CsvNum(sombra / p.atr_op, 3) : "na";
   string f_corpo = (p.atr_op > 0.0) ? CsvNum(p.corpo / p.atr_op, 3) : "na";
   string f_atrrel = c.dados_atrrel ? CsvNum(c.atr_rel, 3) : "na";

   string s_pre = ts + ";" + _Symbol + ";" + ((dir == 1) ? "COMPRA" : "VENDA") + ";" + IntegerToString(ordem) + ";" +
                  (v.zona_ok ? "ok" : "fora") + ";" + f_incl + ";" + f_pers + ";" + f_mop + ";" +
                  f_tipo + ";" + f_sombra + ";" + f_corpo + ";" + f_atrrel + ";" + CsvNum(spread_preco, _Digits) + ";";

   string e_incl = c.dados_h4 ? CsvNum(c.incl_norm, 3) : "na";
   string e_pers = c.dados_h4 ? IntegerToString(n_pers) : "na";
   string e_mop = c.dados_op ? CsvNum(c.mop_dist, 3) : "na";
   string s_pos = barrado + ";" + LabelTendencia(c.h4_trend) + ";" + e_incl + ";" + e_pers + ";" + e_mop + ";" + c.estrutura;

   CandShadow cs;
   cs.id = g_cs_next_id++;
   cs.tipo = dir;
   cs.t_open = iTime(_Symbol, g_tf_op, 0);
   cs.entry = entry;
   cs.sl = entry - dir * dist;
   cs.tp = entry + dir * dist * g_rr;
   cs.dist = dist;
   cs.custo_preco = custo_total;
   cs.st = 0;
   cs.s_pre = s_pre;
   cs.s_pos = s_pos;

   if(ArraySize(g_cs) >= MAX_CAND_ABERTAS)
   {
      g_cs_cheia++;
      CandEscreveSemFechar(cs, "nao_acompanhada");
      return;
   }
   int idx = ArraySize(g_cs);
   ArrayResize(g_cs, idx + 1);
   g_cs[idx] = cs;
}

//------------------------------------------------------------------
// BLOCO DE SEGURANCA v1.2 (D14): limite de posicoes e risco agregado
// Sem alterar sinal, SL, TP ou lote. Apenas bloqueia a entrada.
//------------------------------------------------------------------
// v1.3.1 (D16): valor, na moeda da conta, de 1 unidade de preco por 1 lote, calculado pelo
// proprio servidor (OrderCalcProfit). Nao usa tick value / tick size, que nao sao confiaveis
// (ex.: US100 e US30 com contrato 1 e tick value 1 / tick size 0,01 davam 100x o valor real).
// ok = false se o servidor nao conseguir calcular (sem cotacao ou erro de OrderCalcProfit).
double ValorPorPontoCorreto(const string sym, bool &ok)
{
   ok = false;
   double bid = SymbolInfoDouble(sym, SYMBOL_BID);
   if(bid <= 0.0) return 0.0;
   double lucro = 0.0;
   if(!OrderCalcProfit(ORDER_TYPE_BUY, sym, 1.0, bid, bid + 1.0, lucro)) return 0.0;
   if(lucro == 0.0) return 0.0;
   ok = true;
   return MathAbs(lucro);
}

double ValorPorPonto()
{
   bool ok = false;
   return ValorPorPontoCorreto(_Symbol, ok);
}

double SaldoParaRisco()
{
   double saldo = EquityClosedForRisk();   // D18
   if(saldo <= 0.0) saldo = AccountInfoDouble(ACCOUNT_BALANCE);
   return saldo;
}

// Risco em dinheiro das posicoes reais abertas com o magic. Conta n posicoes.
// Posicao sem SL: assume risco = InpRiskPercent do saldo (conservador).
double RiskOpenReal(int &n)
{
   double total = 0.0; n = 0;
   double saldo = SaldoParaRisco();
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i); if(tk == 0) continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagicNumber) continue;
      n++;
      // v1.3 (D15): usa o tick value/size do proprio simbolo da posicao.
      // SYMBOL_TRADE_TICK_VALUE_LOSS ja vem na moeda da conta (USD, validada na inicializacao).
      string sym = PositionGetString(POSITION_SYMBOL);
      double op  = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl  = PositionGetDouble(POSITION_SL);
      double vol = PositionGetDouble(POSITION_VOLUME);
      double tv  = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE_LOSS);
      double ts  = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
      bool ok_pos = false;
      double vpp_pos = ValorPorPontoCorreto(sym, ok_pos);
      if(!ok_pos) vpp_pos = 0.0;
      // Sem SL ou sem dados do simbolo: assume risco = InpRiskPercent do saldo (conservador)
      if(sl <= 0.0 || vpp_pos <= 0.0) { total += saldo * InpRiskPercent / 100.0; continue; }
      total += MathAbs(op - sl) * vol * vpp_pos;
   }
   return total;
}

// Risco em dinheiro das posicoes simuladas abertas.
double RiskOpenSim()
{
   double total = 0.0; double vpp = ValorPorPonto();
   for(int i = 0; i < g_state.n_tickets_simulados; i++)
      total += MathAbs(g_state.sim_ticket_preco_entrada[i] - g_state.sim_ticket_sl[i]) * g_state.sim_ticket_lote[i] * vpp;
   return total;
}

// true = entrada pode seguir. false = bloqueada, motivo preenchido.
// v1.3 (D15): tres checagens, todas precisam passar
//   1) posicoes do proprio ativo  < InpMaxOpenPositionsPerSymbol
//   2) posicoes totais do magic   < InpMaxOpenPositions
//   3) risco agregado             <= InpMaxAggregateRiskPercent
// Envio real: contagens e risco vem do magic (todos os ativos).
// DryRun: contagens e risco vem das simulacoes deste grafico.
// TODO v1.4: em DryRun o limite total e por grafico. Integrar com AggregateSimBalance
// para somar as simulacoes de todos os simbolos.
bool GuardPosicoes(const double lote, const double distancia_sl, string &motivo)
{
   int n_sym = 0; int n_tot = 0; double risco_aberto = 0.0;
   if(g_state.modo_dryrun)
   {
      n_sym = g_state.n_tickets_simulados;   // TODO v1.4: total de simulacoes entre simbolos
      n_tot = g_state.n_tickets_simulados;   // TODO v1.4: idem
      risco_aberto = RiskOpenSim();
   }
   else
   {
      n_sym = CountOpenPositionsMagic(InpMagicNumber, _Symbol);
      n_tot = CountOpenPositionsMagic(InpMagicNumber);
      int dummy = 0;
      risco_aberto = RiskOpenReal(dummy);
   }

   if(n_sym >= InpMaxOpenPositionsPerSymbol || n_tot >= InpMaxOpenPositions)
   {
      motivo = "MOTIVO: Limite de posicoes do ativo ou da conta atingido" +
               " ativo=" + _Symbol + " n_ativo=" + IntegerToString(n_sym) +
               " lim_ativo=" + IntegerToString(InpMaxOpenPositionsPerSymbol) +
               " n_conta=" + IntegerToString(n_tot) +
               " lim_conta=" + IntegerToString(InpMaxOpenPositions);
      return false;
   }

   bool ok_vpp = false;
   double vpp = ValorPorPontoCorreto(_Symbol, ok_vpp);
   if(!ok_vpp)
   {
      motivo = "SEG: Falha no OrderCalcProfit";
      return false;
   }
   double saldo = SaldoParaRisco();
   double risco_novo = distancia_sl * lote * vpp;
   double pct = (saldo > 0.0) ? 100.0 * (risco_aberto + risco_novo) / saldo : 100.0;
   if(pct > InpMaxAggregateRiskPercent)
   {
      motivo = "MOTIVO: Risco agregado acima do limite total_pct=" + DoubleToString(pct, 2) +
               " limite_pct=" + DoubleToString(InpMaxAggregateRiskPercent, 2);
      return false;
   }
   return true;
}

//------------------------------------------------------------------
// MODULO 7: EXECUCAO DE OPERACOES SIMULADAS
//------------------------------------------------------------------
// v1.6.3: distancia do fechamento do tempo de referencia a media, em multiplos do ATR de referencia.
// Somente log: nao participa de nenhuma decisao.
double DistMediaAtrRef(bool &ok)
{
   ok = false;
   if(g_h_media_ref == INVALID_HANDLE || g_h_atr_ref == INVALID_HANDLE) return 0.0;
   MqlRates r4[]; ArraySetAsSeries(r4, INDEXACAO_SERIE);
   if(CopyRates(_Symbol, g_tf_ref, 0, 2, r4) < 2) return 0.0;
   double ema[]; ArraySetAsSeries(ema, INDEXACAO_SERIE);
   if(CopyBuffer(g_h_media_ref, 0, 0, 2, ema) < 2) return 0.0;
   double atr[]; ArraySetAsSeries(atr, INDEXACAO_SERIE);
   if(CopyBuffer(g_h_atr_ref, 0, 0, 2, atr) < 2) return 0.0;
   if(atr[1] <= 0.0) return 0.0;
   ok = true;
   return (r4[1].close - ema[1]) / atr[1];
}

// v1.6.3: texto de contexto para o log de entrada (tendencia e distancia)
string ContextoEntradaTxt(const ENUM_TREND tend)
{
   string t = (tend == TREND_UP) ? "ALTA" : ((tend == TREND_DOWN) ? "BAIXA" : "RANGE");
   bool ok = false; double d = DistMediaAtrRef(ok);
   return " tendencia=" + t + " dist_media_atr=" + (ok ? DoubleToString(d, 3) : "na");
}

// v1.6.2: espera a trava por ate tentativas x pausa_ms antes de desistir da ordem real
bool LockAcquireEspera(const int tentativas, const int pausa_ms)
{
   for(int t = 0; t < tentativas; t++)
   {
      if(LockAcquire()) return true;
      Sleep(pausa_ms);
   }
   return false;
}

// FASE 0: com FASE0_BLOQUEIA_REAL o corpo abaixo nao e compilado (nao ha OrderSend no build).
// Esta funcao tambem nao tem chamadores no ExecuteTrade enquanto a definicao existir.
void SendRealOrder(AnalysisResult &res, const double lote, const double sl_preco, const double tp_preco)
{
#ifdef FASE0_BLOQUEIA_REAL
   LogCSV("M7", "ordem", "bloqueada", lote, res.preco_entrada, "fase0_envio_real_removido_do_build");
#else
   if(!LockAcquireEspera(20, 100))   // v1.6.2: ate ~2 s de espera (antes: uma tentativa)
   {
      LogCSV("M7", "ordem", "bloqueada", lote, res.preco_entrada, "lock_indisponivel");
      return;
   }

   RoboState disk;
   if(!LoadStateFromDisk(disk))
   {
      LogCSV("M7", "ordem", "bloqueada", lote, res.preco_entrada, "json_ilegivel_em_disco");
      LockRelease();
      return;
   }
   if(disk.block_trading)
   {
      LogCSV("M7", "ordem", "bloqueada", lote, res.preco_entrada, "BLOCK_TRADING_disco motivo=" + disk.motivo_bloqueio);
      LockRelease();
      return;
   }
   if(disk.trades_hoje >= InpMaxTradesPerDay)
   {
      LogCSV("M7", "ordem", "bloqueada", lote, res.preco_entrada, "limite_diario trades_hoje=" + IntegerToString(disk.trades_hoje));
      LockRelease();
      return;
   }

   // v1.2 (D14): nova checagem sob lock, contra corrida entre instancias
   string motivo_seg_real = "";
   if(!GuardPosicoes(lote, res.distancia_sl, motivo_seg_real))
   {
      LogCSV("SEG", "ordem", "bloqueada", lote, res.preco_entrada, motivo_seg_real);
      LockRelease();
      return;
   }

   MqlTradeRequest req;
   MqlTradeResult  res_out;
   ZeroMemory(req);
   ZeroMemory(res_out);
   bool is_buy = (res.signal == SIGNAL_BUY);
   req.action    = TRADE_ACTION_DEAL;
   req.symbol    = _Symbol;
   req.volume    = lote;
   req.magic     = InpMagicNumber;
   req.type      = is_buy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   req.price     = is_buy ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   req.sl        = NormalizeDouble(sl_preco, _Digits);
   req.tp        = NormalizeDouble(tp_preco, _Digits);
   req.deviation = 20;
   req.type_filling = ORDER_FILLING_IOC;
   req.comment   = "KAIROS v" + KAIROS_VERSAO;

   LogCSV("M7", "ordem", "enviando", lote, req.price,
          "tipo=" + (is_buy ? "COMPRA" : "VENDA") + " SL=" + DoubleToString(req.sl, _Digits) + " TP=" + DoubleToString(req.tp, _Digits));

   bool sent = OrderSend(req, res_out);
   if(!sent || res_out.retcode != TRADE_RETCODE_DONE)
   {
      string motivo = (res_out.retcode == TRADE_RETCODE_INVALID_STOPS)
                    ? "retcode=INVALID_STOPS sem_ajuste_de_SL"
                    : "retcode=" + IntegerToString((int)res_out.retcode);
      LogCSV("M7", "ordem", "bloqueada", lote, req.price, motivo);
      LockRelease();
      return;
   }

   if(g_state.n_tickets_reais < MAX_TICKETS)
   {
      g_state.tickets_reais[g_state.n_tickets_reais] = (long)res_out.order;
      g_state.n_tickets_reais++;
   }
   g_state.trades_hoje++;
   LogCSV("M7", "ordem", "enviada", lote, res_out.price,
          "ticket=" + IntegerToString((long)res_out.order) + " retcode=" + IntegerToString((int)res_out.retcode) + ContextoEntradaTxt(res.trend));
   SaveState();
   LockRelease();
#endif
}

// KAIROS: registra cada candidato a sinal com o status (aceito ou motivo do bloqueio). So log.
void LogCandidato(const AnalysisResult &res, const string status)
{
   bool ok = false; double d = DistMediaAtrRef(ok);
   LogCSV("M2", "candidato", status, 0, res.preco_entrada,
          "tipo=" + ((res.signal == SIGNAL_BUY) ? "COMPRA" : "VENDA") +
          " tendencia=" + LabelTendencia(res.trend) +
          " dist_media_atr=" + (ok ? DoubleToString(d, 3) : "na"));
}

// Retorna "" quando a simulacao foi aberta; caso contrario, o nome do portao que barrou.
string ExecuteTrade(AnalysisResult &res)
{
   if(res.signal == SIGNAL_NONE) return "sem_sinal";
   double lote = CalculateLotSize(res.distancia_sl, res.signal);
   if(lote == 0) { LogCandidato(res, "bloqueado_lote"); return "lote"; }
   if(!CheckSwap(res.signal, lote, res.distancia_sl)) { LogCandidato(res, "bloqueado_swap"); return "swap"; }

   // v1.2 (D14): trava de posicoes e risco agregado
   string motivo_seg = "";
   if(!GuardPosicoes(lote, res.distancia_sl, motivo_seg))
   {
      LogCSV("SEG", "entrada", "bloqueada", lote, res.preco_entrada, motivo_seg);
      LogCandidato(res, "bloqueado_posicoes");
      return "posicoes";
   }
   // v1.2 (D14): re-checagem de drawdown no instante do envio
   Module8Evaluate(EquityFloatingForRisk(), EquityClosedForRisk());
   if(g_state.block_trading)
   {
      LogCSV("SEG", "entrada", "bloqueada", lote, res.preco_entrada,
             "MOTIVO: Drawdown estourado na re-checagem pre-envio motivo=" + g_state.motivo_bloqueio);
      LogCandidato(res, "bloqueado_drawdown");
      return "drawdown";
   }
   double tp_dist = res.distancia_sl * g_rr;
   double sl_preco = (res.signal == SIGNAL_BUY) ? res.preco_entrada - res.distancia_sl : res.preco_entrada + res.distancia_sl;
   double tp_preco = (res.signal == SIGNAL_BUY) ? res.preco_entrada + tp_dist : res.preco_entrada - tp_dist;
   // r4.3d: toggle de tres estados
   if(!InpDryRun)
   {
#ifdef FASE0_BLOQUEIA_REAL
      LogCSV("M7", "ordem", "real_bloqueado_fase0", lote, res.preco_entrada, "fase0: envio real removido do build");
      LogCandidato(res, "bloqueado_real_desabilitado");
      return "real_desabilitado";
#else
      if(InpEnableRealTrading) { SendRealOrder(res, lote, sl_preco, tp_preco); LogCandidato(res, "tentativa_real"); return ""; }
      LogCSV("M7", "ordem", "real_desabilitado", lote, res.preco_entrada, "InpEnableRealTrading=false");
      LogCandidato(res, "bloqueado_real_desabilitado");
      return "real_desabilitado";
#endif
   }
   if(g_state.modo_dryrun)
   {
      if(g_state.n_tickets_simulados >= MAX_TICKETS) { LogCandidato(res, "bloqueado_max_tickets"); return "max_tickets"; }
      if(g_state.sim_balance <= 0.0) g_state.sim_balance = AccountInfoDouble(ACCOUNT_BALANCE);
      if(g_state.sim_equity <= 0.0) g_state.sim_equity = g_state.sim_balance;
      int idx = g_state.n_tickets_simulados;
      g_state.sim_ticket_id[idx] = g_state.sim_next_id++;
      g_state.sim_ticket_preco_entrada[idx] = res.preco_entrada; g_state.sim_ticket_sl[idx] = sl_preco; g_state.sim_ticket_tp[idx] = tp_preco;
      g_state.sim_ticket_lote[idx] = lote; g_state.sim_ticket_tipo[idx] = (res.signal == SIGNAL_BUY) ? 1 : -1;
      g_state.sim_ticket_data_abertura[idx] = iTime(_Symbol, g_tf_op, 0);
      g_state.sim_ticket_next_roll[idx] = (long)NextRolloverAfter(TimeCurrent());
      g_state.sim_ticket_noites[idx] = 0; g_state.sim_ticket_triplo[idx] = 0; g_state.sim_ticket_swap_usd[idx] = 0.0;
      g_state.n_tickets_simulados++; g_state.trades_hoje++;
      LogCSV("M7", "simulacao", "aberta", lote, res.preco_entrada, "ID=" + IntegerToString(g_state.sim_ticket_id[idx]) + " SL=" + DoubleToString(sl_preco, _Digits) + " TP=" + DoubleToString(tp_preco, _Digits) + ContextoEntradaTxt(res.trend));
      LogCandidato(res, "aceito_simulado");
      DrawOpenTrade(idx); SaveState();
      return "";
   }
   return "modo_divergente";
}

// Portoes de entrada do candidato alinhado com a tendencia do H4, na ordem de atribuicao.
// Retorna "" se passou por todos (simulacao aberta) ou o nome do primeiro que barrou.
string DecidePortoes(AnalysisResult &res, const VerifDir &v, const bool sp_ok, const double spread_preco,
                     const double limite_sp, const bool is_owner, const int sombra_n)
{
   // 1) confluencias (so as que estao ligadas), na ordem: inclinacao, persistencia, media operacional
   if(InpExigirInclinacaoRef && !v.incl_ok)    { LogCandidato(res, "bloqueado_inclinacao");        return "h4_inclinacao"; }
   if(InpExigirPersistenciaRef && !v.pers_ok)  { LogCandidato(res, "bloqueado_persistencia");      return "h4_persistencia"; }
   if(InpExigirMediaOperacional && !v.mop_ok)  { LogCandidato(res, "bloqueado_media_operacional"); return "m15_media_op"; }

   // 2) spread (v1.2.0: depois das confluencias, so para atribuicao; continua sendo portao)
   if(!sp_ok)
   {
      LogCSV("M2", "filtro_spread", "abortado", 0, spread_preco, "Spread alto: " + DoubleToString(spread_preco, 3) + " limite=" + DoubleToString(limite_sp, 3));
      LogCandidato(res, "bloqueado_spread");
      return "spread";
   }

   // 3) portoes de estado
   if(g_state.block_trading)
   {
      LogCandidato(res, "bloqueado_" + g_state.motivo_bloqueio);
      LogCSV("M0", "on_tick", "bloqueado", 0, 0, "motivo=" + g_state.motivo_bloqueio + " sombra_registrada=" + IntegerToString(sombra_n));
      return "bloqueio_" + g_state.motivo_bloqueio;
   }
   if(g_state.trades_hoje >= InpMaxTradesPerDay)
   {
      LogCandidato(res, "bloqueado_limite_diario");
      LogCSV("M0", "limite_diario", "atingido", 0, 0, "trades_hoje=" + IntegerToString(g_state.trades_hoje) + " sombra_registrada=" + IntegerToString(sombra_n));
      return "limite_diario";
   }
   // D20: noticia bloqueia so a entrada. Sombras e candidatos ja sao registrados.
   CarregaNoticias(InpNoticiasGrauMinimo);
   string msg_nt = "";
   if(NoticiaBloqueia(InpNoticiasJanelaMin, msg_nt))
   {
      LogCSV("SEG", "noticia", "bloqueado", 0, res.preco_entrada, "MOTIVO: " + msg_nt);
      LogCandidato(res, "bloqueado_noticia");
      return "noticia";
   }
   if(!is_owner)
   {
      LogCandidato(res, "nao_dono");
      LogCSV("M0", "on_tick", "ignorado", 0, 0, "Nao sou o dono da simulacao. instance=" + g_my_instance_id);
      return "nao_dono";
   }

   // 4) portoes de execucao (lote, swap, posicoes, drawdown, tickets)
   return ExecuteTrade(res);
}

void AccrueSwapSim(const int i)
{
   int tipo = g_state.sim_ticket_tipo[i];
   double sw = (tipo == 1) ? SymbolInfoDouble(_Symbol, SYMBOL_SWAP_LONG) : SymbolInfoDouble(_Symbol, SYMBOL_SWAP_SHORT);
   datetime roll = (datetime)g_state.sim_ticket_next_roll[i]; bool triplo = IsTripleRollover(roll); double coef = triplo ? 3.0 : 1.0;
   double usd = SwapUsdPerLot(sw) * g_state.sim_ticket_lote[i] * coef;
   g_state.sim_balance += usd; g_state.sim_equity = g_state.sim_balance; g_state.lucro_realizado_dia += usd; g_state.lucro_realizado_total += usd;
   g_state.sim_ticket_swap_usd[i] += usd; g_state.sim_ticket_noites[i]++; if(triplo) g_state.sim_ticket_triplo[i] = 1;
   g_state.sim_ticket_next_roll[i] = (long)(roll + 86400);
   LogCSV("M7", "swap_noite", "cobrado", g_state.sim_ticket_lote[i], 0, "ID=" + IntegerToString(g_state.sim_ticket_id[i]) + " usd=" + DoubleToString(usd, 2) + " balance=" + DoubleToString(g_state.sim_balance, 2));
}

void RegisterStopTiming(const string motivo)
{
   MqlDateTime dt; TimeToStruct(TimeCurrent(), dt); int h = dt.hour; int faixa = 0;
   if(h >= InpNYStartH) faixa = 2; else if(h >= InpLondonStartH) faixa = 1; else faixa = 0;
   if(motivo == "SL") { g_sl_hora[h]++; g_sl_faixa[faixa]++; } else { g_tp_hora[h]++; g_tp_faixa[faixa]++; }
}

void CheckSimulatedTrades()
{
   if(g_state.sim_owner_instance_id != g_my_instance_id) return;
   if(!g_state.modo_dryrun || g_state.n_tickets_simulados == 0) return;
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID); double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   MqlRates rates[]; ArraySetAsSeries(rates, INDEXACAO_SERIE);
   bool candle_ok = (CopyRates(_Symbol, g_tf_op, 0, 2, rates) >= 2);
   double tick_value = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS); double tick_size = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   bool ok_cst = false; double valor_por_ponto = VppSimulacao(ok_cst);
   if(!ok_cst) return;
   bool changed = false;

   for(int i = 0; i < g_state.n_tickets_simulados; i++)
   {
      while(TimeCurrent() >= (datetime)g_state.sim_ticket_next_roll[i])
      {
         datetime roll = (datetime)g_state.sim_ticket_next_roll[i];
         if(IsWeekendRollover(roll)) { g_state.sim_ticket_next_roll[i] = (long)(roll + 86400); changed = true; continue; }
         AccrueSwapSim(i); changed = true;
      }
   }

   for(int i = g_state.n_tickets_simulados - 1; i >= 0; i--)
   {
      int tipo = g_state.sim_ticket_tipo[i]; double preco_in = g_state.sim_ticket_preco_entrada[i]; double sl = g_state.sim_ticket_sl[i]; double tp = g_state.sim_ticket_tp[i]; double lote = g_state.sim_ticket_lote[i];
      bool use_bar = candle_ok && (rates[1].time >= g_state.sim_ticket_data_abertura[i]);
      double hi = use_bar ? rates[1].high : 0.0; double lo = use_bar ? rates[1].low : 0.0;
      bool fechar = false; double preco_saida = 0.0; string motivo = "";
      if(tipo == 1) { if(bid <= sl || (use_bar && lo <= sl)) { fechar = true; preco_saida = sl; motivo = "SL"; } else if(bid >= tp || (use_bar && hi >= tp)) { fechar = true; preco_saida = tp; motivo = "TP"; } }
      else if(tipo == -1) { if(ask >= sl || (use_bar && hi >= sl)) { fechar = true; preco_saida = sl; motivo = "SL"; } else if(ask <= tp || (use_bar && lo <= tp)) { fechar = true; preco_saida = tp; motivo = "TP"; } }
      if(!fechar) continue;

      double direcao = (tipo == 1) ? 1.0 : -1.0; double bruto = (preco_saida - preco_in) * direcao * lote * valor_por_ponto;
      double swap_acum = g_state.sim_ticket_swap_usd[i]; int noites = g_state.sim_ticket_noites[i]; int triplo = g_state.sim_ticket_triplo[i]; long fid = g_state.sim_ticket_id[i];
      datetime t_open_draw = g_state.sim_ticket_data_abertura[i];

      for(int j = i; j < g_state.n_tickets_simulados - 1; j++)
      {
         g_state.sim_ticket_id[j] = g_state.sim_ticket_id[j+1]; g_state.sim_ticket_preco_entrada[j] = g_state.sim_ticket_preco_entrada[j+1]; g_state.sim_ticket_sl[j] = g_state.sim_ticket_sl[j+1];
         g_state.sim_ticket_tp[j] = g_state.sim_ticket_tp[j+1]; g_state.sim_ticket_lote[j] = g_state.sim_ticket_lote[j+1]; g_state.sim_ticket_tipo[j] = g_state.sim_ticket_tipo[j+1];
         g_state.sim_ticket_data_abertura[j] = g_state.sim_ticket_data_abertura[j+1]; g_state.sim_ticket_next_roll[j] = g_state.sim_ticket_next_roll[j+1];
         g_state.sim_ticket_noites[j] = g_state.sim_ticket_noites[j+1]; g_state.sim_ticket_triplo[j] = g_state.sim_ticket_triplo[j+1]; g_state.sim_ticket_swap_usd[j] = g_state.sim_ticket_swap_usd[j+1];
      }
      g_state.n_tickets_simulados--;
      g_state.sim_balance += bruto; g_state.sim_equity = g_state.sim_balance; g_state.lucro_realizado_dia += bruto; g_state.lucro_realizado_total += bruto;
      g_res_fechados++; if(noites > 0) g_res_cruzados++; g_res_bruto += bruto; g_res_swap += swap_acum;
      // KAIROS: monitor de scalping (liquido das simulacoes fechadas)
      g_ult_dur_min = (double)(TimeCurrent() - t_open_draw) / 60.0;
      g_sc_liq_total += (bruto + swap_acum); g_sc_n_total++;
      if(g_ult_dur_min < 3.0) { g_sc_liq_curto += (bruto + swap_acum); g_sc_n_curto++; }
      RegisterStopTiming(motivo);
      LogCSV("M7", "simulacao", "fechada_" + motivo, lote, preco_saida, "ID=" + IntegerToString(fid) + " Entrada=" + DoubleToString(preco_in, _Digits) + " Bruto=" + DoubleToString(bruto, 2) + " Swap=" + DoubleToString(swap_acum, 2) + " Noites=" + IntegerToString(noites) + " Triplo=" + IntegerToString(triplo) + " Liquido=" + DoubleToString(bruto + swap_acum, 2) + " dur_min=" + DoubleToString(g_ult_dur_min, 1) + " Balance=" + DoubleToString(g_state.sim_balance, 2));
      DrawCloseTrade(fid, t_open_draw, tipo, preco_in, sl, tp, preco_saida, motivo, bruto + swap_acum);
      changed = true;
   }
   if(changed) SaveState();
}

//==================================================================
// EVENTOS DO EA
//==================================================================
// r4.3d: tabela explicita de comissao por simbolo (confirmado no extrato Hantec).
// Simbolo fora da tabela retorna -1 e a inicializacao aborta. Sem valor default.
// Simbolos com comissao explicita (confirmada no extrato). Os demais usam InpDefaultCommissionPerLot.
bool ComissaoExplicita(const string sym)
{
   string b = sym;
   if(StringLen(b) > 2 && StringSubstr(b, StringLen(b) - 2) == ".h") b = StringSubstr(b, 0, StringLen(b) - 2);
   return (b == "XAUUSD" || b == "US30" || b == "US100");
}

double CommissionTableUSD(const string sym)
{
   string b = sym;
   if(StringLen(b) > 2 && StringSubstr(b, StringLen(b) - 2) == ".h") b = StringSubstr(b, 0, StringLen(b) - 2);
   if(b == "XAUUSD") return 5.0;
   if(b == "US30" || b == "US100") return 0.0;
   return InpDefaultCommissionPerLot;
}

//------------------------------------------------------------------
// D19 (v1.4): diagnostico de simbolo. So Print, nao altera decisoes.
// Compara o valor por unidade de preco por lote do EA (tick value / tick size) com o OrderCalcProfit.
// Filtrar no Experts por: DIAG_VALOR
//------------------------------------------------------------------
void DiagnosticoValorPorPonto()
{
   string sym = _Symbol;
   double contrato = SymbolInfoDouble(sym, SYMBOL_TRADE_CONTRACT_SIZE);
   double tv_loss  = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE_LOSS);
   double tv_prof  = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE_PROFIT);
   double ts       = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
   double bid      = SymbolInfoDouble(sym, SYMBOL_BID);
   string moeda_lucro = SymbolInfoString(sym, SYMBOL_CURRENCY_PROFIT);
   string moeda_conta = AccountInfoString(ACCOUNT_CURRENCY);
   double valor_ea = (ts > 0.0) ? tv_loss / ts : 0.0;
   double valor_servidor = 0.0;
   bool ok = false;
   int erro = 0;
   if(bid > 0.0)
   {
      ok = OrderCalcProfit(ORDER_TYPE_BUY, sym, 1.0, bid, bid + 1.0, valor_servidor);
      if(!ok) erro = GetLastError();
   }
   else
      erro = -1;
   double razao = (ok && valor_servidor != 0.0) ? valor_ea / MathAbs(valor_servidor) : 0.0;
   Print("DIAG_VALOR | simbolo=", sym,
         " | contrato=", DoubleToString(contrato, 4),
         " | tick_value_loss=", DoubleToString(tv_loss, 8),
         " | tick_value_profit=", DoubleToString(tv_prof, 8),
         " | tick_size=", DoubleToString(ts, 8),
         " | valor_EA_por_unidade_por_lote=", DoubleToString(valor_ea, 4),
         " | OrderCalcProfit_1lote_1unidade=", DoubleToString(valor_servidor, 4),
         " | ok=", (ok ? "true" : "false"),
         " | erro=", IntegerToString(erro),
         " | razao_EA_sobre_servidor=", DoubleToString(razao, 4),
         " | moeda_lucro=", moeda_lucro,
         " | moeda_conta=", moeda_conta);
}

//------------------------------------------------------------------
// v1.2.0: diagnostico de indexacao. So Print, nao altera decisoes.
// Mostra o que era rates[1] e rates[2] no comportamento legado (array NAO-serie) em relacao as velas reais.
// Filtrar no Experts por: DIAG_INDEXACAO
//------------------------------------------------------------------
void DiagnosticoIndexacao()
{
   MqlRates r[]; ArraySetAsSeries(r, false);
   if(CopyRates(_Symbol, g_tf_op, 0, 3, r) < 3) { Print("DIAG_INDEXACAO | copia falhou (historico ainda nao carregado)"); return; }
   datetime t0 = iTime(_Symbol, g_tf_op, 0);
   datetime t1 = iTime(_Symbol, g_tf_op, 1);
   datetime t2 = iTime(_Symbol, g_tf_op, 2);
   string leg1 = (r[1].time == t1) ? "shift1 (ultima fechada)" : ((r[1].time == t0) ? "shift0 (EM FORMACAO)" : "indefinido");
   string leg2 = (r[2].time == t2) ? "shift2 (anterior ao sinal)" : ((r[2].time == t0) ? "shift0 (EM FORMACAO)" : "indefinido");
   Print("DIAG_INDEXACAO | legado nao-serie: rates[1]=", leg1, " | rates[2]=", leg2,
         " | tempo_op=", TFTxt(g_tf_op),
         " | correcao_serie_ativa=", (INDEXACAO_SERIE ? "sim" : "nao"));
}

// D22: le o dono e o ultimo batimento direto do JSON do simbolo.
bool LeDonoSimbolo(string &dono, datetime &bat)
{
   dono = ""; bat = 0;
   string t = "";
   if(!FileIsExist(SimFileName()) || !ReadTextFile(SimFileName(), t)) return false;
   dono = JsonGetScalar(t, "sim_owner_instance_id");
   bat  = StringToTime(JsonGetScalar(t, "last_update_timestamp"));
   return true;
}

// D22: se o dono nao da batimento ha mais de 180 s, esta instancia assume a simulacao deste simbolo.
void TentaReassumirDono()
{
   if(!g_persist_enabled) return;
   if(g_state.sim_owner_instance_id == g_my_instance_id) return;
   string dono = ""; datetime bat = 0;
   if(!LeDonoSimbolo(dono, bat)) return;
   if(dono == g_my_instance_id) { g_state.sim_owner_instance_id = dono; return; }
   bool parado = (StringLen(dono) == 0 || bat <= 0 || TimeCurrent() - bat > 180);
   if(!parado) { g_state.sim_owner_instance_id = dono; return; }
   if(!LockAcquire()) return;
   g_state.sim_owner_instance_id = g_my_instance_id;
   LogCSV("M9", "dono_simulacao", "reassumido", 0, 0, "instance=" + g_my_instance_id + " simbolo=" + _Symbol);
   SaveState();
   LockRelease();
}

int OnInit()
{
   // Tag da configuracao: entra no nome de todos os arquivos. Precisa vir antes de qualquer LogCSV.
   // Sufixo das flags: _MOP, _INC<N>, _PER<N> (nessa ordem) ou _BASE quando todas estao desligadas.
   string sufixo_flags = "";
   if(InpExigirMediaOperacional) sufixo_flags += "_MOP";
   if(InpExigirInclinacaoRef)    sufixo_flags += "_INC" + IntegerToString(InpInclinacaoN);
   if(InpExigirPersistenciaRef)  sufixo_flags += "_PER" + IntegerToString(InpPersistenciaN);
   if(sufixo_flags == "") sufixo_flags = "_BASE";
   g_cfg_tag = StringSubstr(EnumToString(InpTFOperacional), 7) + "_" +
               StringSubstr(EnumToString(InpTFReferencia), 7) + "_" +
               ((InpMediaTipo == MEDIA_SMA) ? "SMA" : "EMA") + IntegerToString(InpMediaPeriodo) +
               "_B" + IntegerToString((int)MathRound(InpBandaAtr * 1000.0)) + sufixo_flags;

   g_my_instance_id = "chart_" + IntegerToString(ChartID());
   LogCSV("M0", "init", "inicio", 0, 0, "versao=" + KAIROS_VERSAO + " instance=" + g_my_instance_id + " config=" + g_cfg_tag);

#ifdef FASE0_BLOQUEIA_REAL
   // Fase 0: o EA so inicia em simulacao. O envio real nao existe neste build.
   if(!InpDryRun || InpEnableRealTrading)
   {
      LogCSV("M0", "init", "abortado", 0, 0, "Fase 0: exige InpDryRun=true e InpEnableRealTrading=false");
      Alert("KAIROS v" + KAIROS_VERSAO + ": fase 0 exige InpDryRun=true e InpEnableRealTrading=false. EA nao iniciado.");
      return INIT_FAILED;
   }
#endif

   LogTimezone();
   if(InpRolloverHour < 0 || InpRolloverHour > 23) { LogCSV("M0", "init", "abortado", 0, 0, "InpRolloverHour invalido"); return INIT_FAILED; }
   if(InpLondonStartH < 0 || InpLondonStartH > 23 || InpNYStartH < 0 || InpNYStartH > 23 || InpLondonStartH >= InpNYStartH) { LogCSV("M0", "init", "abortado", 0, 0, "Horarios invalidos"); return INIT_FAILED; }
   // KAIROS: validacao dos tempos e das medias
   if(InpTFOperacional != PERIOD_M2 && InpTFOperacional != PERIOD_M5 && InpTFOperacional != PERIOD_M15) { LogCSV("M0", "init", "abortado", 0, 0, "InpTFOperacional deve ser M2, M5 ou M15"); return INIT_FAILED; }
   if(PeriodSeconds(InpTFReferencia) <= PeriodSeconds(InpTFOperacional)) { LogCSV("M0", "init", "abortado", 0, 0, "Tempo de referencia deve ser maior que o operacional"); return INIT_FAILED; }
   if(InpMediaPeriodo < 2) { LogCSV("M0", "init", "abortado", 0, 0, "InpMediaPeriodo deve ser >= 2"); return INIT_FAILED; }
   if(InpBandaAtr < 0.0) { LogCSV("M0", "init", "abortado", 0, 0, "InpBandaAtr nao pode ser negativa"); return INIT_FAILED; }
   if(InpMediaOperacionalPeriodo < 2) { LogCSV("M0", "init", "abortado", 0, 0, "InpMediaOperacionalPeriodo deve ser >= 2"); return INIT_FAILED; }
   if(InpInclinacaoN < 1 || InpInclinacaoN > 50) { LogCSV("M0", "init", "abortado", 0, 0, "InpInclinacaoN deve estar entre 1 e 50"); return INIT_FAILED; }
   if(InpInclinacaoK < 0.0) { LogCSV("M0", "init", "abortado", 0, 0, "InpInclinacaoK nao pode ser negativo"); return INIT_FAILED; }
   if(InpPersistenciaN < 1 || InpPersistenciaN > PERS_CAP) { LogCSV("M0", "init", "abortado", 0, 0, "InpPersistenciaN deve estar entre 1 e 20"); return INIT_FAILED; }
   if(InpSlippagePips < 0.0) { LogCSV("M0", "init", "abortado", 0, 0, "InpSlippagePips nao pode ser negativo"); return INIT_FAILED; }
   g_tf_op  = InpTFOperacional;
   g_tf_ref = InpTFReferencia;
   long razao = (long)PeriodSeconds(g_tf_ref) / (long)PeriodSeconds(g_tf_op);
   if(razao < 12 || razao > 16)
      LogCSV("M0", "init", "aviso_razao", 0, 0, "razao_referencia_operacional=" + IntegerToString(razao) + " fora de 12 a 16 (nao bloqueia)");
   if(g_tf_op == PERIOD_M2)
      LogCSV("M0", "init", "aviso_uso", 0, 0, "M2 restrito a pesquisa (regra de scalping da mesa)");
   LogCSV("M0", "init", "tempos", 0, 0, "operacional=" + TFTxt(g_tf_op) + " referencia=" + TFTxt(g_tf_ref) + " media=" + ((InpMediaTipo == MEDIA_SMA) ? "SMA" : "EMA") + IntegerToString(InpMediaPeriodo) + " banda=" + DoubleToString(InpBandaAtr, 3) +
          " media_op=" + ((InpMediaOperacionalTipo == MEDIA_SMA) ? "SMA" : "EMA") + IntegerToString(InpMediaOperacionalPeriodo) + (InpExigirMediaOperacional ? "_on" : "_off") +
          " inclinacao=" + (InpExigirInclinacaoRef ? "on(N=" + IntegerToString(InpInclinacaoN) + ";k=" + DoubleToString(InpInclinacaoK, 2) + ")" : "off") +
          " persistencia=" + (InpExigirPersistenciaRef ? "on(N=" + IntegerToString(InpPersistenciaN) + ")" : "off") +
          " slippage_pips=" + DoubleToString(InpSlippagePips, 2) + " config=" + g_cfg_tag);
   string msg = ""; if(!ValidateSymbolAndAccount(msg)) { LogCSV("M0", "init", "abortado", 0, 0, msg); return INIT_FAILED; }
   g_comissao_usd_lote = CommissionTableUSD(_Symbol);
   if(!ComissaoExplicita(_Symbol)) LogCSV("M0", "init", "comissao_padrao", 0, 0, "simbolo fora da tabela; usando InpDefaultCommissionPerLot=" + DoubleToString(g_comissao_usd_lote, 2));
   DiagnosticoValorPorPonto();   // D19: so Print
   DiagnosticoIndexacao();       // v1.2.0: so Print
   g_h_media_ref = iMA(_Symbol, g_tf_ref, InpMediaPeriodo, 0, (InpMediaTipo == MEDIA_SMA) ? MODE_SMA : MODE_EMA, PRICE_CLOSE);
   g_h_atr_ref = iATR(_Symbol, g_tf_ref, 14);
   g_h_atr_op = iATR(_Symbol, g_tf_op, 14);
   g_h_media_op = iMA(_Symbol, g_tf_op, InpMediaOperacionalPeriodo, 0, (InpMediaOperacionalTipo == MEDIA_SMA) ? MODE_SMA : MODE_EMA, PRICE_CLOSE);
   if(g_h_media_ref == INVALID_HANDLE || g_h_atr_ref == INVALID_HANDLE || g_h_atr_op == INVALID_HANDLE || g_h_media_op == INVALID_HANDLE) { LogCSV("M0", "init", "abortado", 0, 0, "Falha handles"); return INIT_FAILED; }
   ArrayInitialize(g_sl_hora, 0); ArrayInitialize(g_tp_hora, 0); ArrayInitialize(g_sl_faixa, 0); ArrayInitialize(g_tp_faixa, 0);
   LogSwapInfo();
   string modo_txt = InpDryRun ? "DryRun" : (InpEnableRealTrading ? "RealTrading" : "RealDesabilitado");
   LogCSV("M0", "init", "modo=" + modo_txt, 0, 0, "InpDryRun=" + (InpDryRun ? "true" : "false") + " InpEnableRealTrading=" + (InpEnableRealTrading ? "true" : "false"));

   // Fase 0: prepara o CSV de candidatos (pasta + cabecalho na primeira linha)
   if(StringLen(InpCsvPasta) > 0) FolderCreate(InpCsvPasta);
   if(CandCsvEscreve(""))
      LogCSV("M0", "init", "csv_candidatos", 0, 0, "arquivo=MQL5\\Files\\" + CandCsvPath());
   else
      LogCSV("M0", "init", "csv_candidatos_falha", 0, 0, "nao foi possivel criar " + CandCsvPath() + " erro=" + IntegerToString(GetLastError()));

   int r = InitPersistence(); if(r != INIT_SUCCEEDED) return r;
   EventSetTimer(1);   // D20: atualiza calendario e alerta de noticia
   if(g_state.modo_dryrun && g_state.sim_balance <= 0.0) { g_state.sim_balance = AccountInfoDouble(ACCOUNT_BALANCE); g_state.sim_equity = g_state.sim_balance; }

   // v1.6 (D22): dono POR SIMBOLO, lido do JSON do simbolo (fonte da verdade)
   string dono_disco = ""; datetime bat_disco = 0;
   LeDonoSimbolo(dono_disco, bat_disco);
   bool dono_vazio  = (StringLen(dono_disco) == 0);
   bool dono_meu    = (dono_disco == g_my_instance_id);
   bool dono_parado = (!dono_vazio && !dono_meu && (bat_disco <= 0 || TimeCurrent() - bat_disco > 180));
   if(dono_vazio || dono_parado)
   {
      if(LockAcquire())
      {
         g_state.sim_owner_instance_id = g_my_instance_id;
         LogCSV("M9", "dono_simulacao", dono_parado ? "reassumido" : "eleito", 0, 0, "instance=" + g_my_instance_id + " simbolo=" + _Symbol);
         SaveState();
         LockRelease();
      }
      else LogCSV("M9", "dono_simulacao", "nao_elegivel", 0, 0, "instance=" + g_my_instance_id + " lock_indisponivel");
   }
   else if(dono_meu) g_state.sim_owner_instance_id = g_my_instance_id;
   else
   {
      g_state.sim_owner_instance_id = dono_disco;
      LogCSV("M9", "dono_simulacao", "outra_instancia", 0, 0, "dono=" + dono_disco + " simbolo=" + _Symbol);
   }

   RedrawOpenTrades(); LockEnsureExists();
   Module8Evaluate(EquityFloatingForRisk(), EquityClosedForRisk());
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   if(g_persist_enabled && (g_pico_dirty || g_save_pending)) SaveState();
   LockRelease();

   // Fase 0: candidatos ainda abertos viram linha com desfecho "aberta_no_fim" (sem R)
   long abertas_fim = 0;
   int n_cs = ArraySize(g_cs);
   for(int i = 0; i < n_cs; i++)
   {
      if(g_cs[i].st == 0) { CandEscreveSemFechar(g_cs[i], "aberta_no_fim"); abertas_fim++; }
   }
   LogCSV("M2", "candidatos_resumo", "info", 0, 0,
          "criados=" + IntegerToString(g_cs_total) + " linhas_gravadas=" + IntegerToString(g_cs_gravadas) +
          " abertos_no_fim=" + IntegerToString(abertas_fim) + " nao_acompanhados=" + IntegerToString(g_cs_cheia) +
          " csv_falhas=" + IntegerToString(g_cs_csv_falha) + " arquivo=" + CandCsvPath());

   if(g_res_fechados > 0)
   {
      double pct = 100.0 * (double)g_res_cruzados / (double)g_res_fechados;
      LogCSV("M10", "resumo", "info", 0, 0, "fechados=" + IntegerToString(g_res_fechados) + " cruzaram_dia=" + IntegerToString(g_res_cruzados) + " pct_cruzam=" + DoubleToString(pct, 1) + " bruto=" + DoubleToString(g_res_bruto, 2) + " swap=" + DoubleToString(g_res_swap, 2) + " liquido=" + DoubleToString(g_res_bruto + g_res_swap, 2));
   }

   long passaram = g_sw_avaliadas - g_sw_bloqueadas;
   double custo_medio = (g_sw_avaliadas > 0) ? g_sw_custo_sum / (double)g_sw_avaliadas : 0.0;
   LogCSV("M10", "resumo_filtro_swap", "info", 0, 0, "avaliadas=" + IntegerToString(g_sw_avaliadas) + " bloqueadas=" + IntegerToString(g_sw_bloqueadas) + " passaram=" + IntegerToString(passaram) + " custo_noite_medio=" + DoubleToString(custo_medio, 2) + " filtro=" + (InpSwapFilter ? "on" : "off"));

   SombraResumo();

   string nomes[3]; nomes[0] = "madrugada"; nomes[1] = "londres"; nomes[2] = "ny_tarde";
   for(int f = 0; f < 3; f++)
   {
      int tot = g_sl_faixa[f] + g_tp_faixa[f]; double pct_sl = (tot > 0) ? 100.0 * g_sl_faixa[f] / tot : 0.0;
      LogCSV("M10", "stops_faixa", "info", 0, 0, "faixa=" + nomes[f] + " sl=" + IntegerToString(g_sl_faixa[f]) + " tp=" + IntegerToString(g_tp_faixa[f]) + " pct_sl=" + DoubleToString(pct_sl, 1));
   }
   for(int h = 0; h < 24; h++)
   {
      int tot = g_sl_hora[h] + g_tp_hora[h]; if(tot == 0) continue;
      double pct_sl = 100.0 * g_sl_hora[h] / tot;
      LogCSV("M10", "stops_hora", "info", 0, 0, "hora=" + IntegerToString(h) + " sl=" + IntegerToString(g_sl_hora[h]) + " tp=" + IntegerToString(g_tp_hora[h]) + " pct_sl=" + DoubleToString(pct_sl, 1));
   }

   ApagaAlertaNoticia("KAI_NOT");
   ObjectsDeleteAll(0, "KAI_PNL_");
   EventKillTimer();
   IndicatorRelease(g_h_media_ref); IndicatorRelease(g_h_atr_ref); IndicatorRelease(g_h_atr_op); IndicatorRelease(g_h_media_op);
   LogCSV("M0", "deinit", "encerrado", 0, 0, "reason=" + IntegerToString(reason));
}

// D21 (avaliacao): painel de acompanhamento. Somente leitura: nao altera estado de decisao.
void PainelLinha(const int idx, const string texto, const color cor)
{
   string nome = "KAI_PNL_" + IntegerToString(idx);
   bool esq = (InpPainelLado == PAINEL_ESQUERDA);
   if(ObjectFind(0, nome) < 0)
   {
      ObjectCreate(0, nome, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, nome, OBJPROP_FONTSIZE, 8);
      ObjectSetString(0, nome, OBJPROP_FONT, "Consolas");
      ObjectSetInteger(0, nome, OBJPROP_SELECTABLE, false);
   }
   // v1.6.2: lado e posicao sao aplicados a cada atualizacao, para mudar sem recriar o objeto
   ObjectSetInteger(0, nome, OBJPROP_CORNER, esq ? CORNER_LEFT_UPPER : CORNER_RIGHT_UPPER);
   ObjectSetInteger(0, nome, OBJPROP_ANCHOR, esq ? ANCHOR_LEFT_UPPER : ANCHOR_RIGHT_UPPER);
   ObjectSetInteger(0, nome, OBJPROP_XDISTANCE, 10);
   ObjectSetInteger(0, nome, OBJPROP_YDISTANCE, (esq ? PAINEL_Y_ESQ : 30) + idx * 14);
   ObjectSetString(0, nome, OBJPROP_TEXT, texto);
   ObjectSetInteger(0, nome, OBJPROP_COLOR, cor);
}

void PainelAtualiza()
{
   if(!InpPainelMostrar) { ObjectsDeleteAll(0, "KAI_PNL_"); return; }
   if(!g_persist_enabled) return;

   bool dry = g_state.modo_dryrun;
   bool dono = (g_state.sim_owner_instance_id == g_my_instance_id);
   double eq_fech = EquityClosedForRisk();
   double eq_flut = EquityFloatingForRisk();
   double pico = g_state.pico_equity;
   double dd_total = (pico > 0.0) ? 100.0 * (pico - eq_fech) / pico : 0.0;
   double ini_dia = g_state.equity_inicio_dia;
   double dd_dia = (ini_dia > 0.0) ? 100.0 * (ini_dia - eq_flut) / ini_dia : 0.0;

   int n_sym = 0, n_tot = 0; double risco = 0.0;
   if(dry) { n_sym = g_state.n_tickets_simulados; n_tot = n_sym; risco = RiskOpenSim(); }
   else
   {
      n_sym = CountOpenPositionsMagic(InpMagicNumber, _Symbol);
      n_tot = CountOpenPositionsMagic(InpMagicNumber);
      int dummy = 0; risco = RiskOpenReal(dummy);
   }
   double saldo_ref = SaldoParaRisco();
   double pct_risco = (saldo_ref > 0.0) ? 100.0 * risco / saldo_ref : 0.0;

   ENUM_TREND tr = CheckContext();   // leitura do tempo de referencia; nao altera estado
   string tendencia = (tr == TREND_UP) ? "ALTA" : ((tr == TREND_DOWN) ? "BAIXA" : "RANGE");

   // proximo evento do filtro de noticias (lista carregada pelo RiscoComum)
   datetime agora = TimeCurrent();
   datetime melhor = 0; string nome_ev = "";
   for(int i = 0; i < g_nn; i++)
   {
      if(g_nots[i].t < agora) continue;
      if(melhor == 0 || g_nots[i].t < melhor) { melhor = g_nots[i].t; nome_ev = g_nots[i].nome + " (" + g_nots[i].moeda + ")"; }
   }
   string prox = "nenhum no filtro";
   if(melhor > 0)
      prox = nome_ev + " em " + IntegerToString((int)((melhor - agora) / 60)) + " min, " + HoraSrvTxt(melhor) + " srv";
   bool na_janela = (EventoNaJanela(InpNoticiasJanelaMin) >= 0);

   color c_ok = clrLime, c_alerta = clrOrange, c_txt = clrWhite;
   bool bloqueio = (g_state.block_trading);
   bool dd_alerta = (dd_dia >= InpMaxDailyDD * 0.7 || dd_total >= InpMaxTotalDD * 0.7);

   PainelLinha(0, "KAIROS v" + KAIROS_VERSAO + " | " + (dry ? "DRYRUN" : "REAL") + " | " + _Symbol + " " + TFTxt(g_tf_op) + " | " + g_cfg_tag + " | dono: " + (dono ? "sim" : "nao"), c_txt);
   PainelLinha(1, "Tendencia " + TFTxt(g_tf_ref) + ": " + tendencia + " | Bloqueio: " + (bloqueio ? g_state.motivo_bloqueio : "nenhum"),
               bloqueio ? clrRed : c_ok);
   PainelLinha(2, "Equity agregado: " + DoubleToString(eq_fech, 2) + " | flutuante: " + DoubleToString(eq_flut, 2), c_txt);
   PainelLinha(3, "Pico: " + DoubleToString(pico, 2) + " | DD total: " + DoubleToString(dd_total, 2) + "% (limite " + DoubleToString(InpMaxTotalDD, 1) + "%)", c_txt);
   PainelLinha(4, "DD diario: " + DoubleToString(dd_dia, 2) + "% (limite " + DoubleToString(InpMaxDailyDD, 1) + "%)", dd_alerta ? c_alerta : c_txt);
   PainelLinha(5, "Trades hoje (este simbolo): " + IntegerToString(g_state.trades_hoje) + " / " + IntegerToString(InpMaxTradesPerDay), c_txt);
   PainelLinha(6, "Posicoes ativo: " + IntegerToString(n_sym) + " / " + IntegerToString(InpMaxOpenPositionsPerSymbol) +
               " | conta: " + IntegerToString(n_tot) + " / " + IntegerToString(InpMaxOpenPositions), c_txt);
   PainelLinha(7, "Risco aberto: " + DoubleToString(risco, 2) + " (" + DoubleToString(pct_risco, 2) + "%) limite " +
               DoubleToString(InpMaxAggregateRiskPercent, 1) + "%", (pct_risco >= InpMaxAggregateRiskPercent * 0.7) ? c_alerta : c_txt);
   if(MQLInfoInteger(MQL_TESTER))
   {
      PainelLinha(8, "Noticia: inativa no testador (sem calendario)", clrOrange);
      PainelLinha(9, "Proxima: indisponivel no testador", clrOrange);
   }
   else
   {
      PainelLinha(8, "Noticia: " + (na_janela ? "BLOQUEIA ENTRADAS" : "livre"), na_janela ? clrRed : c_ok);
      PainelLinha(9, "Proxima: " + prox, c_txt);
   }
   PainelLinha(10, (g_ult_seg == "") ? "Ultimo SEG: nenhum"
               : "Ultimo SEG " + TimeToString(g_ult_seg_t, TIME_DATE | TIME_MINUTES) + ": " + g_ult_seg,
               (g_ult_seg == "") ? c_txt : c_alerta);
   PainelLinha(11, "Atualizado: " + TimeToString(agora, TIME_SECONDS), c_txt);
   // KAIROS: monitor de scalping (aproximado: duracao medida a partir do inicio do candle operacional)
   double pct_curto = (g_sc_liq_total > 0.0) ? 100.0 * g_sc_liq_curto / g_sc_liq_total : 0.0;
   PainelLinha(12, "Scalping <3min: " + ((g_sc_n_total > 0) ? (DoubleToString(pct_curto, 1) + "% do lucro liq. (limite 30%)") : "sem trades fechados"),
               (g_sc_n_total > 0 && pct_curto >= 30.0) ? clrRed : c_txt);
   // Fase 0: contadores da coleta de candidatos
   long abertos_c = 0;
   int n_c = ArraySize(g_cs);
   for(int i = 0; i < n_c; i++) { if(g_cs[i].st == 0) abertos_c++; }
   PainelLinha(13, "Coleta fase 0: candidatos " + IntegerToString(g_cs_total) + " | abertos " + IntegerToString(abertos_c) +
               " | gravados " + IntegerToString(g_cs_gravadas) + " | csv_falha " + IntegerToString(g_cs_csv_falha),
               (g_cs_csv_falha > 0) ? clrRed : c_txt);
   ChartRedraw();
}

// D20: calendario e alerta de noticia. Nao decide nada; so atualiza o estado usado no OnTick.
void OnTimer()
{
   AtualizaAlertaNoticia("KAI_NOT", 10, 110, InpNoticiasJanelaMin, 1, InpNoticiasGrauMinimo);
   TentaReassumirDono();
   PainelAtualiza();
}

void OnTick()
{
   if(!g_persist_enabled) return;

   // 1. Modulo 8 sobre equity
   Module8Evaluate(EquityFloatingForRisk(), EquityClosedForRisk());

   // 2. Reset diario
   if(ApplyDailyReset(g_state)) SaveState();

   // Throttle do pico (P4)
   if((TimeCurrent() - g_last_save_time) >= PICO_SAVE_SEC) SaveState();   // pico pendente OU heartbeat (8.2.5)

   // 3. Simulacao (so o dono)
   bool is_owner = (g_state.sim_owner_instance_id == g_my_instance_id);
   if(is_owner) CheckSimulatedTrades();

   // Sombras e candidatos acompanhados a cada tick
   CheckShadows();
   CheckCandidatos();

   // Analise somente em novo candle do tempo operacional
   static datetime ultimo_candle = 0;
   datetime candle_atual = iTime(_Symbol, g_tf_op, 0);
   if(candle_atual == ultimo_candle) return;
   ultimo_candle = candle_atual;

   // 4. Contexto do tempo de referencia e padroes do ultimo candle fechado, nas duas direcoes
   ENUM_TREND trend = CheckContext();

   Padroes pad;
   AvaliaPadroes(pad);
   if(!pad.ok) return;

   bool cand_buy  = (pad.pin_buy  || pad.eng_buy);
   bool cand_sell = (pad.pin_sell || pad.eng_sell);

   // Analise para a direcao alinhada com a tendencia (a unica que pode virar entrada)
   AnalysisResult res; InitAnalysis(res, trend);
   if(trend != TREND_RANGE) res = CheckPriceAction(trend, pad);

   // 5. Sombra pin_body_dir SEMPRE (antes de qualquer bloqueio ou limite)
   int sombra_n = 0;
   if(res.has_shadow) { RegisterShadow(res.sh_tipo, res.sh_entry, res.sh_sl, res.sh_atr); sombra_n = 1; }

   // 6. Valores brutos de todas as verificacoes (so quando ha candidato) e spread do momento
   CtxVerif cx; InitCtx(cx);
   if(cand_buy || cand_sell) ColetaContexto(cx, trend);

   double spread_preco = 0.0; double limite_sp = 0.0;
   bool sp_ok = SpreadOk(pad.atr_op, spread_preco, limite_sp);

   // 7. Cada direcao com gatilho valido vira candidato (compra primeiro, depois venda)
   for(int dir = 1; dir >= -1; dir -= 2)
   {
      if(dir == 1 && !cand_buy) continue;
      if(dir == -1 && !cand_sell) continue;

      VerifDir v;
      AvaliaVerif(dir, cx, v);

      string barrado = "";
      if(!v.zona_ok) barrado = "h4_zona_range";
      else barrado = DecidePortoes(res, v, sp_ok, spread_preco, limite_sp, is_owner, sombra_n);

      CriaCandidato(dir, pad, cx, v, barrado, spread_preco);
   }

   // Registro de bloqueio global quando so houve sombra pin_body_dir (comportamento herdado)
   if(res.signal == SIGNAL_NONE && sombra_n > 0 && g_state.block_trading)
      LogCSV("M0", "on_tick", "bloqueado", 0, 0, "motivo=" + g_state.motivo_bloqueio + " sombra_registrada=" + IntegerToString(sombra_n));
}
//+------------------------------------------------------------------+
