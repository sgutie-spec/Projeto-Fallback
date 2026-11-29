# 📚 Glossário do Projeto Fallback
**Registrado por:** NEXUS | **Para:** SGUTIE

Excelente ideia, SGUTIE. Um bom piloto conhece os instrumentos do seu painel. Aqui está o glossário completo do que estamos montando, explicado de forma simples, mas com o rigor técnico necessário.

---

## 🗂️ Onde guardar este conhecimento?

Antes do glossário, uma recomendação prática: **crie uma pasta no seu computador chamada `Projeto_Fallback`**. Dentro dela, crie um arquivo chamado `GLOSSARIO.md` (ou `.txt`) e cole este conteúdo. Você também pode manter uma cópia no seu celular (Google Keep, Notion, etc.) para consultar quando estiver longe do computador.

---

## 🧠 GLOSSÁRIO TÉCNICO E CONCEITUAL

### 1. A Infraestrutura (O "Cano Mágico" e a "Caixa Mágica")

| Termo | O que é | Para que serve no Projeto |
|-------|---------|---------------------------|
| **Docker / Docker Desktop** | A "Caixa Mágica". Um software que cria "caixas" (contêineres) isoladas para rodar programas. | Vai rodar o roteador Free LLM API em segundo plano, sem sujar o seu Windows. |
| **Contêiner (Container)** | A "caixa" em si. Um ambiente leve e isolado com tudo o que um programa precisa para rodar. | Cada serviço (roteador, banco de dados) fica dentro de um contêiner. |
| **Imagem (Image)** | A "receita de bolo" ou o "molde" do contêiner. É o arquivo estático que contém o programa. | Quando você baixa o Free LLM API, está baixando a imagem dele. |
| **WSL 2** (Windows Subsystem for Linux) | Um "tradutor" que permite rodar programas de Linux dentro do Windows. | É o motor que o Docker usa no Windows para funcionar de forma eficiente. |
| **Free LLM API** | O "Cano Mágico". Um roteador open source que conecta seu computador a centenas de modelos de IA gratuitos. | É o coração do Projeto Fallback. Ele troca de modelo quando um falha. |
| **Roteador (Router)** | O software que recebe seus pedidos e decide para qual modelo de IA enviar. | O Free LLM API é o nosso roteador. Ele gerencia a "Fallback Chain". |
| **Porta (Port)** | O "número do apartamento" no seu computador. Cada programa usa uma porta para se comunicar. | O roteador vai rodar na porta `3001` (ou `31415` se usar o app de desktop). |
| **localhost** | O endereço do seu próprio computador. "Local" = aqui mesmo. | `http://localhost:3001` é o endereço do painel do roteador. |
| **127.0.0.1** | Outra forma de escrever "localhost". | Usado pelo app de desktop do Free LLM API. |

---

### 2. A Inteligência Artificial (O "Mecânico Robô")

| Termo | O que é | Para que serve no Projeto |
|-------|---------|---------------------------|
| **LLM** (Large Language Model) | Um "cérebro" de IA treinado com enormes quantidades de texto. Ex: GPT, Gemini, Claude, Mistral. | É o que vai te ajudar a escrever o código do robô. |
| **Claude Code** | O "Mecânico Robô". Ferramenta de linha de comando da Anthropic que usa a IA para programar. | É a interface onde você conversa com a IA e ela escreve/edita arquivos. |
| **API** (Application Programming Interface) | O "garçom". Um conjunto de regras que permite um programa pedir coisas a outro. | Você pede à IA via API; a IA responde via API. |
| **API Key (Chave de API)** | O "crachá de acesso". Um código secreto que identifica você ao usar um serviço. | Você pega chaves grátis no Google, Mistral e OpenRouter para usar a IA. |
| **Token** | A "unidade de pensamento" da IA. Pode ser uma palavra, parte de uma palavra ou um caractere. | Os limites de uso são medidos em tokens. O roteador gerencia 10 bilhões por mês. |
| **429 / Erro 429** | O código de "Limite Excedido". A IA diz: "Você já usou sua cota, espere um pouco". | É exatamente o que o Projeto Fallback resolve: quando um modelo dá 429, ele troca para outro. |
| **5xx / Erro de Servidor** | Erros do lado do servidor da IA (ex: 500, 502, 503). | Também aciona a troca de modelo no roteador. |
| **Fallback Chain** | A "fila de modelos". Uma lista ordenada de modelos para tentar em caso de falha. | O roteador percorre essa fila automaticamente. |
| **Nota de Passagem (Handoff)** | O "bilhete" que a IA deixa para a próxima. Um resumo do contexto da conversa. | Quando o roteador troca de modelo, ele passa esse bilhete para o novo modelo continuar de onde parou. |
| **Prompt** | O "pedido" ou "comando" que você dá à IA. | A qualidade do prompt determina a qualidade da resposta. |

---

### 3. O Ambiente de Desenvolvimento (A "Caixa de Ferramentas")

| Termo | O que é | Para que serve no Projeto |
|-------|---------|---------------------------|
| **Node.js** | O "Botão de Ligar". Um ambiente de execução de JavaScript. | Fornece o comando `npx` que instala e roda o Free LLM API. |
| **npx** | Um "instalador mágico" que executa pacotes do Node.js sem precisar instalá-los permanentemente. | Usado nos comandos `npx freellmapi launch` e `npx freellmapi setup-claude`. |
| **Terminal / PowerShell / CMD** | A "tela preta". Onde você digita comandos em vez de clicar em botões. | Onde você vai rodar os comandos de instalação e configuração. |
| **Comando / Linha de Comando** | Uma instrução escrita que o computador executa. | Ex: `curl -fsSL https://freellmapi.co/install.sh | bash`. |
| **curl** | Uma "ferramenta de download" no terminal. | Usado para baixar e executar o instalador do Free LLM API. |
| **bash** | Um "intérprete de comandos" no Linux/macOS. | No Windows, o WSL 2 fornece esse intérprete. |
| **Python** | A "linguagem de programação" do seu robô de trader. | Onde você escreverá as regras de compra e venda. |
| **Biblioteca (Library)** | Um "kit de ferramentas" pronto que você importa no seu código. | Ex: `pandas` (dados), `ccxt` (conexão com corretoras), `numpy` (cálculos). |
| **Ambiente Virtual (venv)** | Uma "bolha" isolada para instalar as bibliotecas do seu projeto. | Evita conflitos com outros programas do computador. |

---

### 4. O Mercado Financeiro e o Robô de Trader

| Termo | O que é | Para que serve no Projeto |
|-------|---------|---------------------------|
| **Trading Algorítmico** | O uso de programas para executar operações no mercado automaticamente. | É o que o robô faz. |
| **Exchange / Corretora** | O "mercado" onde você compra e vende ativos (ex: Binance, MetaTrader). | Onde o robô vai operar. |
| **Testnet** | Um "laboratório de testes" de uma exchange. Dinheiro falso, mercado real. | Onde você testa o robô sem arriscar dinheiro real. |
| **Paper Trading** | Similar ao Testnet: operar com dinheiro simulado. | Permite validar a estratégia em tempo real sem risco. |
| **Backtest** | Rodar a estratégia em dados do passado para ver como ela teria se saído. | Essencial antes de arriscar qualquer dinheiro. |
| **Ordem (Order)** | A instrução de compra ou venda enviada à corretora. | Ex: "Comprar 0.001 BTC a mercado". |
| **Stop Loss** | A "rede de segurança". Vende automaticamente se o preço cair até certo ponto, limitando a perda. | Protege o capital. |
| **Take Profit** | A "meta de lucro". Vende automaticamente quando o preço atinge o alvo desejado. | Garante o lucro. |
| **Drawdown** | A "queda máxima" do valor do seu capital em um período. | Mede o risco. Um drawdown de 50% significa que você perdeu metade do dinheiro no pior momento. |
| **CCXT** | Um "tradutor universal" para exchanges. Uma biblioteca Python que fala com várias corretoras. | Permite que seu robô se conecte a Binance, Kraken, etc., com o mesmo código. |
| **Kairos** | O nome do seu robô mais recente. Significa "tempo oportuno" (Gálatas 6:9). | Espera a confirmação antes de agir. É o primeiro que vamos reativar. |
| **Salomão** | O nome do seu penúltimo robô. Referência a 1 Reis 3 (sabedoria para julgar). | Discernimento nas decisões. |

---

## 📝 Como usar este glossário

1.  **Salve** este texto em um arquivo `GLOSSARIO.md` na pasta `Projeto_Fallback`.
2.  **Consulte** sempre que encontrar um termo novo.
3.  **Peça ao NEXUS** para adicionar novos termos conforme avançarmos.

**Dica de ouro:** Sempre que eu usar um termo que você não lembra, me pergunte: *"Nexus, o que era [termo] mesmo?"* Eu responderei e atualizarei o glossário.

---

Agora, **me diga:** a instalação do Docker terminou? Apareceu o ícone da baleia? Se sim, partimos para o **Passo 2: Node.js**. 🚀