# Xray Cypress — Instalação e execução

Guia para instalar a extensão a partir do arquivo `.vsix` e usá-la para gerar specs Cypress de API
a partir de casos de teste do Xray Cloud, abrindo o Pull Request no Azure DevOps.

- **Arquivo:** `xray-cypress-vscode-0.2.0.vsix`
- **Versão:** 0.2.0

## 1. Pré-requisitos

| Item | Detalhe |
| --- | --- |
| VS Code | versão **1.90 ou superior** |
| GitHub Copilot Chat | instalado e com login ativo (a geração usa o modelo do Copilot; não há API key) |
| Credenciais do Xray Cloud | `Client ID` e `Client Secret` (Jira → Configurações → Xray → API Keys) |
| Acesso ao Azure DevOps | conta Microsoft com acesso ao repositório de automação (login OAuth2, sem token) |
| Pasta do projeto | a pasta do repositório de automação aberta no VS Code (é nela que fica o `.env`) |

## 2. Instalação

### Opção A — pela interface do VS Code

1. Abra o VS Code.
2. Abra a visão **Extensões** (`Ctrl+Shift+X`).
3. Clique no menu **`...`** (canto superior direito da visão) e escolha **Instalar do VSIX...**.
4. Selecione o arquivo `xray-cypress-vscode-0.2.0.vsix`.
5. Se pedido, clique em **Recarregar** (ou rode `Developer: Reload Window`).

### Opção B — pelo terminal

```bash
code --install-extension xray-cypress-vscode-0.2.0.vsix
```

Para conferir:

```bash
code --list-extensions --show-versions | grep xray-cypress
# vericode.xray-cypress-vscode@0.2.0
```

### Atualizar ou remover

- **Atualizar:** instale o novo `.vsix` pelo mesmo caminho; ele substitui a versão anterior.
- **Remover:** `code --uninstall-extension vericode.xray-cypress-vscode`.

## 3. Configuração inicial (arquivo `.env`)

Toda a configuração da extensão fica em um arquivo **`.env` na pasta aberta** no VS Code. Não existe
nenhuma outra configuração (nem settings do VS Code).

1. Abra a pasta do projeto de automação (**Arquivo → Abrir Pasta**).
2. Ao iniciar, a extensão abre a tela **Xray Cypress — Bem-vindo** com o checklist das credenciais.
   Se ela não abrir, rode `Xray Cypress: Mostrar tela de boas-vindas` na paleta (`Ctrl+Shift+P`).
3. Clique em **Criar/abrir .env** (ou rode `Xray Cypress: Criar/abrir arquivo .env`). A extensão cria
   o `.env` e um `.env.example` com o modelo, **sem sobrescrever** arquivos existentes, e oferece
   adicionar `.env` ao `.gitignore`. Aceite essa oferta.
4. Preencha o `.env`:

   ```dotenv
   # --- Xray Cloud ---
   XRAY_CLIENT_ID=seu-client-id
   XRAY_CLIENT_SECRET=seu-client-secret
   # Test Execution gravada na linha 1 do spec (opcional, mas recomendada)
   XRAY_TEST_EXECUTION_KEY=PROJ-1234

   # --- Azure DevOps (a autenticação é OAuth2: não há token aqui) ---
   ADO_ORG_URL=https://dev.azure.com/minha-org
   ADO_PROJECT=meu-projeto
   ADO_REPO_ID=meu-repositorio
   ADO_SOURCE_BRANCH=main
   ADO_TARGET_BRANCH=staging

   # --- Opcionais ---
   # DEV_REPO_TAGS=cadu-cliente-api,cadu-contrato-api
   # COPILOT_MODEL_FAMILY=
   ```

   | Variável | Obrigatória | Para que serve |
   | --- | --- | --- |
   | `XRAY_CLIENT_ID`, `XRAY_CLIENT_SECRET` | sim | Autenticação no Xray Cloud |
   | `ADO_ORG_URL` | sim | URL da organização (deve começar com `https://`) |
   | `ADO_PROJECT`, `ADO_REPO_ID` | sim | Projeto e repositório no Azure DevOps |
   | `XRAY_TEST_EXECUTION_KEY` | não | Vai na linha 1 do spec (`// @testExecutionKey=...`). Sem ela, o spec usa `TODO` e o validador avisa |
   | `ADO_SOURCE_BRANCH` | não | Base das branches novas e da checagem de duplicidade (padrão `main`) |
   | `ADO_TARGET_BRANCH` | não | Destino do PR (padrão `staging`) |
   | `DEV_REPO_TAGS` | não | Nomes exatos (diferenciam maiúsculas) dos repositórios de dev, para a tag da execução pós-deploy |
   | `COPILOT_MODEL_FAMILY` | não | Família do modelo do Copilot (vazio = automático) |

5. **Salve** o arquivo e **recarregue a janela** (`Ctrl+Shift+P` → `Developer: Reload Window`).
6. Volte à tela de boas-vindas (ou clique em **Verificar novamente**): todas as variáveis
   obrigatórias devem aparecer com ✅.

> **Nunca versione o `.env`.** Ele contém credenciais. A extensão avisa se ele não estiver no
> `.gitignore`, nunca registra valores nos logs e só envia spec e fixture no commit.

### Login no Azure DevOps (OAuth2)

1. Rode `Xray Cypress: Entrar com conta Microsoft (Azure DevOps)` (ou clique em **Resolver** na tela
   de boas-vindas).
2. Entre com a conta que tem acesso ao repositório.

Se a sua organização exigir consentimento de administrador para o recurso do Azure DevOps, o login
pode pedir aprovação do administrador do tenant na primeira vez.

### Como saber se está tudo certo

A tela de boas-vindas mostra um aviso verde quando estão OK: variáveis obrigatórias do `.env`,
GitHub Copilot e conta Microsoft. O item **Xray Cypress** na barra de status (canto inferior
esquerdo) mostra **✓** quando tudo está OK e **⚠** quando há pendências.

## 4. Como executar

O mesmo agente pode ser acionado de três formas.

### 4.1 Pelo menu do VS Code

- Clique em **Xray Cypress** na barra de status e escolha uma ação, ou
- abra a paleta (`Ctrl+Shift+P`) e digite **Xray Cypress**.

| Comando | O que faz |
| --- | --- |
| Gerar spec a partir de chave Xray | Pergunta a chave, a pasta de funcionalidade e se deve forçar a regeneração |
| Commitar spec gerado e abrir PR | Commita o conteúdo das abas revisadas e abre o PR |
| Criar/abrir arquivo .env | Cria o modelo do `.env` e o abre |
| Entrar com conta Microsoft (Azure DevOps) | Faz o login OAuth2 |
| Mostrar tela de boas-vindas | Abre o checklist de credenciais |
| Abrir menu | Mostra o menu de ações |

### 4.2 Pelo chat (`@xray`)

No Copilot Chat, mencione o agente:

```text
@xray PROJ-123 analiseManual
```

### 4.3 Pelos comandos `/` do chat

| Comando | Exemplo | O que faz |
| --- | --- | --- |
| `/gerar` | `@xray /gerar PROJ-123 analiseManual --force --repo=cadu-cliente-api` | Gera spec e fixture e abre as abas de revisão |
| `/commitar` | `@xray /commitar` | Mostra os specs prontos e um botão para commitar e abrir o PR (pede confirmação) |
| `/status` | `@xray /status` | Mostra o checklist do `.env`, o Copilot e a conta Microsoft |
| `/env` | `@xray /env` | Cria/abre o `.env` |
| `/login` | `@xray /login` | Entra com a conta Microsoft |
| `/ajuda` | `@xray /ajuda` | Lista os comandos |

Parâmetros de `/gerar` (em qualquer ordem):

- `PROJ-123` — chave do caso de teste Xray (obrigatória);
- `analiseManual` — pasta de funcionalidade (opcional; também vira a tag de produto `@analiseManual`);
- `--force` — gera mesmo que o spec já exista;
- `--repo=nome-do-repo` — tag do repositório de dev para execução pós-deploy.

## 5. Fluxo completo de uso

1. **Gerar** — informe a chave Xray (ex.: `PROJ-123`). A extensão busca o teste no Xray, monta a
   fixture, lê exemplos e helpers do repositório no Azure DevOps e pede ao Copilot o spec.
   A geração pode ser cancelada.
2. **Revisar** — o spec (`.cy.js`) e a fixture (`.json`) abrem em abas novas. Edite à vontade. Os
   avisos do validador aparecem no painel **Problemas** (por exemplo: falta de `jiraKey`, de tags ou
   do `@testExecutionKey`, uso de `.skip` ou de `cy.request`).
3. **Commitar** — rode **Commitar spec gerado e abrir PR** (ou `/commitar`) e confirme. A extensão:
   - cria (ou reaproveita) a branch `feature/AAAAMM/<nomeDoSpec>` a partir de `ADO_SOURCE_BRANCH`;
   - grava o spec em `/cypress/e2e/api/<funcionalidade>/<nomeDoSpec>.cy.js` e a fixture em
     `/cypress/fixtures/<funcionalidade>/body<Chave>.json`;
   - abre o PR para `ADO_TARGET_BRANCH` (`staging`), com checklist pré-merge.
4. **Após o PR** — anexe o relatório Mochawesome (HML) à descrição, conforme o padrão do time, e
   siga o BMG Flow: a execução na pipeline em HML acontece depois do merge na `staging`.

A extensão **bloqueia** PR de `feature/*` para `main` ou `release/*`.

## 6. Solução de problemas

| Sintoma | Causa provável | O que fazer |
| --- | --- | --- |
| Tela de boas-vindas com ❌ em variáveis | `.env` ausente, vazio ou com valor inválido | Preencha o `.env`, salve e recarregue a janela |
| "Arquivo .env não encontrado" | Pasta errada aberta, ou `.env` ainda não criado | Abra a pasta do projeto e rode `Criar/abrir arquivo .env` |
| "Nenhum modelo do GitHub Copilot disponível" | Copilot Chat ausente ou sem login | Instale/entre no GitHub Copilot Chat; aceite o pedido de acesso da extensão |
| "Sem permissão para usar o GitHub Copilot" | Consentimento negado | Rode o comando de novo e aceite o pedido de acesso |
| `@xray` não aparece no chat | Copilot Chat ausente ou janela não recarregada | Instale o Copilot Chat e recarregue a janela |
| Erro ao autenticar no Xray (401/403) | `XRAY_CLIENT_ID`/`SECRET` incorretos | Confira a API Key no Xray e atualize o `.env` |
| Erro 401/403 do Azure DevOps | Conta Microsoft sem acesso ou sessão expirada | Rode `Entrar com conta Microsoft`; confira o acesso ao repositório |
| "Já existe um spec..." | Spec já presente na `main` ou na `staging` | Use `--force` (ou "Forçar regeneração") se for intencional |
| "Combinação de branches bloqueada" | `ADO_TARGET_BRANCH` aponta para `main` ou `release/*` | Use `staging` como destino de PRs de feature |
| Avisos no spec (painel Problemas) | O spec fugiu do padrão de tags/Xray | Corrija antes de commitar; mensagens marcadas `(alterar mensagem aqui)` precisam do texto real |
| Aviso sobre segredo na fixture | Um campo como `senha`/`token` veio dos passos do Xray | Troque por `Cypress.env('chave')` e remova o valor da fixture |

Os logs ficam no painel **Saída** (`Ctrl+Shift+U`), canal **Xray Cypress Generator**. Valores de
credenciais nunca são registrados.

## 7. Pré-requisitos do repositório de automação (fora da extensão)

Para o spec gerado rodar e reportar ao Xray, o repositório de destino precisa de:

- `@cypress/grep@5.0.0` registrado em `cypress/support/e2e.js` e em `cypress.config.js`;
- `cypress-plugin-api@2.11.2`, importado **apenas** nos specs de API;
- `utils/xrayJunitWriter.js` e `utils/xrayJunitUploader.js`, com o bloco de setup do Xray no `e2e.js`;
- `cypress-mochawesome-reporter@^4.0.2` (relatório HTML exigido como evidência do PR);
- os scripts `cy:run`, `cy:run:hml`, `cy:run:uat` e `prepare:env`, e o `azure-pipelines.yml` que
  estende o template de QA.

Não confunda o `.env` da extensão com o `azure-secrets.json`/`cypress.env.json` do repositório de
automação: este último é preenchido pela pipeline com os secrets de HML/UAT. Nenhum dos dois deve ser
versionado com valores reais.

## 8. Gerar o `.vsix` a partir do código-fonte

Em `vscode-extension/`:

```bash
npm install
npm run typecheck      # verificação de tipos
npm run lint           # ESLint
npm run test:unit      # testes unitários
npm run compile        # bundle em dist/extension.js
npx vsce package --no-dependencies --allow-missing-repository
```

O arquivo `xray-cypress-vscode-0.2.0.vsix` é gerado na pasta `vscode-extension/`.
