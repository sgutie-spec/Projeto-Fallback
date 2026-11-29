# Diario de Bordo: KAIROS (SGUTIE)

Registro cronologico das decisoes, alteracoes de codigo, testes e pareceres.
Cada entrada indica o que foi feito, o resultado observado e o parecer.
Entradas com status **pendente** ainda dependem de teste ou de decisao do PO.

Legenda de fase: **Projeto** (decisao de escopo), **Codigo** (alteracao do EA),
**Verificacao** (compilacao ou validacao), **Teste** (DryRun ou backtest), **Decisao** (escolha do PO),
**Correcao** (ajuste de afirmacao anterior).

---

## Resumo do estado atual

| Item | Situacao |
|---|---|
| Versao do EA | KAIROS v1.0.0 (magic 20261201) |
| Referencia do nome | Galatas 6:9 ("no tempo proprio colheremos") |
| Compilacao | 0 errors, 0 warnings (26/11/2026, 5153 ms). Confirmada para a versao com M15, tag, referencia Galatas e confluencia so-venda |
| Versao atual | Confluencia simetrica (compra e venda), input `InpExigirConfluenciaOperacional`. **Ainda nao compilada** |
| Tempo operacional aceito | M2 (so pesquisa), M5, M15 |
| Presets documentados | Salomao (M15/H4/EMA 200/banda 0,10) e KAIROS (M5/H1/EMA 200/banda 0,10) |
| Nomes de arquivo | Incluem a configuracao (ex.: `_M15_H4_EMA200_B100`) e o sufixo `_CONF` quando a confluencia esta ligada |
| Regra de confluencia | Teste, desligada por padrao (`InpExigirConfluenciaOperacional = false`). Vale para compra e venda |
| Envio real | Desligado. Depende do Bloco F (reconciliacao), ainda nao implementado |
| Testes em DryRun | Nenhum concluido ainda com a versao atual |
| Calibracao da banda | Pendente (metodo da especificacao, item 5.2) |

---

## Entradas

### 17/11/2026 | Projeto | Kick-off

- **Acao:** definicao do modelo "EnhancedX" (2 etapas) para a mesa RZR Funded, com objetivo de aprovacao em janeiro de 2027. Projeto inicial chamado EA_Alpha_RZR_EnhancedX.
- **Resultado:** plano de projeto, RACI e roadmap criados.
- **Parecer:** aprovado como estrutura de risco (DD diario 4%, DD total 8%, estatico).
- **Observacao:** esses limites ainda nao foram refletidos no KAIROS, que usa 2% e 5% (ver pendencia P2).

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
- **Parecer:** o monitor continua aproximado e reinicia com o EA, mas o erro e menor que o estimado. A especificacao (item 9) deve ser atualizada (P10).

### 24/11/2026 | Codigo | M15 aceito e tag de configuracao nos arquivos

- **Acao:**
  1. `InpTFOperacional` aceita M2, M5 e M15.
  2. Variavel global `g_cfg_tag` montada no inicio do `OnInit` com tempo operacional, referencia, tipo e periodo da media e banda.
  3. Arquivos de estado, log e simulacao levam a tag no nome (`Kairos_state_ACCOUNT_<tag>`, `Kairos_log_ACCOUNT_<tag>`, `Kairos_sim_<simbolo>_<tag>`, `Kairos_log_<simbolo>_<tag>`).
  4. `AggregateSimBalance` varre apenas arquivos da mesma tag.
  5. Linha `M0 | init | tempos` inclui `config=<tag>`. O painel mostra a tag na primeira linha.
  6. Presets Salomao e KAIROS documentados no codigo.
- **Resultado:** arquivo completo gerado e compilado (0 errors, 0 warnings).
- **Parecer:** ao mudar tempo, media ou banda, o robo usa arquivos novos, sem herdar DD, contador de trades ou saldo base de outro teste. Os arquivos antigos (`Kairos_state_ACCOUNT.json`, `Kairos_sim_EURUSD.json`) sao ignorados e podem ser apagados.

### 24/11/2026 | Decisao | Referencia do nome KAIROS

- **Acao:** a referencia "1 Reis 3" estava no cabecalho, mas e do Salomao. Foram sugeridas alternativas (Eclesiastes 3:1, Galatas 6:9, Marcos 1:15). A palavra grega kairos significa "tempo oportuno", diferente de chronos (tempo cronologico).
- **Decisao:** usar **Galatas 6:9** ("no tempo proprio colheremos"), que trata de colher no tempo certo, em linha com a ideia de esperar a confirmacao.
- **Resultado:** cabecalho do `KAIROS_v1_0_0.mq5` atualizado. Nenhuma logica alterada.

### 24/11/2026 | Decisao | Regra de confluencia de baixa (teste)

- **Motivacao do PO:** o movimento de baixa deve ser considerado tanto no tempo maior quanto no menor.
- **Opcoes avaliadas:**
  1. Fechamento do candle operacional abaixo de (media de referencia - banda x ATR de referencia). Mesma media e mesma banda.
  2. Fechamento abaixo de um numero fixo de candles atras. Depende de numero arbitrario.
  3. Candle operacional de baixa (corpo na direcao da venda). Ja exigido pelo gatilho com o filtro de corpo ligado, portanto redundante.
- **Decisao:** opcao 1, por ser a versao operacional da mesma regra que define a tendencia.

### 24/11/2026 | Codigo | Implementacao inicial (so venda)

- **Acao:** input `InpExigirBaixaNosDois`, funcao `BaixaNoOperacional()`, status `bloqueado_confluencia`, sufixo `_CONF` na tag.
- **Resultado:** compilou (0 errors, 0 warnings).
- **Correcao:** a regra foi implementada so para venda, mas o nome do input descrevia uma direcao, o que nao era a intencao. O PO apontou o problema.

### 24/11/2026 | Decisao | Regra simetrica e renomeacao do input

- **Motivacao do PO:** o parametro nao deveria descrever direcao. Ao avaliar as opcoes, a regra unilateral criaria um vies: o EA ficaria mais seletivo para venda do que para compra, e a comparacao com e sem a regra mediria esse vies junto com o efeito da confluencia.
- **Opcoes apresentadas:** (A) simetrica, renomeando para `InpExigirConfluenciaOperacional`; (B) so venda, com nome explicito.
- **Decisao do PO:** opcao A.

### 24/11/2026 | Codigo | Confluencia simetrica

- **Acao:**
  1. Input renomeado para `InpExigirConfluenciaOperacional` (padrao `false`).
  2. Funcao `ConfluenciaOperacional(sinal)`: para venda, fechamento do candle operacional abaixo de `media_ref - banda x ATR_ref`; para compra, acima de `media_ref + banda x ATR_ref`.
  3. Em `OnTick`, depois do limite diario e antes do filtro de noticia: sinal sem confluencia vira `bloqueado_confluencia` e nao entra.
  4. Tag com sufixo `_CONF` quando ligada. Linha `M0 | init | tempos` inclui `confluencia=on|off`.
- **Efeito sobre sombras:** a regra nao afeta o registro de sombras.
- **Resultado:** arquivo completo gerado. Compilacao pendente.
- **Parecer:** filtro de entrada apenas. Gatilho, stop, alvo e lote nao mudam. Os logs da versao so-venda (se houver) nao sao comparaveis com os da versao simetrica, porque a regra mudou para os dois lados.

---

## Pendencias

| ID | Pendencia | Responsavel | Status |
|---|---|---|---|
| P1 | Compilar a versao simetrica (`InpExigirConfluenciaOperacional`) | PO | Pendente |
| P2 | Definir limites de drawdown: 2%/5% do KAIROS ou 4%/8% do plano da mesa | PO | Pendente (decisao) |
| P3 | Definir janela de noticia: 10 min (especificacao) ou 30 min (instrucoes) | PO | Pendente (decisao) |
| P4 | DryRun EURUSD M15/H4 sem confluencia (preset Salomao): conferir candidatos, status e swap | PO | Pendente |
| P5 | DryRun EURUSD M15/H4 com `InpExigirConfluenciaOperacional = true`, para comparar com P4 | PO | Pendente |
| P6 | Calibrar `InpBandaAtr` pelo metodo da especificacao 5.2, por tempo e media | PO + Claude | Pendente |
| P7 | Validar a base de 365 dias do swap em modo de juros (BTCUSD) | PO | Pendente |
| P8 | Decidir se M2 entra no escopo ou fica so em pesquisa | PO | Pendente |
| P9 | Implementar reconciliacao de ordens reais (Bloco F) antes de qualquer envio real | Desenvolvimento | Pendente |
| P10 | Atualizar a especificacao (item 9) com a correcao do monitor de scalping, a referencia Galatas e a regra de confluencia | Claude | Pendente |
| P11 | Manual do KAIROS (referenciado no cabecalho) | Claude | Pendente |
| P12 | Verificar `ContaCompativel` (adiada por decisao do PO) | Desenvolvimento | Adiada |

Pendencia P13 (regra simetrica para compra) foi resolvida pela decisao A de 24/11/2026.

---

## Regras de registro

- Toda alteracao de codigo gera uma entrada com data, fase, acao, resultado e parecer.
- Toda decisao do PO gera uma entrada em "Decisao", com o motivo quando houver.
- Correcoes de afirmacoes anteriores sao registradas como "Correcao", sem apagar o original.
- Resultados de teste sao colados aqui com a configuracao completa (tag, simbolo, periodo e conta).
- Nomes de input descrevem a regra, nao uma direcao, salvo quando a regra for direcional por decisao registrada.
