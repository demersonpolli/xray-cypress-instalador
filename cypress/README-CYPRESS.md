# Fluxo QA Cypress — Copilot + Jira/Xray

Pacote Cypress equivalente ao fluxo `coe-playright-skills`: seis Agent Skills para mapear um repositório, analisar história, gerar cenários, criar specs Cypress, revisar execução e integrar com Xray Cloud.

## Arquivos para distribuição

- `coe-cypress-skill.zip` — pacote completo com skills, scripts, README e instalador.
- `coe-cypress-skill/install.ps1` — instalador; mantenha-o ao lado do ZIP para instalação direta.
- `coe-cypress-skill/README.md` — documentação incluída no pacote.

## Requisitos

- Windows PowerShell 5.1+ e Git.
- VS Code com GitHub Copilot Chat em modo Agent e Agent Skills habilitadas.
- Node.js 18+ para scripts de diagnóstico, evidências e Xray.
- Cypress configurado no repositório de destino.
- Reporter que gere JUnit XML para publicar execução Cypress no Xray. O instalador apenas avisa se Cypress estiver ausente; não instala nem altera Cypress, reporters ou dependências.
- MCP Atlassian para consulta/criação no Jira e credenciais Xray Cloud se usar a integração Xray.

## Instalação pelo ZIP

Extraia `install.ps1` do ZIP ou coloque o ZIP e o instalador na mesma pasta. Em PowerShell:

```powershell
Get-ChildItem . | Unblock-File  # somente se o Windows marcou os arquivos como baixados
.\install.ps1 -Repositorio C:\caminho\do\repositorio
```

Se a política de execução bloquear:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Repositorio C:\caminho\do\repositorio
```

O instalador procura `coe-cypress-skill*.zip` mais recente ao lado dele. Para informar outro pacote, use `-Pacote C:\caminho\coe-cypress-skill.zip`. Também é possível extrair o ZIP e executar o instalador da pasta do pacote, onde `skills/` fica ao lado.

Na primeira instalação, o script pergunta o caminho de um JSON de secrets Xray. Pressione Enter para criar um template em `config/hml-secrets.json`. Esse arquivo nunca deve ser commitado. Para usar outro ambiente, passe `-Ambiente <nome>`.

## Parâmetros do instalador

| Parâmetro | Efeito |
|---|---|
| `-Repositorio` | Repo Git de destino; aceita caminho da raiz ou subpasta. |
| `-Pacote` | ZIP ou pasta `skills/` alternativa. |
| `-SecretsArquivo` | JSON de secrets Xray a copiar para `config/<Ambiente>-secrets.json`. |
| `-Ambiente` | Ambiente do arquivo de secrets; padrão `hml`. |
| `-SemSecrets` | Não pergunta nem altera arquivo de secrets. |
| `-NaoPerguntar` | Sem prompt; cria template se secrets não existirem. |
| `-Forcar` | Substitui skills já instaladas e secrets existentes. Combine com `-SemSecrets` para preservar secrets. |
| `-SemMcp` | Não cria/mescla `.vscode/mcp.json`. |
| `-SemGitignore` | Não atualiza `.gitignore`. |
| `-WhatIf` | Simula as alterações. |

O instalador copia as seis skills para `.github/skills/qa-cypress-*` (padrão) ou `.claude/skills/` com `-Destino claude`, acrescenta `qa/target/`, `.env` e `config/*-secrets.json` ao `.gitignore`, cria ou mescla o servidor Atlassian no MCP e prepara secrets. JSONC com comentários não é reescrito; nesse caso, acrescente o MCP manualmente.

## Fluxo

1. `/qa-cypress-00-mapear-repositorio` cria o perfil de convenções Cypress.
2. `/qa-cypress-01-analisar-historia` lê Jira e grava `qa/target/<KEY>/00-historia.md`.
3. `/qa-cypress-02-gerar-cenarios` cria CTs aprováveis em `01-cenarios.md`.
4. Opcional: `/qa-cypress-05-xray` cria Tests Cucumber e `02-xray-ids.json`.
5. `/qa-cypress-03-gerar-spec` cria specs Cypress e `03-specs-cypress.md`.
6. Execute Cypress conforme o script de `package.json` e gere JUnit no reporter do projeto.
7. `/qa-cypress-04-revisar-execucao` cria HTML por CT e classifica falhas com base nos resultados atuais.
8. `/qa-cypress-05-xray` publica JUnit e anexa evidências HTML após `--dry-run` e confirmação.

Os scripts de Xray não foram validados contra um tenant real. Comece sempre com `--dry-run`; nada é enviado sem confirmação interativa.

## Credenciais Xray

Variáveis de ambiente têm prioridade. Senão, os scripts leem `config/<TEST_ENV>-secrets.json`, `config/hml-secrets.json` ou `config/secrets.json`:

```json
{
  "XRAY_CLIENT_ID": "",
  "XRAY_CLIENT_SECRET": "",
  "JIRA_PROJECT_KEY": "",
  "JIRA_BASE_URL": ""
}
```

Sem `JIRA_PROJECT_KEY`, o projeto é inferido do prefixo da chave. Não cole credenciais no chat nem as inclua em código, diagnósticos ou screenshots.

## Artefatos de execução

`qa/target/` é área de trabalho e deve ficar ignorada pelo Git. A etapa de evidências espera JUnit XML (padrão `reports/junit-results.xml`) e screenshots no diretório Cypress (padrão `cypress/screenshots`). Use `--junit`, `--screenshots` e `--saida` para caminhos diferentes. Evidências geradas são HTML, não PDF.

Revise screenshots e HTML antes de compartilhar ou publicar: mascaramento de texto não remove dados sensíveis visíveis dentro de imagens. A publicação no Xray também requer que os títulos de testes incluam `<KEY>` e `CT-nn` e que exista `02-xray-ids.json` para anexar HTML aos Test Runs.