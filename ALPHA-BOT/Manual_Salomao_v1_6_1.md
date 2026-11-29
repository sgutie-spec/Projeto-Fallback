# RoboTrader Salomao v1.6.1: manual de uso

**Proprietário do código:** SGUTIE (Projeto @SGUTIE)
**Arquivo principal:** `RoboTrader_Salomao_v1_6_1.mq5`
**Dependência obrigatória:** `RiscoComum.mqh` (mesma pasta do `.mq5`)
**Plataforma:** MetaTrader 5, conta em USD, modo hedge

> Este robô opera ordens reais quando configurado para isso. Antes de qualquer conta real, siga o item 9. Envio real segue desligado (`InpEnableRealTrading = false`) até a reconciliação de ordens (Bloco F) estar implementada.

---

## 1. Visão geral

O Salomao entra quando há tendência no H4 e um gatilho de price action no M15 (pin bar ou engolfo). O stop é estrutural, com piso de ATR. O lote é calculado para arriscar um percentual fixo do saldo. Há limites de posições, de risco agregado, de drawdown e de entradas por dia, e um filtro de notícias.

Há dois modos:

- **DryRun** (`InpDryRun = true`): nada é enviado à corretora. As operações são simuladas e gravadas em arquivos. O saldo simulado parte do saldo real da conta e soma os resultados de todos os símbolos.
- **Real** (`InpDryRun = false` e `InpEnableRealTrading = true`): envia ordens a mercado com stop e alvo. **Não ativar** antes do Bloco F.

---

## 2. Instalação

1. Copie `RoboTrader_Salomao_v1_6_1.mq5` e `RiscoComum.mqh` para a **mesma pasta**, normalmente `MQL5\Experts\`.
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

---

## 6. Primeira execução: o que confirmar

Abra a aba **Experts** e procure estas linhas, nesta ordem:

1. `modo=DryRun | InpDryRun=true InpEnableRealTrading=false`. Se aparecer `RealTrading`, **pare o EA** e corrija os inputs.
2. `criacao_json | criado` (primeira vez) ou `leitura_json | carregado` (demais vezes).
3. `dono_simulacao | eleito` ou `outra_instancia`. Dois gráficos do **mesmo** símbolo não devem ser ambos donos.
4. `DIAG_VALOR | simbolo=... | ok=true | erro=0`. Confirma que o servidor calcula o valor por unidade de preço. Se `ok=false`, o lote não pode ser calculado.
5. `Notícias: ... evento(s) no filtro`. Se aparecer "calendário indisponível", o filtro de notícias está inativo nesse momento.

No **painel** (canto superior direito):

- Linha 0: `SALOMAO v1.6.1 | DRYRUN | símbolo | dono: sim`.
- Linha 1: tendência H4 e bloqueio (deve estar em `nenhum`).
- Linha 2: equity agregado. Em DryRun, deve começar perto do saldo real da conta.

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
4. Reinsira o EA nos gráficos. O estado é recriado a partir do saldo atual da conta.

**Não** apague os arquivos com o EA rodando, e **não** apague quando houver posição aberta: o robô pode perder o controle dela.

---

## 9. Antes de conta real

O envio real ainda **não está liberado**. Para liberar, é preciso:

1. Ter o **Bloco F** (reconciliação de ordens) implementado e testado.
2. Ter ao menos uma semana de DryRun com lotes e SEG conferidos.
3. Revisar os parâmetros de risco com o proprietário.
4. Só então definir `InpDryRun = false` e `InpEnableRealTrading = true`, com o menor risco possível.

---

## 10. Arquivos gerados

Todos ficam em `MQL5\Files` da instância:

| Arquivo | Conteúdo |
|---|---|
| `Salomao_state_ACCOUNT.json` | Estado da conta: base, pico, drawdown diário, bloqueios |
| `Salomao_sim_<SÍMBOLO>.json` | Estado de cada símbolo: saldo simulado, operações abertas, dono |
| `Salomao_log_ACCOUNT.csv` | Log geral de todos os símbolos |
| `Salomao_log_<SÍMBOLO>.csv` | Log do símbolo |

Colunas do log: `timestamp, ativo, modulo, motivo, decisao, lote_calculado, preco_atual, erro`. Para filtrar bloqueios de segurança: `grep SEG Salomao_log_XAUUSD.csv`.

---

## 11. Limitações conhecidas

- **Notícias não funcionam no testador.** O calendário econômico não existe lá. Validar notícias exige demo ao vivo.
- **Duas instâncias do mesmo símbolo** não são suportadas. Use um gráfico por símbolo.
- **Dono da simulação:** se o gráfico ficar sem batimento por mais de 3 minutos (por exemplo, mercado fechado com o terminal parado), outra instância do mesmo símbolo pode assumir.
- **Limite de entradas por dia** vale por símbolo, não por conta. Esta regra ainda será definida.
- **Pares de forex** usam ATR e R:R globais até que os valores por par sejam definidos.
- **Reconciliação** de ordens reais não está implementada (Bloco F).

---

## 12. Suporte

Proprietário: **SGUTIE**. Registro de decisões: `Diario_de_Bordo_Salomao_v1_6_1.txt`. Especificação: `Especificacao_Funcional_Salomao_v1_3.txt`.
