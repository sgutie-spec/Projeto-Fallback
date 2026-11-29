# RoboTrader Salomao v1.6.4: manual de uso

**Proprietário do código:** SGUTIE (Projeto @SGUTIE)
**Arquivo principal:** `RoboTrader_Salomao_v1_6_4.mq5`
**Dependência obrigatória:** `RiscoComum.mqh` (mesma pasta do `.mq5`), versão 2.02
**Plataforma:** MetaTrader 5, conta em USD, modo hedge

> Este robô opera ordens reais quando configurado para isso. Antes de qualquer conta real, siga o item 9. Envio real segue desligado (`InpEnableRealTrading = false`) até a reconciliação de ordens (Bloco F) estar implementada.

> **Status desta versão:** aguardando compilação (F7) e testes em DryRun. Veja o histórico de versões no item 13.

---

## 1. Visão geral

O Salomao entra quando há tendência no H4 e um gatilho de price action no M15 (pin bar ou engolfo). O stop é estrutural, com piso de ATR. O lote é calculado para arriscar um percentual fixo do saldo. Há limites de posições, de risco agregado, de drawdown e de entradas por dia, e um filtro de notícias.

Há dois modos:

- **DryRun** (`InpDryRun = true`): nada é enviado à corretora. As operações são simuladas e gravadas em arquivos. O saldo simulado parte do saldo real da conta e soma os resultados de todos os símbolos.
- **Real** (`InpDryRun = false` e `InpEnableRealTrading = true`): envia ordens a mercado com stop e alvo. **Não ativar** antes do Bloco F.

---

## 2. Instalação

1. Copie `RoboTrader_Salomao_v1_6_4.mq5` e `RiscoComum.mqh` para a **mesma pasta**, normalmente `MQL5\Experts\`.
2. Abra o arquivo no MetaEditor e pressione **F7**. A aba "Erros" deve mostrar `0 errors`.
3. Reinicie o MetaTrader 5 ou atualize a lista de Experts no Navegador.

Se o EA não aparecer, o `RiscoComum.mqh` provavelmente está em outra pasta.

---

## 3. Preparar o terminal

- **Uma pasta de dados por terminal.** Dois terminais não podem compartilhar `MQL5\Files`. A pasta fica em `Arquivo > Abrir Pasta de Dados`.
- **Algotrading ligado** (botão na barra superior).
- **Conta demo ou real em USD.** O robô recusa conta que não esteja em USD.
- **Símbolos no Market Watch.** Confirme o nome exato na aba Market Watch (por exemplo `XAUUSD`, `EURUSD.h`).

---

## 4. Colocar os gráficos

- **Um gráfico por símbolo**, sempre em **M15**.
- Anexe o EA ao gráfico. Na janela de propriedades, confira a aba **Comum** (resumo do uso) e a aba **Parâmetros de entrada**.
- Para vários símbolos, abra um gráfico para cada um. Cada gráfico é dono da simulação do seu próprio símbolo.

---

## 5. Parâmetros para o primeiro teste (DryRun)

| Input | Valor sugerido | Por quê |
|---|---|---|
| `InpDryRun` | `true` | Simulação. Nenhuma ordem é enviada. |
| `InpEnableRealTrading` | `false` | Trava de segurança. |
| `InpRiskPercent` | `0.5` | Risco por operação, em % do saldo. |
| `InpMaxOpenPositionsPerSymbol` | `1` | Uma posição por símbolo. |
| `InpMaxOpenPositions` | `2` | Posições totais na conta. |
| `InpMaxAggregateRiskPercent` | `2.0` | Risco total aberto, em % do saldo. |
| `InpMaxTradesPerDay` | `2` | Entradas por dia, por símbolo. |
| `InpNoticiasGrauMinimo` | `3` | Bloqueia só eventos de alta importância. |

Os demais inputs têm descrição em português na própria janela de parâmetros e no código-fonte.

**Inputs novos ou com comportamento alterado na v1.6.2:**

- `InpPainelLado`: lado do painel no gráfico. `PAINEL_DIREITA` (padrão) ou `PAINEL_ESQUERDA`. Não afeta decisões.
- `InpSwapFilter`: com `false`, um modo de swap não suportado não bloqueia mais a entrada. Com `true`, continua bloqueando. O valor a usar em cada teste deve ser registrado no diário.

---

## 6. Primeira execução: o que confirmar

Abra a aba **Experts** e procure estas linhas, nesta ordem:

1. `modo=DryRun | InpDryRun=true InpEnableRealTrading=false`. Se aparecer `RealTrading`, **pare o EA** e corrija os inputs.
2. `criacao_json | criado` (primeira vez) ou `leitura_json | carregado` (demais vezes).
3. `dono_simulacao | eleito` ou `outra_instancia`. Dois gráficos do **mesmo** símbolo não devem ser ambos donos.
4. `DIAG_VALOR | simbolo=... | ok=true | erro=0`. Confirma que o servidor calcula o valor por unidade de preço. Se `ok=false`, o lote não pode ser calculado.
5. `Notícias: ... evento(s) no filtro`. Se aparecer "calendário indisponível", o filtro de notícias está inativo nesse momento.

No **painel** (canto superior direito, ou superior esquerdo se `InpPainelLado = PAINEL_ESQUERDA`):

- Linha 0: `SALOMAO v1.6.4 | DRYRUN | símbolo | dono: sim`.
- Linha 1: tendência H4 e bloqueio (deve estar em `nenhum`).
- Linha 2: equity agregado. Em DryRun, deve começar perto do saldo real da conta.

No lado esquerdo, o painel começa em y=170 para não cobrir o alerta de notícia, que fica em y=110.

---

## 7. Mensagens comuns e o que fazer

| Mensagem no log | Significado | Ação |
|---|---|---|
| `M7 \| simulacao \| aberta` | Operação simulada aberta, com lote | Confira o `lote_calculado` |
| `M6 \| lote \| abortado \| Lote abaixo do minimo` | Stop largo para o risco. O lote calculado é menor que o mínimo da corretora | Normal. Reduza `InpRiskPercent` só se for o caso, ou aguarde |
| `SEG \| entrada \| bloqueada \| MOTIVO: Limite de posicoes...` | Já há posição aberta no limite configurado | Normal. Proteção funcionando |
| `SEG \| entrada \| bloqueada \| MOTIVO: Risco agregado...` | Risco total passaria do limite | Normal |
| `SEG \| noticia \| bloqueado` | Evento de notícia na janela | Normal. Aguarde a janela passar |
| `SEG: Falha no OrderCalcProfit` | O servidor não calculou o valor do símbolo | Verifique a conexão e o símbolo. O EA não entra |
| `SEG \| simulacao \| aviso` | Falha pontual do OrderCalcProfit durante simulação. Usa o último valor válido | Acompanhe. Se repetir, investigue a conexão |
| `M10 \| swap \| abortado \| modo nao suportado` | O símbolo usa um modo de swap que o robô não calcula, e `InpSwapFilter = true` | Desligue `InpSwapFilter` para testar, ou aceite o bloqueio |
| `M10 \| swap \| nao_bloqueado \| modo nao suportado; filtro=off` | Mesmo caso, com `InpSwapFilter = false`. A entrada segue sem cálculo de swap | Confira o custo real no extrato. O swap não foi contabilizado na simulação |
| `M10 \| swap_info \| ... usd_lote_long=0.0000` | Modo de swap não calculado (ou valor zerado). Vale para qualquer modo | Investigue antes de confiar na simulação desse símbolo |
| `M2 \| candidato \| bloqueado_horario` | Fora da janela de horário (seção 14) | Normal. Confira `InpJan1*` se a janela estiver errada |
| `M2 \| candidato \| bloqueado_sequencia_sl` | `InpSLSeqMax` stops seguidos na conta no dia | Normal. Libera no próximo dia do servidor |
| `M2 \| candidato \| bloqueado_ganho_diario` | Lucro do dia atingiu `InpGanhoDiarioPct` do saldo inicial | Normal. Libera no próximo dia do servidor |
| `M9 \| save_adiado \| aguardando_lock` | Outra instância segurou a trava por mais de ~0,5 s. A gravação foi adiada e será refeita | Normal se for raro. Se for frequente, há mais de um gráfico disputando o mesmo símbolo ou arquivo |
| `M7 \| ordem \| bloqueada \| lock_indisponivel` | A trava não foi liberada em ~2 s durante uma ordem real. A entrada foi descartada | Acompanhe. Se repetir, verifique instâncias em paralelo |
| `reconciliacao` no painel | O EA iniciou e encontrou posições abertas com o magic sem arquivo de estado | Confirme as posições manualmente (item 8) |
| `dono_simulacao \| outra_instancia` | Outro gráfico já é dono deste símbolo | Remova um dos gráficos duplicados |
| `comissao_padrao` | Símbolo fora da tabela. Usa `InpDefaultCommissionPerLot` | Informe a comissão real se ela existir |

---

## 8. Reset (zerar a simulação)

Use quando quiser começar do zero, por exemplo depois de mudar o saldo da conta demo.

1. **Feche todas as posições reais** do magic (aba Negociação). Confirme que não há nada aberto.
2. **Remova o EA** de todos os gráficos. Espere a aba Experts registrar `deinit`.
3. Na pasta `MQL5\Files`, mova para uma subpasta `arquivos_antigos`:
   - `Salomao_state_ACCOUNT.json`
   - todos os `Salomao_sim_*.json`
   - `Salomao_log_*.csv` (opcional)
4. Mova também `Salomao_fechamentos_ACCOUNT.csv` para `arquivos_antigos`. Sem isso, as travas do dia vão considerar fechamentos antigos.
5. Reinsira o EA nos gráficos. O estado é recriado a partir do saldo atual da conta.

**Não** apague os arquivos com o EA rodando, e **não** apague quando houver posição aberta: o robô pode perder o controle dela.

---

## 9. Antes de conta real

O envio real ainda **não está liberado**. Para liberar, é preciso:

1. Ter o **Bloco F** (reconciliação de ordens) implementado e testado.
2. Ter ao menos uma semana de DryRun com lotes e SEG conferidos.
3. Revisar os parâmetros de risco com o proprietário.
4. Validar o cálculo de swap de símbolos com modo de juros contra o extrato da corretora (item 11).
5. Só então definir `InpDryRun = false` e `InpEnableRealTrading = true`, com o menor risco possível.

---

## 10. Arquivos gerados

Todos ficam em `MQL5\Files` da instância:

| Arquivo | Conteúdo |
|---|---|
| `Salomao_state_ACCOUNT.json` | Estado da conta: base, pico, drawdown diário, bloqueios |
| `Salomao_sim_<SÍMBOLO>.json` | Estado de cada símbolo: saldo simulado, operações abertas, dono |
| `Salomao_log_ACCOUNT.csv` | Log geral de todos os símbolos |
| `Salomao_log_<SÍMBOLO>.csv` | Log do símbolo |
| `Salomao_fechamentos_ACCOUNT.csv` | Fechamentos simulados (DryRun): data, símbolo, SL ou TP, lucro líquido. Base das travas de conta |

Colunas do log: `timestamp, ativo, modulo, motivo, decisao, lote_calculado, preco_atual, erro`. Para filtrar bloqueios de segurança: `grep SEG Salomao_log_XAUUSD.csv`.

**Travas e janelas (v1.6.4).** Ver seção 14.

**Contexto da entrada (v1.6.3).** As linhas `M7 | ordem | enviada` (envio real) e `M7 | simulacao | aberta` (DryRun) trazem, no campo `erro`, dois campos extras:

- `tendencia=ALTA|BAIXA|RANGE`: a tendência H4 usada na decisão de entrada.
- `dist_ema200_atr=<valor>`: distância do fechamento do último H4 fechado à EMA 200 do H4, em múltiplos do ATR(14) do H4. Positivo = acima da média. Se o cálculo falhar, aparece `na`.

Esses campos são só registro. Não mudam sinal, lote, SL, TP nem bloqueio.

Nas ordens reais, o comentário enviado à corretora é `RoboTrader Salomao v1.6.4`. Ordens de versões anteriores mantêm o comentário da versão em que foram enviadas. Isso permite separar o histórico por versão.

---

## 11. Limitações conhecidas

- **Notícias não funcionam no testador.** O calendário econômico não existe lá. Validar notícias exige demo ao vivo.
- **Duas instâncias do mesmo símbolo** não são suportadas. Use um gráfico por símbolo.
- **Dono da simulação:** se o gráfico ficar sem batimento por mais de 3 minutos (por exemplo, mercado fechado com o terminal parado), outra instância do mesmo símbolo pode assumir.
- **Limite de entradas por dia** vale por símbolo, não por conta. Esta regra ainda será definida.
- **Pares de forex** usam ATR e R:R globais até que os valores por par sejam definidos.
- **Swap em modo de juros (`SYMBOL_SWAP_MODE_INTEREST_CURRENT`)** é calculado como taxa anual × nocional ÷ 365. A base de 365 dias e a unidade da taxa precisam ser confirmadas com a especificação do símbolo na corretora antes de qualquer decisão baseada no custo noturno.
- **Reconciliação** de ordens reais não está implementada (Bloco F). Por isso o EA não registra o fechamento dos trades reais; os resultados reais precisam ser extraídos do histórico da corretora.

---

## 12. Suporte

Proprietário: **SGUTIE**. Registro de decisões: `Diario_de_Bordo_Salomao_v1_6_1.txt` (registra até a v1.6.1; a entrada da v1.6.2 deve ser adicionada). Especificação: `Especificacao_Funcional_Salomao_v1_3.txt`.

---

## 13. Histórico de versões

### v1.6.4

1. **Trava por sequência de stops.** Após `InpSLSeqMax` (padrão 4) SL seguidos na conta no dia do servidor, não há novas entradas até o próximo dia. Um TP zera a sequência. Em real, a contagem vem do histórico da corretora (`DEAL_REASON`); em DryRun, do arquivo de fechamentos simulados.
2. **Teto de ganho diário.** Ao atingir `InpGanhoDiarioPct` (padrão 3,0%) do saldo do início do dia, não há novas entradas até o próximo dia. Posições abertas seguem com SL e TP.
3. **Janelas de horário.** Entradas só dentro da janela 1 (padrão 04:00 a 10:00, horário do servidor). A janela 2 existe, mas começa desativada. Janelas que cruzam meia-noite são aceitas.
4. **Painel.** Linha 13 com estado da janela, sequência de stops e ganho do dia.
5. **Versão.** Cabeçalho, property, macro e comentário das ordens reais passaram a `1.6.4`.

Status: compilação e testes em DryRun pendentes.


### v1.6.3

1. **Contexto da entrada no log.** As linhas de entrada (`ordem enviada` e `simulacao aberta`) passam a registrar `tendencia` e `dist_ema200_atr` (ver item 10). Nenhuma decisão foi alterada.
2. **Versão unificada.** Cabeçalho, `#property version`, descrição, nome do arquivo, painel e comentário das ordens reais passaram a `1.6.3`.

Motivo: coletar dados para avaliar se o contexto da tendência separa resultados de entradas. Ver a análise de regime antes de qualquer mudança de regra. A regra de tendência continua sendo a da v1.6.2.

Status: compilação e testes em DryRun pendentes.

### v1.6.2

Mudanças em relação à v1.6.1:

1. **Swap em modo não suportado.** Com `InpSwapFilter = false`, o robô não bloqueia mais a entrada quando o modo de swap do símbolo não é calculado. Antes, bloqueava mesmo com o filtro desligado. Registro: `nao_bloqueado`.
2. **Swap em modo de juros.** Suporte a `SYMBOL_SWAP_MODE_INTEREST_CURRENT`, com cálculo em USD por lote. Este cálculo não foi validado contra o extrato da corretora.
3. **Espera pela trava na ordem real.** Antes, uma única tentativa. Agora, até cerca de 2 segundos.
4. **Espera pela trava na gravação de estado.** Antes, adiava na primeira falha. Agora, até cerca de 0,5 segundo, para não travar o `OnTick`.
5. **Seletor de lado do painel.** Novo input `InpPainelLado`, com direita (padrão) ou esquerda.
6. **Versão unificada.** Cabeçalho, `#property version`, descrição, nome do arquivo e comentário das ordens reais passaram a `1.6.2`.

Status: compilação e testes em DryRun pendentes.

### v1.6.1

- Identificação por símbolo do dono da simulação (`sim_owner_instance_id` no JSON do símbolo).
- Telemetria de sombras (pin bars descartados pelo filtro de corpo) com R, spread e duração.
- Painel de acompanhamento no gráfico.
- Filtro de notícias via `RiscoComum.mqh`.
- Descrições dos inputs em português.

---

## 14. Travas e janelas de horário (v1.6.4)

Todas as travas valem **por conta** e bloqueiam somente **novas entradas**. Posições já abertas seguem com SL e TP.

### 14.1. Ordem de verificação

Quando mais de uma trava se aplica, o status registrado é o da primeira que bloquear:

1. Janela de horário (`bloqueado_horario`)
2. Teto de ganho diário (`bloqueado_ganho_diario`)
3. Sequência de stops (`bloqueado_sequencia_sl`)
4. Notícia, posição e risco, como antes

A perda diária (`InpMaxDailyDD`) continua sendo verificada antes, como no v1.6.3.

### 14.2. Parâmetros

| Input | Padrão | Significado |
|---|---|---|
| `InpSLSeqMax` | 4 | Stops seguidos que bloqueiam o dia. 0 = desligado. |
| `InpGanhoDiarioPct` | 3,0 | Teto de lucro líquido do dia, em % do saldo do início do dia. 0 = desligado. |
| `InpJanelasAtivas` | true | Liga as janelas de horário. |
| `InpJan1IniHora/Min`, `InpJan1FimHora/Min` | 04:00 a 10:00 | Janela 1, em horário do servidor. |
| `InpJan2Ativa` | false | Liga a janela 2. |
| `InpJan2IniHora/Min`, `InpJan2FimHora/Min` | 00:00 a 00:00 | Janela 2, em branco enquanto inativa. |

### 14.3. Regras de horário

- Início inclusivo, fim exclusivo. 04:00 a 10:00 entra de 04:00:00 até 09:59:59.
- Janelas que cruzam meia-noite funcionam (ex.: 22:00 a 02:00).
- Início igual ao fim aborta a inicialização.
- Com as duas janelas ativas, vale a união delas.
- O horário é o do servidor da corretora. Se o servidor mudar de horário com o horário de verão, as janelas em Brasília se deslocam uma hora.

### 14.4. Cálculo do ganho do dia e da sequência

- **Real:** lê os deals de saída do magic desde o início do dia do servidor. Usa `DEAL_REASON` para separar SL e TP.
- **DryRun:** lê `Salomao_fechamentos_ACCOUNT.csv`, gravado a cada fechamento simulado.
- O ganho do dia é comparado ao saldo do início do dia (`equity_inicio_dia`). Em real, esse valor é o equity do primeiro tick do dia.

### 14.5. Limitações

- Em real, fechamento manual ou por outro motivo, que não seja SL nem TP, não altera a sequência.
- A janela 2 está desativada até que o horário seja definido.
- As travas dependem do registro da corretora. Se o histórico não estiver disponível no momento da verificação, a trava não bloqueia nesse candidato.
