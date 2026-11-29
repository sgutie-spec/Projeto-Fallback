# Diario de Bordo: KAIROS (SGUTIE)

Registro cronologico das decisoes, alteracoes de codigo, testes e pareceres.
Cada entrada indica o que foi feito, o resultado observado e o parecer.
Entradas com status **pendente** ainda dependem de teste ou de decisao do PO.

Legenda de fase: **Projeto** (decisao de escopo), **Codigo** (alteracao do EA),
**Verificacao** (compilacao ou validacao), **Teste** (DryRun ou backtest), **Decisao** (escolha do PO).

---

## Resumo do estado atual

| Item | Situacao |
|---|---|
| Versao do EA | KAIROS v1.0.0 (magic 20261201) |
| Compilacao | 0 errors, 0 warnings (confirmada em 24/11/2026, antes da alteracao de M15 e da tag de configuracao) |
| Tempo operacional aceito | M2 (so pesquisa), M5, M15 |
| Presets documentados | Salomao (M15/H4/EMA 200/banda 0,10) e KAIROS (M5/H1/EMA 200/banda 0,10) |
| Nomes de arquivo | Incluem a configuracao (`_M15_H4_EMA200_B100` etc.) |
| Envio real | Desligado. Depende do Bloco F (reconciliacao), ainda nao implementado |
| Testes em DryRun | Nenhum concluido ainda com a versao atual |
| Calibracao da banda | Pendente (metodo da especificacao, item 5.2) |

---

## Entradas

### 17/11/2026 | Projeto | Kick-off

- **Acao:** definicao do modelo "EnhancedX" (2 etapas) para a mesa RZR Funded, com objetivo de aprovacao em janeiro de 2027. Projeto inicial chamado EA_Alpha_RZR_EnhancedX.
- **Resultado:** plano de projeto, RACI e roadmap criados.
- **Parecer:** aprovado como estrutura de risco (DD diario 4%, DD total 8%, estatico).
- **Observacao:** esses limites ainda nao foram refletidos no KAIROS, que usa 2% e 5% (ver entrada de 24/11, pendencia P2).

### 18/11/2026 | Codigo | Base de entrada do Alpha-Bot

- **Acao:** estruturacao do codigo base de entrada.
- **Resultado:** compilou com sucesso (segundo o plano de projeto).
- **Parecer:** o codigo do Alpha-Bot ficou para tras quando o trabalho passou ao KAIROS, derivado do RoboTrader Salomao v1.6.3.

### 24/11/2026 | Codigo | Especificacao e codigo do KAIROS v1.0.0 gerados

- **Acao:** geracao da especificacao funcional e tecnica, do EA `KAIROS_v1_0_0.mq5` e do modulo `RiscoComum.mqh` (versao 2.02).
- **Resultado:** codigo gerado sem compilar nem testar. Especificacao declara status "nao compilado e nao testado".
- **Parecer:** base consistente, mas com pontos a validar: calibracao da banda, swap em modo de juros (base de 365 dias) e reconciliacao ausente.

### 24/11/2026 | Verificacao | Revisao critica da primeira versao

Foram identificadas inconsistencias entre documentos e codigo:

- Divergencia de drawdown entre o plano Alpha-Bot (4% diario, 8% total) e o KAIROS (2% diario, 5% total).
- Divergencia da janela de noticia: 10 minutos na especificacao, 30 minutos nas instrucoes do projeto.
- O plano Alpha-Bot pedia M15 ou H1; o KAIROS usava M2 ou M5.
- Regra de scalping da mesa (30% do lucro liquido em trades abaixo de 3 minutos) exige cuidado com M2.
- Parametros sem efeito: `InpReconcileIntervalSec` e `SIM_BALANCE_INICIAL`.

- **Parecer:** as divergencias de drawdown e de janela de noticia continuam pendentes de decisao do PO (P2 e P3 abaixo).

### 24/11/2026 | Verificacao | Compilacao no MetaEditor

- **Acao:** F7 no `KAIROS_v1_0_0.mq5` com `RiscoComum.mqh` na mesma pasta.
- **Resultado:** `0 errors, 0 warnings, 5117 ms`.
- **Parecer:** confirma sintaxe, tipos e includes. Nao confirma logica, conexao com a corretora nem calculos de lote e swap.

### 24/11/2026 | Decisao | Conta de teste e presets

- **Acao:** PO escolheu conta demo Hantec (hedge, USD, saldo inicial 10.620,24) para testes, por ser a mesma corretora da RZR Funded.
- **Decisao:** manter os inputs de tempo, media, periodo e banda livres, com comentario documentando o preset Salomao (M15/H4/EMA 200/banda 0,10) e o preset KAIROS (M5/H1). Nao ha seletor unico de preset.
- **Decisao:** aceitar M2, M5 e M15 como tempo operacional, com M2 restrito a pesquisa.
- **Decisao:** a verificacao de conta hedge (`ContaCompativel`) NAO entra nesta versao, por simplicidade.

### 24/11/2026 | Verificacao | Comparacao com o Salomao

- **Acao:** leitura do `RoboTrader_Salomao_v1_6_3.mq5` para confirmar que o preset M15/H4 reproduz a logica do original.
- **Resultado:** conferidos por busca no codigo, com equivalencia nos pontos abaixo:
  - Tendencia: H4, EMA 200, banda 0,10 (no Salomao fixos no codigo; no KAIROS, inputs com o mesmo valor padrao).
  - ATR de referencia e operacional: periodo 14.
  - Gatilho: pin bar com corpo < 30% do candle e sombra >= 2x corpo, mais engolfo.
  - Spread: limite de 0,10 x ATR operacional, com piso de 2 pontos ou stops level.
  - Stop e R:R por ativo: XAUUSD 1,5/2,0, US30 1,5/1,5, US100 1,5/2,0, demais pelos inputs (1,5 e 2,0).
- **Resultado com diferencas conhecidas:** magic (20261113 no Salomao, 20261201 no KAIROS), nomes de arquivo, nome da trava (`RoboTrader_Lock` e `Kairos_Lock`).
- **Limite da verificacao:** foi conferido por pontos-chave, nao por diff linha a linha.
- **Parecer:** o preset M15/H4/EMA 200/banda 0,10 do KAIROS deve reproduzir o Salomao. Isso so sera confirmado quando houver DryRun com os dois robos em periodos sobrepostos, ou com diff completo.

### 24/11/2026 | Correcao | Monitor de scalping

- **Acao:** revisao de uma afirmacao anterior.
- **Correcao:** havia sido dito que o erro da duracao em M5 podia chegar a 5 minutos. Isso estava superestimado. A entrada e avaliada no primeiro tick do candle novo, entao a duracao medida a partir do inicio do candle fica proxima da real.
- **Parecer:** o monitor continua aproximado e reinicia com o EA, mas o erro nao e tao grande quanto o estimado na especificacao. A especificacao (item 9) deve ser atualizada.

### 24/11/2026 | Codigo | M15 aceito e tag de configuracao nos arquivos

- **Acao:**
  1. `InpTFOperacional` aceita M2, M5 e M15. Descricao do input atualizada.
  2. Variavel global `g_cfg_tag` montada no inicio do `OnInit` com tempo operacional, referencia, tipo e periodo da media e banda (ex.: `M15_H4_EMA200_B100`).
  3. Arquivos de estado, log e simulacao levam a tag no nome:
     - `Kairos_state_ACCOUNT_<tag>.json` e `.tmp`
     - `Kairos_log_ACCOUNT_<tag>.csv`
     - `Kairos_sim_<simbolo>_<tag>.json` e `.tmp`
     - `Kairos_log_<simbolo>_<tag>.csv`
  4. `AggregateSimBalance` varre apenas arquivos da mesma tag, para que testes diferentes nao se misturem.
  5. Linha `M0 | init | tempos` inclui `config=<tag>`. O painel mostra a tag na primeira linha.
  6. Presets Salomao e KAIROS documentados no codigo, acima dos inputs de tempo.
- **Resultado:** arquivo completo gerado em `KAIROS_v1_0_0.mq5`. Nao compilado ainda.
- **Parecer:** ao mudar tempo, media ou banda, o robo passa a usar arquivos novos, sem herdar DD, contador de trades ou saldo base de outro teste. Os arquivos antigos (`Kairos_state_ACCOUNT.json`, `Kairos_sim_EURUSD.json`) sao ignorados e podem ser apagados.
- **Limite:** os dois robos (Salomao e KAIROS) ainda usam magic diferente, mas se forem rodados na mesma conta e no mesmo terminal com configuracoes iguais, a trava global de cada um e os magics continuam separados. Nao testar os dois ao mesmo tempo, como combinado.

### 24/11/2026 | Verificacao | Pendente: compilacao da versao com M15 e tags

- **Acao:** compilar o arquivo completo gerado (F7).
- **Resultado:** pendente. Esperado: 0 errors, 0 warnings.
- **Proximo passo:** confirmar a compilacao e registrar aqui.

---

## Pendencias

| ID | Pendencia | Responsavel | Status |
|---|---|---|---|
| P1 | Compilar a versao com M15 e tags de configuracao (F7) | PO | Pendente |
| P2 | Definir limites de drawdown: manter 2%/5% do KAIROS ou usar 4%/8% do plano da mesa | PO | Pendente (decisao) |
| P3 | Definir janela de noticia: 10 min (especificacao) ou 30 min (instrucoes) | PO | Pendente (decisao) |
| P4 | DryRun EURUSD M15/H4 (preset Salomao): conferir candidatos, status e swap | PO | Pendente |
| P5 | DryRun EURUSD M5/H1 (preset KAIROS) para comparar | PO | Pendente |
| P6 | Calibrar `InpBandaAtr` pelo metodo da especificacao 5.2, por tempo e media | PO + Claude | Pendente |
| P7 | Validar a base de 365 dias do swap em modo de juros (BTCUSD) | PO | Pendente |
| P8 | Decidir se M2 entra no escopo ou fica so em pesquisa | PO | Pendente |
| P9 | Implementar reconciliacao de ordens reais (Bloco F) antes de qualquer envio real | Desenvolvimento | Pendente |
| P10 | Atualizar a especificacao (item 9) com a correcao do erro do monitor de scalping | Claude | Pendente |
| P11 | Manual do KAIROS (referenciado no cabecalho) | Claude | Pendente |
| P12 | Verificar `ContaCompativel` (adiada por decisao do PO) | Desenvolvimento | Adiada |

---

## Regras de registro

- Toda alteracao de codigo gera uma entrada com data, fase, acao, resultado e parecer.
- Toda decisao do PO gera uma entrada em "Decisao", com o motivo quando houver.
- Correcoes de afirmacoes anteriores sao registradas como "Correcao", sem apagar o original.
- Resultados de teste sao colados aqui com a configuracao completa (tag, simbolo, periodo e conta).
