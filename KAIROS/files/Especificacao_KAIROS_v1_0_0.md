# KAIROS v1.0.0: especificação funcional e técnica

**Proprietário do código:** SGUTIE (Projeto @SGUTIE)
**Arquivo principal:** `KAIROS_v1_0_0.mq5`
**Dependência obrigatória:** `RiscoComum.mqh` (versão 2.02, mesma pasta)
**Base:** código do RoboTrader Salomão v1.6.3
**Plataforma:** MetaTrader 5, conta em USD, modo hedge
**Data:** 24/11/2026

**Status:** código gerado, **não compilado e não testado**. A primeira etapa é F7 com 0 erros, seguida de DryRun.

---

## 1. Objetivo

Operar padrões de price action (pin bar e engolfo) em tempo curto (M2 ou M5), com a direção dada por uma média calculada em um tempo de referência maior. O tempo operacional, o tempo de referência, o tipo e o período da média e a faixa de neutralidade são parâmetros, para permitir testes.

## 2. Escopo

**Herdado do Salomão, sem alteração de lógica:** gatilho (pin bar com filtro de corpo, engolfo), stop estrutural com piso de ATR, alvo por relação risco/retorno, gestão de risco (risco por operação, limite de perda diária, queda máxima sobre o pico, entradas por dia por símbolo, posições por símbolo e por conta, risco agregado), filtros de spread, swap e notícias, modos DryRun e Real, logs em CSV, painel de acompanhamento.

**Novo na v1.0.0:**
- Tempo operacional selecionável (M2 ou M5).
- Tempo de referência selecionável, maior que o operacional.
- Tipo (EMA ou SMA) e período da média de referência.
- Faixa de neutralidade parametrizada (`InpBandaAtr`).
- Registro do status de cada candidato a sinal.
- Monitor de scalping no painel.
- Identidade própria: magic number `20261201`, arquivos `Kairos_*`, trava global `Kairos_Lock`, objetos gráficos `KAI_*`. Assim não interfere no Salomão na mesma conta.

## 3. Parâmetros de tempo

| Input | Padrão | Regra |
|---|---|---|
| `InpTFOperacional` | M5 | Só M2 ou M5. Outro valor aborta a inicialização. |
| `InpTFReferencia` | H1 | Deve ser maior que o operacional, senão aborta. |

**Razão entre referência e operacional:** a faixa de referência é de 12 a 16 vezes o operacional. Fora dela, o EA registra `aviso_razao` no log, mas não bloqueia.

**Combinações recomendadas para o primeiro teste:**
- M5 operacional com H1 de referência (razão 12).
- M2 operacional com M30 de referência (razão 15). **Somente pesquisa**, pela regra de scalping da mesa (ver item 9).

**Por que essas referências:** a razão precisa ficar na mesma faixa do Salomão atual (H4/M15 = 16). Com razão menor, a referência fica ruidosa demais. Com razão maior (por exemplo, H4 para M5, razão 48), a direção muda só algumas vezes por semana, e o robô opera contra movimentos que já mudaram de sentido.

**Consequência a registrar:** a mesma média cobre horizontes diferentes conforme o tempo. A EMA 200 em H4 cobre cerca de 33 dias de pregão; em H1, cerca de 8 dias; em M30, cerca de 4 dias.

## 4. Média de referência

| Input | Padrão | Regra |
|---|---|---|
| `InpMediaTipo` | EMA | EMA (exponencial) ou SMA (aritmética). |
| `InpMediaPeriodo` | 200 | Inteiro, mínimo 2. |

**Presets para teste:** MME 9 (EMA, 9), MMA 20 (SMA, 20), MMA 50 (SMA, 50), MME 200 (EMA, 200, padrão do Salomão).

**Observação sobre a MME 9:** é uma média de momentum, não de tendência. Muda de direção com frequência, então deve gerar muito mais RANGE e transições. Entra no teste como um braço, sem expectativa de ser a melhor.

## 5. Faixa de neutralidade (banda)

`InpBandaAtr` define a faixa em volta da média, em múltiplos do ATR do tempo de referência. Fechamento acima de `média + banda` é ALTA; abaixo de `média − banda` é BAIXA; dentro da faixa é RANGE, sem entrada.

**Por que não é um número fixo:** uma média rápida fica perto do preço, então a mesma faixa estreita quase nunca segura o preço e gera trocas constantes de direção. Uma média lenta fica longe, e a mesma faixa segura o preço por muito tempo. A faixa precisa ser ajustada a cada média.

### 5.1. Valores iniciais sugeridos (pontos de partida, não resultados)

| Média | Tipo | Banda inicial (× ATR de referência) | Motivo |
|---|---|---|---|
| MME 9 | exponencial | 0,50 | Acompanha o preço de perto; precisa de faixa larga |
| MMA 20 | aritmética | 0,30 | Intermediária |
| MMA 50 | aritmética | 0,20 | Mais lenta |
| MME 200 | exponencial | 0,10 | Valor original do Salomão, mantido como referência |

**Estes valores são estimativas de engenharia.** Não foram validados em dados. Devem ser calibrados pelo método do item 5.2.

### 5.2. Método de calibração

1. **Meta:** fração de candles em RANGE entre 20% e 35% no período de calibração.
2. **Calibração:** escolher a banda que atinge a meta, usando só o primeiro terço dos dados.
3. **Validação:** no último terço, verificar se a fração de RANGE e a expectância se mantêm. Se não se mantiverem, a banda não é robusta.

A banda é escolhida pela fração de RANGE, e não pelo resultado de trading. Escolher pelo resultado seria overfitting.

## 6. Gatilho e stop

- **Gatilho:** pin bar e engolfo no tempo operacional, com as definições do Salomão, incluindo o filtro de corpo na direção do sinal.
- **Stop:** estrutural, com piso de `InpAtrMultSL` × ATR do tempo operacional.
- **Alvo:** `InpRR` × distância do stop.
- **Spread:** limite em `InpSpreadAtrMultiplier` × ATR do tempo operacional.

## 7. Gestão de risco e limites

Herdados do Salomão, com os mesmos valores iniciais: risco por operação 0,5%, perda diária máxima 2%, queda máxima 5% sobre o pico, 2 entradas por dia por símbolo, 1 posição por símbolo, 2 posições na conta, risco agregado 2%. Revisar antes de qualquer teste com envio real.

## 8. Registro de candidatos e logs

**Candidato:** todo sinal de pin bar ou engolfo na direção da tendência gera uma linha `M2 | candidato | <status>`. Status possíveis:

| Status | Significado |
|---|---|
| `aceito_simulado` | Simulação aberta (DryRun) |
| `tentativa_real` | Enviado para a corretora (ver `M7` para o resultado) |
| `bloqueado_spread` | Spread acima do limite |
| `bloqueado_lote` | Lote calculado abaixo do mínimo ou margem insuficiente |
| `bloqueado_swap` | Swap abusivo ou modo não suportado com o filtro ligado |
| `bloqueado_posicoes` | Limite de posições ou risco agregado |
| `bloqueado_drawdown` | Drawdown na re-checagem |
| `bloqueado_limite_diario` | Entradas do dia atingidas |
| `bloqueado_noticia` | Janela de notícia |
| `bloqueado_max_tickets` | Limite de simulações abertas |
| `bloqueado_real_desabilitado` | Envio real desligado |
| `nao_dono` | Outra instância é dona da simulação do símbolo |
| `bloqueado_<motivo>` | Estado de bloqueio global (diário, total, reconciliação etc.) |

Candidatos com corpo na direção contrária não são candidatos: são registrados como sombras (`pin_body_dir_sombra`), como no Salomão.

**Campos de contexto no candidato:** `tipo`, `tendencia` (ALTA, BAIXA ou RANGE) e `dist_media_atr` (distância do último fechamento de referência à média, em ATR de referência).

**Campos extras no fechamento simulado:** `dur_min` (duração em minutos).

**Parâmetros no log de inicialização:** linha `M0 | init | tempos` com tempo operacional, tempo de referência, média e banda.

## 9. Monitor de scalping

O painel mostra, na linha 12, a fração do lucro líquido das simulações fechadas que veio de operações com menos de 3 minutos. O limite de referência da mesa é 30%. A cor muda para vermelho ao atingir 30%.

**Limitações:**
- A duração é medida a partir do **início do candle operacional** em que o trade foi aberto, e não do instante exato do envio. Em M5, o erro pode chegar a 5 minutos. Em M2, a 2 minutos. Por isso, em M2 o monitor é apenas indicativo.
- Os acumulados reiniciam quando o EA reinicia.
- Não há monitor para trades reais, porque o fechamento deles não é registrado (ver item 11).

**M2 e a regra da mesa:** a RZR Funded considera scalping quando trades com menos de 3 minutos somam 30% ou mais do lucro líquido do período. Em M2 esse risco é alto. Por isso M2 fica restrito à pesquisa e não deve ser usado em conta de mesa.

## 10. Modos e segurança

- DryRun é o padrão. Envio real só com `InpDryRun = false` e `InpEnableRealTrading = true`.
- Envio real depende da reconciliação de ordens (Bloco F), ainda não implementada.
- Espera pela trava: ordem real aguarda até cerca de 2 s; gravação de estado aguarda cerca de 0,5 s.

## 11. Limitações conhecidas

- **Compilação e testes pendentes.** Nada deste código foi compilado ou executado.
- **Reconciliação ausente (Bloco F).** Trades reais não têm fechamento registrado pelo EA. Os resultados reais devem ser extraídos do histórico da corretora.
- **Swap em modo de juros.** O cálculo usa taxa anual × nocional ÷ 365. A base de dias e a unidade da taxa precisam ser confirmadas com a especificação do símbolo antes de qualquer decisão de custo.
- **Notícias não funcionam no testador** (sem calendário econômico).
- **Limite de entradas por dia** vale por símbolo, não por conta.
- **Razão de tempos fora de 12 a 16** só gera aviso.

## 12. Pendências para o próximo ciclo

1. Compilar com F7 e registrar a aba Erros.
2. DryRun no EURUSD e no BTCUSD para confirmar o cálculo de swap e o status dos candidatos.
3. Calibrar `InpBandaAtr` para cada média pelo método do item 5.2, medindo a fração de RANGE no primeiro terço dos dados.
4. Definir se M2 entra no escopo ou só na pesquisa.
5. Definir o conjunto de símbolos do primeiro teste.
6. Elaborar o manual do KAIROS (referenciado no cabeçalho do código).

---

## Anexo A. Valores fixos no código (não parametrizados)

Esta lista responde à pergunta de quais partes do código não são parâmetros e por que. Os valores foram conferidos no código-fonte.

| Valor | Onde está | Por que não é parâmetro |
|---|---|---|
| `SCHEMA_VERSION = 1` | constante | Versão do formato dos arquivos de estado. Mudar exige migração, não um input. |
| Nomes de arquivos (`Kairos_state_ACCOUNT.json`, `Kairos_sim_*.json`, logs) | constantes | Contrato de persistência entre execuções. Trocar o nome faria o EA perder o estado anterior. |
| `LOCK_NAME = "Kairos_Lock"` | constante | Trava compartilhada entre instâncias do mesmo terminal. Deve ser única por robô. |
| `MAX_TICKETS = 64` | constante | Tamanho fixo dos arrays de estado em MQL5. Aumentar exige mudar a estrutura. Limita o número de operações simultâneas registradas. |
| `MAX_SHADOWS = 20000` | constante | Tamanho fixo da lista de sombras em memória. |
| `PICO_SAVE_SEC = 60` | constante | Intervalo de gravação do pico e do batimento. Valor baixo sobrecarrega o disco; valor alto atrasa a retomada após queda. |
| `SIM_BALANCE_INICIAL = 10000.0` | `#define` | **Definida mas sem uso no código.** O saldo usado é o da conta. Pode ser removida em revisão de código. |
| `SWAP_DIAS_ANO = 365.0` | `#define` | Base de cálculo do swap em modo de juros. **Hipótese a validar** com a corretora (item 11). Não é parâmetro para evitar que seja alterada sem validação. |
| Limiar de swap abusivo: 20% do lucro do alvo | `CheckSwap` | Regra de filtro escrita no código. O Manual do Salomão indica que será configurável no Bloco D; ainda não foi feito. |
| Fator de consistência: 2% e 40% | `ConsistencyFactor` | Se o lucro total for até 2% do saldo inicial, o fator é 1. Se o lucro do dia passar de 40% do total, o risco cai para 0,5. Regra heurística; não validada. |
| Margem livre mínima: 30% | `CalculateLotSize` | Proteção contra lote que consome a margem disponível. Não exposta para não permitir desligá-la sem decisão. |
| Corpo do pin bar < 30% do candle; sombra ≥ 2 × corpo | `CheckPriceAction` | Definição do padrão de price action. Mudar isso é mudar a estratégia, por isso não é input. |
| Banda do pin bar e do engolfo | `CheckPriceAction` | Mesmo motivo do item anterior. |
| Piso de spread: 2 pontos ou o nível mínimo do símbolo | `CheckPriceAction` | Proteção técnica contra spread que a corretora não aceita. |
| Multiplicadores por ativo (XAUUSD, US30, US100) | `ResolveAsset` | Valores validados no Salomão. Ativos novos usam os inputs globais. |
| Comissão por símbolo (XAUUSD 5 USD/lote; US30 e US100 zero) | `CommissionTableUSD` | Valores confirmados no extrato da corretora. Ativos novos usam `InpDefaultCommissionPerLot`. |
| Desvio máximo de preço: 20 pontos; preenchimento IOC | `SendRealOrder` | Parâmetros de execução. Não são decisões de estratégia. Podem ser expostos se houver necessidade. |
| Timeout de posse do dono: 180 s | `OnInit`, `TentaReassumirDono` | Tempo sem batimento para considerar outra instância parada. |
| Tentativas de trava: 150 × 200 ms (30 s) no reset diário; 20 × 100 ms na ordem; 10 × 50 ms na gravação | funções de trava | Tempos de espera para não travar o `OnTick`. Ajustados por teste. |
| Limiar de alerta do painel: 70% dos limites | `PainelAtualiza` | Aviso visual apenas, não afeta decisões. |
| Janela de notícia em minutos | input | **Parâmetro, mas o Manual indica 10 min e as Instruções do projeto pedem 30 min.** Decisão pendente. |
| `InpReconcileIntervalSec` | input | **Parâmetro sem uso no código.** Reservado para a reconciliação (Bloco F). Pode ser removido ou mantido até o Bloco F. |

## Anexo B. Passagem de projeto

Este projeto segue sem a participação do assistente que gerou o código. A próxima IA deve partir destes pontos:

1. **Código de partida:** `KAIROS_v1_0_0.mq5`, gerado a partir de `RoboTrader_Salomao_v1_6_3.mq5`. A origem está no cabeçalho. Não foi compilado.
2. **Primeira ação:** compilar com `RiscoComum.mqh` na mesma pasta. Registrar a aba Erros. Corrigir qualquer erro antes de qualquer outra mudança.
3. **Verificação de identidade:** confirmar que o magic number (`20261201`), os nomes de arquivos e a trava não coincidem com os do Salomão, para os dois rodarem na mesma conta sem interferência.
4. **Testes em DryRun, nesta ordem:** EURUSD (swap normal) e BTCUSD (swap em modo de juros). Conferir que aparecem `candidato` com status e `M10 | swap | nao_bloqueado` quando o filtro estiver desligado.
5. **Calibração da banda:** seguir o método do item 5.2 antes de qualquer conclusão sobre resultado.
6. **Critérios de aceitação de qualquer mudança de regra:** definidos antes do teste, com validação fora da amostra (divisão temporal fixa), expectância líquida com intervalo de confiança que não cruze zero, drawdown que não piore, número mínimo de trades e consistência em pelo menos três símbolos.
7. **Pontos de atenção:** M2 e a regra de scalping da mesa; o custo de swap em modo de juros; a ausência de reconciliação de ordens reais; a janela de notícia com valor pendente.
