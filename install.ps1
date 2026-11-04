<#
.SYNOPSIS
    Instala as skills de QA (qa-00 ... qa-05) em um repositório Git.

.DESCRIPTION
    - Obtém as skills de uma pasta 'skills' ao lado do script OU de um ZIP (-Pacote, ou
      coe-playright-skills*.zip ao lado do script).
    - Localiza a raiz do repositório Git informado (ou do diretório atual).
    - Copia as skills para .github/skills (ou .claude/skills).
    - Garante no .gitignore: qa/target/, config/*-secrets.json e .env.
    - Cria ou mescla .vscode/mcp.json com o servidor MCP da Atlassian.
    - Pergunta por um arquivo de secrets (Xray/Jira); em branco, cria um template em
      config/<ambiente>-secrets.json.
    - Confere pré-requisitos (Node 18+, Playwright, reporters json/junit) e só avisa.
    Não faz commit e não altera código de teste.

.PARAMETER Repositorio
    Caminho do repositório (ou de qualquer subpasta dele). Padrão: diretório atual.

.PARAMETER Pacote
    Caminho do ZIP com as skills. Se omitido, usa a pasta 'skills' ao lado do script ou o
    coe-playright-skills*.zip mais recente ao lado do script.

.PARAMETER Destino
    github = .github/skills (padrão) | claude = .claude/skills

.PARAMETER SecretsArquivo
    Arquivo de secrets existente a ser copiado para config/<Ambiente>-secrets.json.
    Se omitido, o script pergunta (ENTER em branco = criar template).

.PARAMETER Ambiente
    Nome do ambiente no arquivo de secrets (config/<Ambiente>-secrets.json). Padrão: hml.

.PARAMETER SemSecrets
    Não trata o arquivo de secrets.

.PARAMETER NaoPerguntar
    Não faz perguntas interativas (sem -SecretsArquivo, cria o template).

.PARAMETER Forcar
    Sobrescreve skills já instaladas e o arquivo de secrets existente.

.PARAMETER SemMcp
    Não mexe em .vscode/mcp.json.

.PARAMETER SemGitignore
    Não mexe no .gitignore.

.EXAMPLE
    .\install.ps1 -Repositorio C:\repos\novoconsig-e2e

.EXAMPLE
    .\install.ps1 -Repositorio . -Pacote C:\Downloads\coe-playright-skills.zip -SecretsArquivo C:\segredos\xray.json

.EXAMPLE
    .\install.ps1 -Repositorio . -Forcar -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$Repositorio = (Get-Location).Path,
    [string]$Pacote,
    [ValidateSet('github', 'claude')][string]$Destino = 'github',
    [string]$SecretsArquivo,
    [ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Ambiente = 'hml',
    [switch]$SemSecrets,
    [switch]$NaoPerguntar,
    [switch]$Forcar,
    [switch]$SemMcp,
    [switch]$SemGitignore
)

$ErrorActionPreference = 'Stop'
$utf8SemBom = New-Object System.Text.UTF8Encoding($false)
$Ambiente = $Ambiente.ToLower()
$extraido = $null

function Info($m)  { Write-Host "  $m" }
function Ok($m)    { Write-Host "  [ok] $m" -ForegroundColor Green }
function Aviso($m) { Write-Host "  [!]  $m" -ForegroundColor Yellow }
function Passo($m) { Write-Host "`n$m" -ForegroundColor Cyan }

try {
    # ---- 1. Repositório Git --------------------------------------------------
    Passo '1/7  Repositório Git'
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw 'git não encontrado no PATH.' }
    if (-not (Test-Path -LiteralPath $Repositorio -PathType Container)) { throw "Pasta não encontrada: $Repositorio" }

    $ErrorActionPreference = 'Continue'
    $topo = & git -C $Repositorio rev-parse --show-toplevel 2>$null
    $gitOk = ($LASTEXITCODE -eq 0)
    $ErrorActionPreference = 'Stop'
    if (-not $gitOk -or -not $topo) {
        throw "'$Repositorio' não está dentro de um repositório Git. Entre na pasta do repositório ou informe -Repositorio (o script não executa 'git init')."
    }
    $raiz = [System.IO.Path]::GetFullPath(($topo | Select-Object -First 1))
    Ok "Raiz do repositório: $raiz"

    # ---- 2. Origem das skills ------------------------------------------------
    Passo '2/7  Pacote de skills'
    $zip = $null
    if ($Pacote) {
        if (-not (Test-Path -LiteralPath $Pacote -PathType Leaf)) { throw "Pacote não encontrado: $Pacote" }
        $zip = (Resolve-Path -LiteralPath $Pacote).Path
    } elseif (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'skills'))) {
        $zipLocal = Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'coe-playright-skills*.zip' -File -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($zipLocal) { $zip = $zipLocal.FullName }
    }

    if ($zip) {
        $extraido = Join-Path ([System.IO.Path]::GetTempPath()) ('qa-skills-' + [guid]::NewGuid().ToString('N'))
        Expand-Archive -LiteralPath $zip -DestinationPath $extraido -Force -WhatIf:$false
        $achado = Get-ChildItem -LiteralPath $extraido -Recurse -Filter 'SKILL.md' -File | Select-Object -First 1
        if (-not $achado) { throw "O ZIP '$zip' não contém nenhuma skill (SKILL.md)." }
        $origem = Split-Path (Split-Path $achado.FullName)
        Ok "Usando o ZIP: $zip"
    } else {
        $origem = Join-Path $PSScriptRoot 'skills'
    }

    $skills = @()
    if (Test-Path -LiteralPath $origem) {
        $skills = @(Get-ChildItem -LiteralPath $origem -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'SKILL.md') })
    }
    if ($skills.Count -eq 0) {
        throw "Nenhuma skill encontrada. Coloque o ZIP (coe-playright-skills*.zip) ao lado do script, informe -Pacote <zip>, ou execute o script a partir da pasta extraída."
    }
    Ok ("{0} skills: {1}" -f $skills.Count, (($skills | ForEach-Object { $_.Name }) -join ', '))

    # ---- 3. Pré-requisitos (somente aviso) ----------------------------------
    Passo '3/7  Pré-requisitos'
    $node = Get-Command node -ErrorAction SilentlyContinue
    if (-not $node) {
        Aviso 'Node.js não encontrado. As skills qa-00, qa-04 e qa-05 usam scripts Node 18+.'
    } else {
        $v = (& node --version) -replace '^v', ''
        if ([int]($v.Split('.')[0]) -lt 18) { Aviso "Node $v encontrado; é necessário 18 ou superior." } else { Ok "Node $v" }
    }

    $pkgPath = Join-Path $raiz 'package.json'
    $temPlaywright = $false
    if (Test-Path -LiteralPath $pkgPath) {
        $temPlaywright = (Get-Content -LiteralPath $pkgPath -Raw) -match '"(@playwright/test|playwright)"'
    }
    if ($temPlaywright) { Ok 'Playwright encontrado no package.json' }
    else { Aviso 'Playwright não encontrado no package.json. Os scripts de evidência/Xray (qa-04, qa-05) pressupõem Playwright.' }

    $cfg = Get-ChildItem -LiteralPath $raiz -Filter 'playwright.config.*' -File -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cfg) {
        $cfgTexto = Get-Content -LiteralPath $cfg.FullName -Raw
        $temJson = $cfgTexto -match "['""]json['""]"
        $temJunit = $cfgTexto -match "['""]junit['""]"
        if (-not $temJson)  { Aviso "$($cfg.Name): reporter 'json' ausente (necessário para evidências)." }
        if (-not $temJunit) { Aviso "$($cfg.Name): reporter 'junit' ausente (necessário para publicar no Xray)." }
        if ($temJson -and $temJunit) { Ok 'Reporters json e junit configurados' }
        else { Info 'A skill qa-00-mapear-repositorio detalha o que ajustar; este script não altera o config.' }
    }

    # ---- 4. Copiar skills ----------------------------------------------------
    Passo "4/7  Copiando skills para .$Destino/skills"
    $pastaSkills = Join-Path $raiz ".$Destino\skills"
    if (-not (Test-Path -LiteralPath $pastaSkills)) {
        if ($PSCmdlet.ShouldProcess($pastaSkills, 'Criar pasta')) { New-Item -ItemType Directory -Path $pastaSkills -Force | Out-Null }
    }
    $instaladas = 0; $puladas = @()
    foreach ($s in $skills) {
        $alvo = Join-Path $pastaSkills $s.Name
        if (Test-Path -LiteralPath $alvo) {
            if (-not $Forcar) { $puladas += $s.Name; continue }
            if ($PSCmdlet.ShouldProcess($alvo, 'Remover versão anterior')) { Remove-Item -LiteralPath $alvo -Recurse -Force }
        }
        if ($PSCmdlet.ShouldProcess($alvo, 'Copiar skill')) {
            Copy-Item -LiteralPath $s.FullName -Destination $alvo -Recurse
            $instaladas++
        }
    }
    if ($instaladas) { Ok "$instaladas skill(s) copiada(s)" }
    if ($puladas.Count) { Aviso ("Já existem e foram mantidas (use -Forcar para sobrescrever): " + ($puladas -join ', ')) }

    # ---- 5. .gitignore -------------------------------------------------------
    Passo '5/7  .gitignore'
    if ($SemGitignore) { Info 'Ignorado (-SemGitignore).' }
    else {
        $gi = Join-Path $raiz '.gitignore'
        $linhas = @(); $texto = ''
        if (Test-Path -LiteralPath $gi) {
            $texto = [System.IO.File]::ReadAllText($gi)
            $linhas = $texto -split "`r?`n" | ForEach-Object { $_.Trim().TrimStart('/').TrimEnd('/') }
        }
        $desejadas = @(
            @{ Linha = 'qa/target/';            Chave = 'qa/target' },
            @{ Linha = 'config/*-secrets.json'; Chave = 'config/*-secrets.json' },
            @{ Linha = '.env';                  Chave = '.env' }
        )
        $faltam = @($desejadas | Where-Object { $linhas -notcontains $_.Chave })
        if ($faltam.Count -eq 0) { Ok 'Entradas já presentes' }
        else {
            $nl = [Environment]::NewLine
            $bloco = ''
            if ($texto.Length -gt 0 -and -not $texto.EndsWith("`n")) { $bloco += $nl }
            $bloco += '# QA skills (stories, evidence and secrets are not versioned)' + $nl
            foreach ($f in $faltam) { $bloco += $f.Linha + $nl }
            if ($PSCmdlet.ShouldProcess($gi, 'Acrescentar entradas')) {
                [System.IO.File]::AppendAllText($gi, $bloco, $utf8SemBom)
                Ok ('Acrescentado: ' + (($faltam | ForEach-Object { $_.Linha }) -join ', '))
            }
        }
    }

    # ---- 6. MCP Atlassian ----------------------------------------------------
    Passo '6/7  MCP Atlassian (.vscode/mcp.json)'
    $snippet = '{ "servers": { "atlassian": { "type": "http", "url": "https://mcp.atlassian.com/v1/mcp" } } }'
    if ($SemMcp) { Info 'Ignorado (-SemMcp).' }
    else {
        $mcp = Join-Path $raiz '.vscode\mcp.json'
        $servidor = [pscustomobject]@{ type = 'http'; url = 'https://mcp.atlassian.com/v1/mcp' }
        if (-not (Test-Path -LiteralPath $mcp)) {
            $obj = [pscustomobject]@{ servers = [pscustomobject]@{ atlassian = $servidor } }
            if ($PSCmdlet.ShouldProcess($mcp, 'Criar')) {
                New-Item -ItemType Directory -Path (Split-Path $mcp) -Force | Out-Null
                [System.IO.File]::WriteAllText($mcp, ($obj | ConvertTo-Json -Depth 10), $utf8SemBom)
                Ok 'Criado .vscode/mcp.json com o servidor atlassian'
            }
        } else {
            $json = $null
            try { $json = Get-Content -LiteralPath $mcp -Raw | ConvertFrom-Json } catch { }
            if ($null -eq $json) {
                Aviso ".vscode/mcp.json existe mas não é JSON puro (comentários?). Acrescente manualmente: $snippet"
            } else {
                if (-not ($json.PSObject.Properties.Name -contains 'servers')) {
                    $json | Add-Member -NotePropertyName servers -NotePropertyValue ([pscustomobject]@{})
                }
                $jaTem = $json.servers.PSObject.Properties | Where-Object { $_.Name -match 'atlassian' -or ($_.Value.url -match 'mcp\.atlassian\.com') }
                if ($jaTem) { Ok 'Servidor Atlassian já configurado' }
                elseif ($PSCmdlet.ShouldProcess($mcp, 'Acrescentar servidor atlassian')) {
                    $json.servers | Add-Member -NotePropertyName atlassian -NotePropertyValue $servidor
                    [System.IO.File]::WriteAllText($mcp, ($json | ConvertTo-Json -Depth 10), $utf8SemBom)
                    Ok 'Servidor atlassian acrescentado a .vscode/mcp.json (o arquivo foi reformatado; revise com git diff)'
                }
            }
        }
    }

    # ---- 7. Arquivo de secrets (Xray/Jira) -----------------------------------
    Passo "7/7  Arquivo de secrets (config/$Ambiente-secrets.json)"
    $secretsDestino = Join-Path $raiz "config\$Ambiente-secrets.json"
    $secretsRel = "config/$Ambiente-secrets.json"
    $secretsCriado = $false
    if ($SemSecrets) { Info 'Ignorado (-SemSecrets).' }
    elseif ((Test-Path -LiteralPath $secretsDestino) -and -not $Forcar) {
        Ok "$secretsRel já existe e foi mantido (use -Forcar para substituir)."
    } else {
        $fonte = $SecretsArquivo
        if (-not $fonte -and -not $NaoPerguntar -and -not $WhatIfPreference) {
            Info 'O Xray (skill qa-05) precisa de XRAY_CLIENT_ID e XRAY_CLIENT_SECRET.'
            $fonte = Read-Host "  Caminho de um arquivo de secrets existente (ENTER = criar template vazio)"
        }
        if ($fonte) { $fonte = $fonte.Trim().Trim('"').Trim("'") }

        $conteudo = $null
        if ($fonte) {
            if (-not (Test-Path -LiteralPath $fonte -PathType Leaf)) {
                Aviso "Arquivo não encontrado: $fonte. Será criado o template."
            } else {
                $bruto = [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $fonte).Path)
                try { $null = $bruto | ConvertFrom-Json; $conteudo = $bruto }
                catch { Aviso "'$fonte' não é um JSON válido. Será criado o template." }
                if ($conteudo -and $conteudo -notmatch 'client[_-]?id') {
                    Aviso 'O arquivo informado não parece conter o client id do Xray (XRAY_CLIENT_ID / clientId). Confira o conteúdo.'
                }
            }
        }
        $usouTemplate = (-not $conteudo)
        if ($usouTemplate) {
            $conteudo = @'
{
  "XRAY_CLIENT_ID": "",
  "XRAY_CLIENT_SECRET": "",
  "JIRA_PROJECT_KEY": "",
  "JIRA_BASE_URL": ""
}
'@
        }
        if ($PSCmdlet.ShouldProcess($secretsDestino, $(if ($usouTemplate) { 'Criar template de secrets' } else { 'Copiar secrets' }))) {
            New-Item -ItemType Directory -Path (Split-Path $secretsDestino) -Force | Out-Null
            [System.IO.File]::WriteAllText($secretsDestino, $conteudo, $utf8SemBom)
            $secretsCriado = $true
            if ($usouTemplate) { Ok "Template criado em $secretsRel. Preencha os valores antes de usar a skill qa-05." }
            else { Ok "Secrets copiados para $secretsRel" }

            $ErrorActionPreference = 'Continue'
            & git -C $raiz check-ignore -q -- $secretsRel 2>$null
            $ignorado = ($LASTEXITCODE -eq 0)
            $ErrorActionPreference = 'Stop'
            if ($ignorado) { Ok "$secretsRel está no .gitignore (não será versionado)" }
            else { Aviso "$secretsRel NÃO está ignorado pelo Git. Não faça commit dele; adicione 'config/*-secrets.json' ao .gitignore." }
        }
    }

    # ---- Resumo --------------------------------------------------------------
    Write-Host "`nInstalação concluída em: $raiz" -ForegroundColor Green
    $passoSecrets = if ($secretsCriado) { "  5. Preencha config/$Ambiente-secrets.json (ou defina XRAY_CLIENT_ID / XRAY_CLIENT_SECRET) para usar o Xray (qa-05)." }
                    else { '  5. Para o Xray (qa-05), garanta config/<ambiente>-secrets.json ou defina XRAY_CLIENT_ID / XRAY_CLIENT_SECRET.' }
    Write-Host @"

Próximos passos
  1. Revise as mudanças:           git -C "$raiz" status
  2. Abra o repositório no VS Code (Copilot Chat em modo Agent).
  3. Peça:  "mapear o repositório"  -> skill qa-00-mapear-repositorio
  4. Na primeira chamada ao MCP Atlassian, o VS Code abre o navegador para login.
$passoSecrets
Nada foi commitado.
"@
}
finally {
    if ($extraido -and (Test-Path -LiteralPath $extraido)) {
        Remove-Item -LiteralPath $extraido -Recurse -Force -WhatIf:$false -ErrorAction SilentlyContinue
    }
}
