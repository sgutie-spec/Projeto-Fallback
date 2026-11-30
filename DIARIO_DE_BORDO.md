# 📘 Diário de Bordo — Projeto Fallback
**Data de Criação:** 29/11/2026
**Status Atual:** Fase 0 — Preparação do Ambiente (Aguardando reinicialização do Windows)
**Local:** Computador Haizen 5 (Windows, 20GB RAM, Internet)

---

## 🏷️ 1. Identidade do Projeto
- **Nome do Projeto:** Projeto Fallback (Inspirado no mecanismo de troca automática de modelos de IA quando um falha).
- **Piloto (Você):** SGUTIE
- **Copiloto de IA (Eu):** NEXUS (O elo entre o SGUTIE e a tecnologia).
- **Filosofia:** "No tempo certo (Kairos), colheremos. Até lá, o Fallback nos mantém em movimento."

---

## 🎯 2. Objetivo Geral
Construir e reativar um **robô de trading automatizado** (iniciando com o projeto Kairos) capaz de operar no mercado financeiro. Utilizaremos **Inteligência Artificial gratuita e ilimitada** (via roteador local) como copiloto de programação e análise, eliminando a barreira dos limites de uso (erro 429) que paralisaram projetos anteriores.

**Objetivos de Longo Prazo:**
- Passar em uma Mesa Proprietária de Trader.
- Estruturar o projeto ALPHA-BOT.
- Consertar e utilizar a máquina AWS para rodar os robôs 24/7.

---

## 📜 3. A Linhagem dos Robôs (Histórico do SGUTIE)
- **Visão:** (Histórico) - Parado.
- **Sexta-Feira:** (Histórico) - Parado.
- **Jarvis:** (Histórico) - Parado.
- **Salomão:** Baseado em 1 Reis 3 (Sabedoria para julgar e discernir). Parado por limite de IA.
- **Kairos:** Baseado em Gálatas 6:9 (O tempo oportuno, esperar a confirmação). Parado por limite de IA. **É o nosso primeiro alvo de reativação.**

---

## ⚙️ 4. A Stack Tecnológica (O que estamos usando)
1.  **Docker Desktop:** A "Caixa Mágica" que vai rodar o roteador em segundo plano.
2.  **WSL 2 / Virtual Machine Platform:** O motor do Windows necessário para o Docker funcionar.
3.  **Node.js:** O "Botão de Ligar" para executar o roteador via comando `npx`.
4.  **Free LLM API:** O "Cano Mágico" (roteador open source) que conecta o Claude Code a mais de 1.300 modelos grátis (Google, Mistral, OpenRouter).
5.  **Claude Code:** O "Mecânico Robô" (interface de IA no terminal) que vai nos ajudar a programar.
6.  **Python (Futuro):** A linguagem do robô de trader.
7.  **CCXT (Futuro):** O telefone que liga para as corretoras.

---

## 🛠️ 5. Registro de Atividades (Marco Zero até Agora)

| Data | Atividade | Status |
|------|-----------|--------|
| 29/11/2026 | Criação do conceito, nomes (Fallback/Nexus/Sgutie) e Glossário | ✅ Concluído |
| 29/11/2026 | Definição da estrutura de pastas no Haizen 5 | ✅ Concluído |
| 29/11/2026 | Download do instalador do Docker Desktop | ✅ Concluído |
| 29/11/2026 | Tentativa de instalação do Docker (Erro de pré-requisito do WSL) | ⚠️ Ocorreu |
| 29/11/2026 | Execução do comando `wsl --install` no PowerShell (Admin) | ✅ Concluído |
| 29/11/2026 | **Ação Pendente:** Reiniciar o Windows para aplicar o WSL 2 | ⏳ Aguardando |

---

## 🚀 6. Próximos Passos (O Caminho a Seguir)

1.  **Agora:** Salvar este diário, fechar tudo e **reiniciar o Windows**.
2.  **Após o Reinício:** Instalar o Docker Desktop novamente (agora deve funcionar sem erros).
3.  **Passo 2:** Instalar o Node.js (LTS).
4.  **Passo 3:** Rodar o comando do Free LLM API no terminal.
5.  **Passo 4:** Instalar o VS Code para editar códigos.
6.  **Passo 5:** Reativar o código do **Kairos** usando o Claude Code via roteador Fallback.

---
*Assinado: SGUTIE (Piloto) & NEXUS (Copiloto de IA).*

## 🚀 Sessão 02: Fundação Concluída (Git & GitHub)

**Data:** 29/11/2026
**Status:** Ambiente Base 100% Concluído

### O que foi feito nesta sessão:
1. **Node.js:** Instalado e validado no terminal do VS Code (v26.13.1).
2. **Git:** Instalado (v2.56.1) e configurado para usar o VS Code como editor padrão e a branch principal como `main`.
3. **GitHub:** Conta criada (`sgutie-spec`) e repositório remoto configurado (`Projeto-Fallback`).
4. **Versionamento Inicial:** O projeto local foi conectado à nuvem. O primeiro `git push` foi realizado com sucesso (93 arquivos enviados, incluindo as pastas SALOMAO e KAIROS).
5. **Segurança:** Os arquivos do projeto (Diário, Glossário, códigos históricos) agora estão salvos e versionados no GitHub. A "Máquina do Tempo" está ativa.

### Aprendizados:
- O Git resolve o problema de perder arquivos ao renomear.
- O VS Code integra perfeitamente o terminal com o controle de versão.

### Próximo Passo:
- Instalar o Free LLM API (O Cano Mágico) via comando `curl` no terminal.

## 🚀 Sessão 03: O Cano Mágico Está no Ar (FreeLLMAPI)

**Data:** 29/11/2026
**Status:** Ambiente de IA 100% Operacional

### O que foi feito nesta sessão:
1. **Instalação do FreeLLMAPI:** O roteador foi baixado e configurado via Docker no WSL (Ubuntu), rodando na porta `3001`.
2. **Conta no Painel:** Criamos a conta de administrador local com o e-mail `samuca.gutierrez@gmail.com`.
3. **Chaves de Provedores:** Adicionamos a chave gratuita do **Google AI Studio** e outros 8 provedores gratuitos.
4. **Primeiro Teste:** O Playground foi testado com sucesso. A IA respondeu usando o modelo **Qwen3.8-27B** com **1 fallback** (prova de que o sistema de troca automática em caso de erro funcionou perfeitamente).

### Aprendizados:
- O Docker gerencia o roteador de forma isolada e eficiente.
- O painel é acessível via `http://localhost:3001`.
- O "Cano Mágico" já está abastecido com "frutinhas" grátis e pronto para uso.

### Próximo Passo:
- Instalar e conectar o **Claude Code** ao FreeLLMAPI para iniciar a programação do robô **Kairos**.

## 🏆 Sessão 04: O Mecânico Robô Está no Ar (Claude Code + FreeLLMAPI)

**Data:** 29/11/2026
**Status:** Ambiente 100% Operacional

### A Grande Conquista:
1. **Claude Code Instalado:** A ferramenta de IA para programação foi instalada e conectada ao FreeLLMAPI (nosso Cano Mágico).
2. **Conexão Validada:** O teste de chat foi um sucesso. O Claude Code respondeu usando o modelo "Opus 4.5" (roteado para um modelo grátis pelo nosso sistema).
3. **Contexto Absorvido:** A IA leu os arquivos do projeto e já identificou os robôs (Kairos, Salomao, Alpha-Bot) e o diário de bordo.
4. **Adeus, Limite:** A partir de agora, podemos programar, refatorar e analisar códigos sem nos preocupar com os limites de mensagens da Anthropic.

---

## 📊 2026-11-29: Implementação da Sessão no CSV de Candidatos (v1.2.1)

**Data:** 29/11/2026
**Status:** Compilado e Validado

### O que foi feito:
1. **Nova coluna `sessao`** adicionada ao CSV de candidatos: registra o horário UTC em que o sinal foi gerado (ASIA/LONDRES/NY/OVERLAP).
2. **Objetivo:** permitir análise de performance por sessão/horário na fase 0 — cada ativo pode ter janelas de operação distintas.
3. **Correção técnica:** `TimeHour(TimeGMT())` → `TimeToStruct(TimeGMT(), dt); int h = dt.hour;` para evitar erro de compilação em MQL5.
4. **Compilação:** 0 erros, 0 avisos, 5587 ms.
5. **Documento atualizado:** KAIROS v1.2.1 compilado, `.ex5` copiado para a pasta do projeto.

### Próximo Passo:
- Executar DryRun e validar a nova coluna `sessao` nos logs gerados.
- Avaliar a distribuição de resultados por sessão para identificar janelas de melhor performance.

---

## 🧩 2026-11-29: Notícias Standalone e Painel Consolidado (v1.2.2)

**Data:** 29/11/2026
**Status:** Compilado e Validado (0 erros, 0 avisos)

### O que foi feito:
1. **Módulo de notícias próprio:** o KAIROS deixou de usar as funções de calendário do `RiscoComum.mqh`. A lógica (`KairosCarregaNoticias`, `KairosEventoNaJanela`, `KairosNoticiaBloqueia`) vive agora dentro do `KAIROS_v1_2_2.mq5`, com estado próprio (`g_kairos_nots`, `g_kairos_nn`).
2. **RiscoComum intocado:** o arquivo compartilhado segue sendo usado por outros robôs e não foi alterado em nenhuma linha.
3. **Painel consolidado:** o alerta de notícia separado (`KAI_NOT`) foi removido do `OnTimer` e do `OnDeinit`. A informação de notícia (estado do filtro e próximo evento) aparece apenas nas linhas 8 e 9 do painel principal, conforme o layout aprovado.
4. **Integração:** `DecidePortoes` passou a chamar `KairosCarregaNoticias`/`KairosNoticiaBloqueia`; `PainelAtualiza` lê `g_kairos_nots`/`g_kairos_nn` e `KairosEventoNaJanela`.
5. **Versão:** `KAIROS_VERSAO` = 1.2.2. Binary `.ex5` recompilado e copiado para a pasta do projeto.

### Próximo Passo:
- Rodar DryRun e conferir no painel as linhas de notícia (status do filtro e contagem até o próximo evento).

## 📁 2026-11-29: Padronização de Nomenclatura (v1.2.2)

**Data:** 29/11/2026
**Status:** Concluído

### O que foi feito:
1. **Renomeação de arquivos:** `KAIROS_v1_2_2.*` → `KAIROS_v1_2_2.*` em todas as pastas (projeto, MT5 Experts) para alinhar o nome físico com a versão interna (1.2.2).
2. **Referências atualizadas:** `DIARIO_DE_BORDO.md`, `tester.ini`, `settings.local.json` e comentários de documentação dentro do `.mq5` agora apontam para v1.2.2.
3. **Objetivo:** eliminar a confusão entre o nome do arquivo (v1_2_2) e a versão real do código (1.2.2).
4. **Recompilação:** o `.ex5` foi recompilado com os comentários atualizados (envio real disponível quando `InpDryRun=false` e `InpEnableRealTrading=true`) e sincronizado com a pasta de Experts do MT5.

---

## 📊 2026-11-29: Organização de Parâmetros e Limpeza de Código (v1.2.2)

**Data:** 29/11/2026
**Status:** Compilado e Validado (0 erros, 0 avisos)

### O que foi feito:
1. **Cabeçalhos de seção nos parâmetros de entrada:** Organizados os 60+ parâmetros em 7 grupos lógicos com comentários visuais (`// ================== GRUPO ==================`):
   - Configuração Geral (Magic, DryRun, RealTrading)
   - Gestão de Risco e Capital (Risk%, DD, MaxTrades, Spread)
   - Sessões e Horários (London, NY, Reconcile, Lock)
   - Filtro de Notícias (Grau, Janela, Swap, Rollover)
   - Estratégia de Entrada/Saída (EMA, ATR, RR, PinBar, BodyDir)
   - Confluência e Validação (EMA200, ADX, Body, MFI, Vol, Candle, Pattern)
   - Saídas e Visualização (Comissão, Trailing, BE, MaxPos, Painel, CSV, Log)
2. **Remoção de bloco duplicado:** Eliminado duplicação completa de parâmetros (linhas 311-414) que causava 38 erros de compilação — variáveis como `InpCsvPasta`, `InpAtrMultSL`, `InpRR`, `InpDefaultCommissionPerLot` e todos os parâmetros de sinal/confluência estavam definidos duas vezes.
3. **Unificação da regra de sessões:** Confirmada consistência entre CSV logging, estatísticas de stop e painel — todos usam agora UTC/GMT estrito: ASIA 05-08, LONDRES 08-13, NY 13-20, OVERLAP 20-24/00-05.
4. **Reserva arquitetural mantida:** `InpReconcileIntervalSec` mantido para futura Feature D7 (reconciliação de estado com broker).
5. **Compilação limpa:** 0 erros, 0 avisos. Binário `.ex5` gerado e sincronizado nas duas pastas de Experts do MT5 (AppData/Roaming e Hantec Terminal).
6. **Validação de dados de teste:** Arquivos EURUSD confirmados em `MQL5/Files/Kairos_coleta/` — `Kairos_candidatos_EURUSD.h_M5_H1_EMA200_B100_BASE.csv` (368 bytes) disponível para análise da primeira rodada de testes.

### Próximo Passo:
- Analisar CSV de candidatos EURUSD para identificar janelas de melhor performance por sessão.
- Executar novos DryRuns com a versão organizada validando painel e logs.

---
*Assinado: SGUTIE (Piloto) & NEXUS (Copiloto de IA).*