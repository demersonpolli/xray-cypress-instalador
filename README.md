# coe-playright-skills — fluxo de QA assistido (Copilot + Playwright + Jira/Xray)

Pacote de **GitHub Copilot Agent Skills** que leva uma história do Jira até a publicação da execução no Xray Cloud, adaptando-se ao repositório de automação onde for instalado. Não depende de nenhum repositório específico: a skill `qa-00` descobre as convenções do repositório e as demais as seguem.

## Conteúdo do pacote

O ZIP `coe-playright-skills.zip` contém tudo; `README.md` e `install.ps1` também podem ser entregues soltos, **ao lado do ZIP**:

```
coe-playright-skills.zip
 └── coe-playright-skills/
     ├── README.md
     ├── install.ps1                      # instalador (PowerShell 5.1+)
     └── skills/
         ├── qa-00-mapear-repositorio/    # descobre as convenções do repo → qa/target/_perfil-repo.md
         │   └── scripts/diagnostico.mjs
         ├── qa-01-analisar-historia/     # Jira (MCP Atlassian) → 00-historia.md
         ├── qa-02-gerar-cenarios/        # história → 01-cenarios.md (CT-nn em Gherkin)
         ├── qa-03-gerar-spec/            # CT → spec Playwright
         ├── qa-04-revisar-execucao/      # resultados → evidências HTML/PDF + classificação dos vermelhos
         │   └── scripts/evidencias-gerar.mjs
         └── qa-05-xray/                  # cria Tests e publica a Test Execution no Xray Cloud
             └── scripts/{_xray,xray-criar-testes,xray-publicar}.mjs
```

Os scripts `.mjs` usam apenas módulos nativos do Node; **não há `npm install`**.

## Requisitos

| Requisito | Para quê |
|---|---|
| Repositório **Git** local | destino da instalação |
| **VS Code** com GitHub Copilot Chat (modo Agent) com suporte a Agent Skills | usar as skills |
| **Node.js 18+** | scripts das skills `qa-00`, `qa-04`, `qa-05` |
| **Playwright** com reporters `json` e `junit` no `playwright.config` | evidências (`qa-04`) e Xray (`qa-05`) |
| Conta Atlassian com acesso ao projeto | MCP Atlassian (`qa-01`) |
| Client ID/Secret do **Xray Cloud** | `qa-05` (opcional se não usar Xray) |

Reporters esperados no `playwright.config.ts`:

```ts
reporter: [
  ['html', { outputFolder: 'reports/html', open: 'never' }],
  ['json', { outputFile: 'reports/results.json' }],
  ['junit', { outputFile: 'reports/junit-results.xml' }],
],
```

## Instalação

Duas formas equivalentes. Em ambas, o instalador pergunta pelo arquivo de secrets do Xray (veja abaixo).

**A) Sem extrair (recomendado):** coloque `install.ps1` e `coe-playright-skills.zip` na mesma pasta e execute:

```powershell
cd <pasta-com-zip-e-script>
Get-ChildItem . | Unblock-File          # só se o Windows marcou os arquivos como baixados
.\install.ps1 -Repositorio C:\caminho\do\repositorio
```

O script usa o `coe-playright-skills*.zip` mais recente ao lado dele. O ZIP pode estar em outro lugar: `-Pacote C:\caminho\coe-playright-skills.zip`.

**B) Extraindo:** extraia o ZIP, entre na pasta `coe-playright-skills` e execute `.\install.ps1 -Repositorio C:\caminho\do\repositorio` (o script usa a pasta `skills/` ao lado dele).

Se a política de execução bloquear scripts: `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Repositorio C:\caminho\do\repositorio`.

Depois, revise o que mudou (`git status`, `git diff`) e faça o commit se concordar. **O instalador não faz commit.** Para simular sem alterar nada: `-WhatIf`.

### Parâmetros

| Parâmetro | Padrão | Efeito |
|---|---|---|
| `-Repositorio` | diretório atual | Caminho do repositório ou de qualquer subpasta dele. A instalação sempre usa a raiz do Git. Falha se não houver repositório Git (o script não executa `git init`). |
| `-Pacote` | automático | Caminho do ZIP. Sem ele: pasta `skills/` ao lado do script ou `coe-playright-skills*.zip` ao lado do script. |
| `-Destino` | `github` | `github` → `.github/skills` · `claude` → `.claude/skills` |
| `-SecretsArquivo` | pergunta | Arquivo de secrets existente a copiar para `config/<Ambiente>-secrets.json`. |
| `-Ambiente` | `hml` | Nome do ambiente no arquivo de secrets (`config/<Ambiente>-secrets.json`). |
| `-SemSecrets` | desligado | Não trata o arquivo de secrets. |
| `-NaoPerguntar` | desligado | Sem perguntas interativas (sem `-SecretsArquivo`, cria o template). |
| `-Forcar` | desligado | Sobrescreve skills já instaladas e o arquivo de secrets existente. Sem ele, o que existe é mantido. |
| `-SemMcp` | desligado | Não toca em `.vscode/mcp.json`. |
| `-SemGitignore` | desligado | Não toca em `.gitignore`. |
| `-WhatIf` | — | Mostra o que seria feito (e não faz perguntas). |

### O que o instalador faz

1. Localiza a raiz do repositório Git.
2. Obtém as skills (ZIP ou pasta `skills/`); arquivos temporários da extração são removidos ao final.
3. Verifica Node 18+, Playwright no `package.json` e reporters `json`/`junit` — **apenas avisa**, não altera `package.json` nem o config do Playwright.
4. Copia as 6 skills para `.github/skills/` (ou `.claude/skills/`).
5. Acrescenta ao `.gitignore`, se faltarem: `qa/target/`, `config/*-secrets.json`, `.env`.
6. Cria ou mescla `.vscode/mcp.json` com o servidor `atlassian` (`https://mcp.atlassian.com/v1/mcp`). Se o arquivo existir, ele é reescrito já com o servidor incluído (a formatação pode mudar; revise com `git diff`). Se contiver comentários (JSONC), o script não o altera e imprime o trecho para colar manualmente.
7. Trata o arquivo de secrets (próxima seção).

### Arquivo de secrets

O Xray (`qa-05`) lê as credenciais de `config/<ambiente>-secrets.json`. O instalador:

- Se o arquivo **já existe**, mantém (`-Forcar` substitui).
- Senão, **pergunta** o caminho de um arquivo de secrets que você já tenha. Ele é validado (JSON) e copiado para `config/<Ambiente>-secrets.json` (a codificação é normalizada para UTF-8 sem BOM, exigido pelo Node).
- Se você **deixar em branco** (ou usar `-NaoPerguntar`), cria um **template vazio** para você preencher:

```json
{
  "XRAY_CLIENT_ID": "",
  "XRAY_CLIENT_SECRET": "",
  "JIRA_PROJECT_KEY": "",
  "JIRA_BASE_URL": ""
}
```

Ao final, o instalador confere (`git check-ignore`) que o arquivo está ignorado pelo Git e avisa se não estiver. Nunca faça commit de segredos.

### Instalação manual (sem o script)

```powershell
Copy-Item -Recurse <pasta-extraida>\skills\* <repo>\.github\skills\
Add-Content <repo>\.gitignore "qa/target/`nconfig/*-secrets.json`n.env"
```

E em `<repo>\.vscode\mcp.json`:

```json
{ "servers": { "atlassian": { "type": "http", "url": "https://mcp.atlassian.com/v1/mcp" } } }
```

### Atualizar ou remover

- **Atualizar:** baixe o ZIP novo (ao lado do `install.ps1`) e rode `.\install.ps1 -Repositorio <repo> -Forcar`. Atenção: `-Forcar` também substitui o arquivo de secrets; use `-SemSecrets` para preservá-lo.
- **Remover:** apague as pastas `qa-00-…` a `qa-05-…` de `.github/skills/` (ou `.claude/skills/`) e, se quiser, as entradas do `.gitignore` e do `mcp.json`.

## Como usar

Abra o repositório no VS Code, no Copilot Chat em modo **Agent**. As skills são escolhidas pela descrição; peça em linguagem natural ou cite a skill pelo nome. Se elas não forem detectadas, confirme que o suporte a Agent Skills está habilitado nas configurações do VS Code (`chat.useAgentSkills`) e recarregue a janela.

| # | Skill | Exemplo de pedido | Entrada → Saída |
|---|---|---|---|
| 0 | `qa-00-mapear-repositorio` | "Mapeie este repositório para o fluxo de QA" | repo → `qa/target/_perfil-repo.md` (uma vez por repo; refaça se a estrutura mudar) |
| 1 | `qa-01-analisar-historia` | "Analise a história CONSIG-123" | Jira → `qa/target/CONSIG-123/00-historia.md` + lacunas |
| 2 | `qa-02-gerar-cenarios` | "Gere os cenários de CONSIG-123" | 00-historia (+ contrato) → `01-cenarios.md` |
| 3 | `qa-05-xray` (parte A) | "Crie os testes de CONSIG-123 no Xray na pasta /X, plan CONSIG-900" | 01-cenarios → Tests no Xray + `02-xray-ids.json` |
| 4 | `qa-03-gerar-spec` | "Gere o spec do CT-01 de CONSIG-123" | 01-cenarios → spec no repositório + `03-specs.md` |
| 5 | você executa os testes | `npx playwright test -g CONSIG-123` | `reports/results.json` e `junit-results.xml` |
| 6 | `qa-04-revisar-execucao` | "Revise a execução de CONSIG-123" | resultados → `evidencias/` (HTML/PDF) + bugs em `bugs/` |
| 7 | `qa-05-xray` (parte B) | "Publique a execução de CONSIG-123 no Xray" | JUnit + PDFs → Test Execution + comentário na história |

O passo 3 (Xray) é opcional; sem ele os specs usam a chave `PENDENTE`.

### Garantias do fluxo

- **Nada sobe ao Jira/Xray sem você ver antes**: bugs só são criados com um "sim" por bug; os scripts do Xray têm `--dry-run` e pedem confirmação.
- **Sem requisito inventado:** cenário sem critério de aceite vira "Pendência".
- **Sem campo de API inventado:** sem contrato, o spec usa `// SONDAR:` e asserção genérica.
- **"Passou" só vem de execução:** só com `results.json`/`junit-results.xml` da rodada atual.
- **Sem credencial no código** nem na evidência: o gerador mascara URL, `Authorization`/`Bearer`, `password`, `secret` e `cookie`.

### Arquivos de trabalho (`qa/target/`, não versionados)

| Arquivo | Origem |
|---|---|
| `_perfil-repo.md`, `_diagnostico.txt` | `qa-00` |
| `<KEY>/00-historia.md` e `.json` | `qa-01` |
| `<KEY>/01-contrato.md` (opcional) | você, ou extraído de Swagger local |
| `<KEY>/01-cenarios.md` | `qa-02` |
| `<KEY>/02-xray-ids.json` | `qa-05` (criar Tests) |
| `<KEY>/03-specs.md` | `qa-03` |
| `<KEY>/evidencias/` (`CT-nn.html/.pdf`, `index.html`, `resumo.json`) | `qa-04` |
| `<KEY>/bugs/BUG-CT-nn.md` | `qa-04` |
| `<KEY>/04-publicacao.json`, `04-junit-filtrado.xml` | `qa-05` (publicar) |

## Xray: credenciais

Variáveis de ambiente têm prioridade. Se ausentes, `_xray.mjs` lê `config/<TEST_ENV>-secrets.json` (depois `config/hml-secrets.json` e `config/secrets.json`):

```json
{ "XRAY_CLIENT_ID": "…", "XRAY_CLIENT_SECRET": "…", "JIRA_PROJECT_KEY": "CONSIG", "JIRA_BASE_URL": "https://<tenant>.atlassian.net" }
```

ou

```json
{ "xray": { "clientId": "…", "clientSecret": "…" }, "jira": { "baseUrl": "…" } }
```

O `config/*-secrets.json` fica no `.gitignore`. O `<TEST_ENV>` do nome do arquivo deve coincidir com o `-Ambiente` usado na instalação (padrão `hml`). Sem `JIRA_PROJECT_KEY`, o projeto é o prefixo da chave (`CONSIG-123` → `CONSIG`). Os valores nunca são impressos.

> Os scripts do Xray ainda não foram validados contra um Xray real. Na primeira vez use `--dry-run` e depois `--so CT-01` para criar um único Test e conferir no Jira.

## Solução de problemas

| Sintoma | Causa provável |
|---|---|
| `Nenhuma skill encontrada` | O script não achou `skills/` nem um ZIP ao lado dele; coloque o ZIP junto ou use `-Pacote`. |
| `XRAY_CLIENT_ID/SECRET não encontrados` | O template em `config/<ambiente>-secrets.json` ainda está vazio, ou `TEST_ENV` difere do ambiente do arquivo. |
| `não está dentro de um repositório Git` | `-Repositorio` aponta para fora de um repo; informe a pasta correta. |
| `A execução de scripts foi desabilitada` | Use `powershell -ExecutionPolicy Bypass -File .\install.ps1 …` ou `Unblock-File`. |
| Skills não aparecem no Copilot | Confirme `.github/skills/<skill>/SKILL.md`, o suporte a Agent Skills no VS Code e recarregue a janela. |
| `qa-01` não lê o Jira | MCP Atlassian não autenticado: abra `.vscode/mcp.json`, inicie o servidor e faça login. |
| `evidencias-gerar` sem PDF | Chromium do Playwright não instalado no repo (`npx playwright install chromium`) ou use `--sem-pdf`. |
| `Nenhum teste com "<KEY>"` | Os specs não têm a chave no título; gere-os com `qa-03`. |
| Resultado "mais antigo que o spec" | Rode os testes de novo antes de `qa-04`. |
| Repositório não usa Playwright | `qa-00` registra isso no perfil; `qa-04`/`qa-05` ficam limitados (os scripts leem o formato do Playwright). |
