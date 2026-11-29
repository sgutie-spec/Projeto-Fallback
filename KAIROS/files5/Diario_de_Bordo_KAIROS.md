# Diario de Bordo: KAIROS (SGUTIE)

Registro cronologico das decisoes, alteracoes de codigo, testes e pareceres.
Cada entrada indica o que foi feito, o resultado observado e o parecer.
Entradas com status **pendente** ainda dependem de teste ou de decisao do PO.

Legenda de fase: **Projeto** (decisao de escopo), **Codigo** (alteracao do EA),
**Verificacao** (compilacao ou validacao), **Teste** (DryRun ou backtest), **Decisao** (escolha do PO),
**Correcao** (ajuste de afirmacao anterior), **Incidente** (evento fora do plano), **Versao** (controle de versao).

---

## Resumo do estado atual

| Item | Situacao |
|---|---|
| Versao atual do EA | **KAIROS v1.1.0** (arquivo `KAIROS_v1_1_0.mq5`) |
| Versoes anteriores | v1.0.0 (24/11, compilada em 24/11 e 26/11). Arquivo `KAIROS_v1_0_0.mq5` substituido nesta entrega |
| Magic number (codigo) | 20261201 |
| Referencia do nome | Galatas 6:9 ("no tempo proprio colheremos") |
| Tendencia (tempo de referencia) | Fechamento fora da zona RANGE em volta da media de referencia (`InpBandaAtr`, padrao 0,10 x ATR) |
| Confluencia | Flag `InpExigirMediaOperacional` (padrao `false`). Quando ligada: fechamento do tempo operacional acima/abaixo da media operacional (padrao EMA 200 do M15, sem banda) |
| Regra anterior | Removida na v1.1.0: confluencia pela faixa do H4 contra o fechamento do M15 (existia na v1.0.0 de 26/11) |
| Compilacao | **v1.1.0 ainda nao compilada** |
| Tempo operacional aceito | M2 (so pesquisa), M5, M15 |
| Nomes de arquivo | Incluem a configuracao (`_M15_H4_EMA200_B100`) e o sufixo `_MOP` quando a flag esta ligada. A versao nao entra no nome |
| Envio real | Ligado na conta de 27/11 (ver incidente de 27/11). Deveria estar desligado ate o Bloco F |
| Testes em DryRun | Nenhum concluido com a versao atual |

---

## Entradas

### 17/11/2026 | Projeto | Kick-off

- **Acao:** definicao do modelo "EnhancedX" (2 etapas) para a mesa RZR Funded, com objetivo de aprovacao em janeiro de 2027. Projeto inicial chamado EA_Alpha_RZR_EnhancedX.
- **Resultado:** plano de projeto, RACI e roadmap criados.
- **Parecer:** aprovado como estrutura de risco (DD diario 4%, DD total 8%, estatico).
- **Observacao:** esses limites ainda nao foram refletidos no KAIROS, que usa 2% e 5% (pendencia P2).

### 18/11/2026 | Codigo | Base de entrada do Alpha-Bot

- **Acao:** estruturacao do codigo base de entrada.
- **Resultado:** compilou com sucesso (segundo o plano de projeto).
- **Parecer:** o trabalho passou ao KAIROS, derivado do RoboTrader Salomao v1.6.3. O Alpha-Bot ficou para tras.

### 24/11/2026 | Codigo | Especificacao e codigo do KAIROS v1.0.0 gerados

- **Acao:** geracao da especificacao funcional e tecnica, do EA `KAIROS_v1_0_0.mq5` e do modulo `RiscoComum.mqh` (versao 2.02).
- **Resultado:** codigo gerado sem compilar nem testar. A especificacao declara "nao compilado e nao testado".
- **Parecer:** base consistente, mas com pontos a validar: calibracao da banda, swap em modo de juros (base de 365 dias) e reconciliacao ausente.

### 24/11/2026 | Verificacao | Revisao critica da primeira versao

Inconsistencias identificadas entre documentos e codigo:

- Drawdown: plano Alpha-Bot (4% diario, 8% total) contra KAIROS (2% diario, 5% total).
- Janela de noticia: 10 minutos na especificacao, 30 minutos nas instrucoes do projeto.
- O plano Alpha-Bot pedia M15 ou H1; o KAIROS usava M2 ou M5.
- Regra de scalping da mesa (30% do lucro liquido em trades abaixo de 3 minutos) exige cuidado com M2.
- Parametros sem efeito: `InpReconcileIntervalSec` e `SIM_BALANCE_INICIAL`.

- **Parecer:** drawdown e janela de noticia continuam pendentes de decisao do PO (P2 e P3).

### 24/11/2026 | Verificacao | Compilacao no MetaEditor

- **Acao:** F7 no `KAIROS_v1_0_0.mq5` com `RiscoComum.mqh` na mesma pasta.
- **Resultado:** `0 errors, 0 warnings, 5117 ms`.
- **Parecer:** confirma sintaxe, tipos e includes. Nao confirma logica, conexao com a corretora nem calculos de lote e swap.

### 24/11/2026 | Decisao | Conta de teste e presets

- **Acao:** PO escolheu conta demo Hantec (hedge, USD, saldo inicial 10.620,24), por ser a mesma corretora da RZR Funded.
- **Decisao:** inputs de tempo, media, periodo e banda livres, com comentario documentando o preset Salomao (M15/H4/EMA 200/banda 0,10) e o preset KAIROS (M5/H1). Sem seletor unico de preset.
- **Decisao:** aceitar M2, M5 e M15 como tempo operacional, com M2 restrito a pesquisa.
- **Decisao:** a verificacao de conta hedge (`ContaCompativel`) NAO entra nesta versao, por simplicidade.

### 24/11/2026 | Verificacao | Comparacao com o Salomao

- **Acao:** leitura do `RoboTrader_Salomao_v1_6_3.mq5` para confirmar que o preset M15/H4 reproduz a logica do original.
- **Resultado:** conferidos por busca no codigo, com equivalencia em:
  - Tendencia: H4, EMA 200, banda 0,10 (fixos no Salomao; inputs com o mesmo padrao no KAIROS).
  - ATR de referencia e operacional: periodo 14.
  - Gatilho: pin bar com corpo < 30% do candle e sombra >= 2x corpo, mais engolfo.
  - Spread: limite de 0,10 x ATR operacional, com piso de 2 pontos ou stops level.
  - Stop e R:R por ativo: XAUUSD 1,5/2,0, US30 1,5/1,5, US100 1,5/2,0, demais pelos inputs (1,5 e 2,0).
- **Diferencas conhecidas:** magic (20261113 no Salomao, 20261201 no KAIROS), nomes de arquivo, nome da trava (`RoboTrader_Lock` e `Kairos_Lock`).
- **Limite da verificacao:** conferido por pontos-chave, nao por diff linha a linha.
- **Parecer:** o preset M15/H4/EMA 200/banda 0,10 deve reproduzir o Salomao. So sera confirmado com DryRun comparado ou com diff completo.

### 24/11/2026 | Correcao | Monitor de scalping

- **Acao:** revisao de uma afirmacao anterior.
- **Correcao:** havia sido dito que o erro da duracao em M5 podia chegar a 5 minutos. Estava superestimado. A entrada e avaliada no primeiro tick do candle novo, entao a duracao medida a partir do inicio do candle fica proxima da real.
- **Parecer:** o monitor continua aproximado e reinicia com o EA. A especificacao (item 9) deve ser atualizada (P10).

### 24/11/2026 | Codigo | M15 aceito e tag de configuracao nos arquivos

- **Acao:**
  1. `InpTFOperacional` aceita M2, M5 e M15.
  2. Variavel global `g_cfg_tag` montada no inicio do `OnInit`.
  3. Arquivos de estado, log e simulacao levam a tag no nome.
  4. `AggregateSimBalance` varre apenas arquivos da mesma tag.
  5. Linha `M0 | init | tempos` inclui `config=<tag>`. O painel mostra a tag na primeira linha.
- **Resultado:** arquivo gerado e compilado (0 errors, 0 warnings).
- **Parecer:** ao mudar tempo, media ou banda, o robo usa arquivos novos, sem herdar DD, contador de trades ou saldo base de outro teste.

### 24/11/2026 | Decisao | Referencia do nome KAIROS

- **Acao:** a referencia "1 Reis 3" estava no cabecalho, mas e do Salomao. Foram sugeridas alternativas (Eclesiastes 3:1, Galatas 6:9, Marcos 1:15). A palavra grega kairos significa "tempo oportuno", diferente de chronos (tempo cronologico).
- **Decisao:** usar **Galatas 6:9** ("no tempo proprio colheremos").
- **Resultado:** cabecalho atualizado. Nenhuma logica alterada.

### 24/11/2026 | Decisao | Regra de confluencia (primeira versao, so venda)

- **Motivacao do PO:** o movimento de baixa deve ser considerado tanto no tempo maior quanto no menor.
- **Decisao:** confluencia por fechamento do tempo operacional contra a faixa da media de referencia (H4).
- **Resultado:** implementada so para venda. O nome do input descrevia uma direcao, o que o PO apontou como inconsistente.

### 24/11/2026 | Decisao | Regra simetrica

- **Decisao do PO:** opcao A (simetrica), input renomeado para `InpExigirConfluenciaOperacional`.
- **Resultado:** compilado (0 errors, 0 warnings, 5118 ms).

### 26/11/2026 | Incidente | Duvida sobre a media operacional

- **Acao:** PO perguntou se a media de referencia de 200 no H4 nao deveria valer tambem no M15.
- **Esclarecimento:** o EA usava a faixa do H4 como referencia para o fechamento do M15. Nao calculava nenhuma media no M15. As medias coloridas do grafico sao indicadores do MetaTrader, nao do EA.
- **Decisao:** manter a regra atual para o primeiro teste e avaliar a media operacional como teste separado.

### 26/11/2026 | Decisao | Regra de media operacional e zona RANGE

- **Motivacao do PO:** se a media de 200 no H4 esta abaixo, procura venda; no grafico operacional, abaixo da 200 seria mais uma confluencia de venda.
- **Analise:** a ideia tem base tecnica (divisor de tendencia). Ressalvas registradas: horizonte da EMA200 no M15 (cerca de 2 dias), e a faixa do H4 nao e a mesma coisa que a media do M15.
- **Decisao do PO (27/11):**
  1. Manter a zona RANGE do H4 (`InpBandaAtr`) como esta.
  2. Substituir a regra das versoes de 26/11 (faixa do H4 contra o M15) pela media do tempo operacional.
  3. Media operacional: EMA 200 do M15 (roxa), com tipo e periodo em inputs. Sem banda.
  4. Simetrica: venda abaixo da media, compra acima.
  5. Flag `InpExigirMediaOperacional`, padrao `false`.
  6. Tag `_MOP` (substitui `_CONF`) e status `bloqueado_media_operacional` (substitui `bloqueado_confluencia`).
- **Parecer:** a regra de 26/11 nao e comparavel com a nova. Os logs anteriores so servem para registro.

### 27/11/2026 | Codigo | Regra de media operacional (v1.0.0)

- **Acao:**
  1. Removida a funcao `ConfluenciaOperacional` e o input `InpExigirConfluenciaOperacional`.
  2. Adicionados `InpExigirMediaOperacional` (padrao `false`), `InpMediaOperacionalTipo` (padrao EMA) e `InpMediaOperacionalPeriodo` (padrao 200).
  3. Handle `g_h_media_op` criado no `OnInit` no tempo operacional. Validacao do periodo (>= 2) quando a flag esta ligada.
  4. Funcao `MediaOperacionalOk(sinal)`: venda exige ultimo fechamento fechado abaixo da media operacional; compra, acima.
  5. Status `bloqueado_media_operacional` quando a flag esta ligada e o sinal nao cumpre.
  6. Linha `M0 | init | tempos` inclui `media_op=EMA200_on` ou `off`.
- **Resultado:** arquivo gerado como v1.0.0. Compilacao pendente.
- **Parecer:** com a flag desligada, o comportamento e igual ao da versao sem confluencia (zona RANGE do H4 e gatilho apenas).

### 27/11/2026 | Versao | Incremento para v1.1.0

- **Motivacao do PO:** a mudanca de regra (remocao da confluencia pela faixa do H4 e inclusao da flag de media operacional) altera o comportamento do EA. O PO indicou que a numeracao 1.0.0 ja nao era adequada.
- **Decisao:** versao **1.1.0** (incremento de versao menor: nova funcionalidade e remocao de regra, sem mudanca de estrutura de arquivos de estado).
- **Alteracoes de identificacao:**
  1. Arquivo renomeado para `KAIROS_v1_1_0.mq5`. O MetaEditor exige que o nome do arquivo siga o nome do programa; o arquivo antigo deve ser removido da pasta `MQL5\Experts` apos a compilacao da nova versao.
  2. `#property version` = `1.10`; `KAIROS_VERSAO` = `1.1.0`.
  3. Cabecalho, descricoes de `#property` e referencias ao manual atualizados para `v1_1_0`.
  4. Comentario das ordens enviadas passa a ser `KAIROS v1.1.0`, para separar as ordens por versao no historico da corretora.
  5. Linha `M0 | init | inicio` inclui `versao=1.1.0`.
- **Efeito sobre os arquivos de estado:** a versao nao entra no nome dos arquivos. Trocar de v1.0.0 para v1.1.0 com a mesma configuracao (mesma tag) reutiliza o estado (saldo base, DD, contador de trades). Para um teste limpo, apagar os `Kairos_state_*` e `Kairos_sim_*` da configuracao antes de comecar.
- **Parecer:** a versao 1.0.0 nao deve mais ser usada. Os logs gerados por ela ficam registrados como "v1.0.0" na linha `M0 | init | inicio`, a partir desta versao.

### 27/11/2026 | Incidente | Envio real ativo na conta de teste

- **Evidencia:** print do painel mostrando `REAL`, posicao SELL de 1,49 lote no GBPUSD a 1,31252 e duas posicoes com o magic na conta. Parametros do EA no print: `Simulacao (true) ou envio real (false)` = `false` e `Permissao para envio real` = `true`.
- **Divergencias em relacao ao combinado:**
  - Modo real, quando o plano era DryRun ate o Bloco F.
  - Magic no print: 20261126, no codigo: 20261201.
  - Risco por operacao 0,12%, 6 entradas por dia, 8 posicoes na conta e 2 por ativo (padroes do codigo: 0,5%, 2, 1 e 1).
  - Janela de noticia de 30 minutos (pendencia P3).
  - Monitor de scalping sem dados, porque ele so acompanha simulacoes.
- **Acao pendente do PO:** confirmar se a conta e demo, de desafio ou real; quem alterou os parametros; se a posicao e intencional; e se deve ser fechada.
- **Recomendacao registrada:** manter o EA em DryRun ate o Bloco F estar pronto e os testes P4 e P5 concluidos.

---

## Pendencias

| ID | Pendencia | Responsavel | Status |
|---|---|---|---|
| P1 | Compilar a v1.1.0 (zona RANGE mantida, flag `InpExigirMediaOperacional`) e remover o `KAIROS_v1_0_0.mq5` de `MQL5\Experts` | PO | Pendente |
| P2 | Definir limites de drawdown: 2%/5% do KAIROS ou 4%/8% do plano da mesa | PO | Pendente (decisao) |
| P3 | Definir janela de noticia: 10 min (especificacao) ou 30 min (instrucoes) | PO | Pendente (decisao) |
| P4 | DryRun GBPUSD (ou EURUSD) M15/H4 sem confluencia: conferir candidatos, status e swap | PO | Pendente |
| P5 | DryRun com `InpExigirMediaOperacional = true`, para comparar com P4 | PO | Pendente |
| P6 | Calibrar `InpBandaAtr` pelo metodo da especificacao 5.2 (agora so para o tempo de referencia) | PO + Claude | Pendente |
| P7 | Validar a base de 365 dias do swap em modo de juros (BTCUSD) | PO | Pendente |
| P8 | Decidir se M2 entra no escopo ou fica so em pesquisa | PO | Pendente |
| P9 | Implementar reconciliacao de ordens reais (Bloco F) antes de qualquer envio real | Desenvolvimento | Pendente |
| P10 | Atualizar a especificacao (item 9 e item 5) com a correcao do monitor de scalping, a referencia Galatas, a zona RANGE, a media operacional e a versao 1.1.0 | Claude | Pendente |
| P11 | Manual do KAIROS (referenciado no cabecalho como `Manual_KAIROS_v1_1_0.md`) | Claude | Pendente |
| P12 | Verificar `ContaCompativel` (adiada por decisao do PO) | Desenvolvimento | Adiada |
| P13 | Esclarecer a conta de 27/11 (demo, desafio ou real), quem alterou os parametros e se a posicao e intencional | PO | **Pendente (urgente)** |
| P14 | Decidir se a zona RANGE do H4 tera calibracao propria ou ficara em 0,10 | PO | Pendente |

---

## Regras de registro

- Toda alteracao de codigo gera uma entrada com data, fase, acao, resultado e parecer.
- Toda mudanca de versao gera uma entrada "Versao" com motivo, numero anterior e novo, e efeito sobre arquivos de estado.
- Toda decisao do PO gera uma entrada em "Decisao", com o motivo quando houver.
- Correcoes de afirmacoes anteriores sao registradas como "Correcao", sem apagar o original.
- Eventos fora do plano sao registrados como "Incidente", com evidencia e acao pendente.
- Resultados de teste sao colados aqui com a configuracao completa (versao, tag, simbolo, periodo e conta).
- Nomes de input descrevem a regra, nao uma direcao, salvo quando a regra for direcional por decisao registrada.
