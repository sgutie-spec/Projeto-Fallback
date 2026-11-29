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