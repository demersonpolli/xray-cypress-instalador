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
function Info($m) { Write-Host "  $m" }
function Aviso($m) { Write-Host "  [!] $m" -ForegroundColor Yellow }

try {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw 'git was not found in PATH.' }
    if (-not (Test-Path -LiteralPath $Repositorio -PathType Container)) { throw "Folder not found: $Repositorio" }
    $topo = & git -C $Repositorio rev-parse --show-toplevel 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $topo) { throw "'$Repositorio' is not inside a Git repository." }
    $raiz = [System.IO.Path]::GetFullPath(($topo | Select-Object -First 1))

    $zip = $null
    if ($Pacote) {
        if (Test-Path -LiteralPath $Pacote -PathType Container) { $origem = (Resolve-Path -LiteralPath $Pacote).Path }
        elseif (Test-Path -LiteralPath $Pacote -PathType Leaf) { $zip = (Resolve-Path -LiteralPath $Pacote).Path }
        else { throw "Package not found: $Pacote" }
    } elseif (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'skills')) {
        $origem = Join-Path $PSScriptRoot 'skills'
    } else {
        $arquivoZip = Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'coe-cypress-skill*.zip' -File -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($arquivoZip) { $zip = $arquivoZip.FullName }
    }
    if ($zip) {
        $extraido = Join-Path ([System.IO.Path]::GetTempPath()) ('qa-cypress-' + [guid]::NewGuid().ToString('N'))
        Expand-Archive -LiteralPath $zip -DestinationPath $extraido -Force
        $skillFile = Get-ChildItem -LiteralPath $extraido -Recurse -Filter 'SKILL.md' -File | Select-Object -First 1
        if (-not $skillFile) { throw "ZIP '$zip' does not contain SKILL.md." }
        $origem = Split-Path (Split-Path $skillFile.FullName)
    }
    $skills = @(Get-ChildItem -LiteralPath $origem -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'SKILL.md') })
    if (-not $skills.Count) { throw "Nenhuma skill encontrada. Informe o ZIP com -Pacote ou use a pasta skills/ ao lado do instalador." }

    if (-not (Get-Command node -ErrorAction SilentlyContinue)) { Aviso 'Node.js not found; diagnostic, evidence, and Xray scripts require Node 18+.' }
    else {
        $nodeVersion = (& node --version) -replace '^v', ''
        if ([int]($nodeVersion.Split('.')[0]) -lt 18) { Aviso "Node $nodeVersion found; version 18 or newer is required." }
        else { Info "Node $nodeVersion" }
    }
    $packageJson = Join-Path $raiz 'package.json'
    if (Test-Path -LiteralPath $packageJson) {
        $packageText = [System.IO.File]::ReadAllText($packageJson)
        if ($packageText -match '"cypress"\s*:') { Info 'Cypress encontrado no package.json.' }
        else { Aviso 'Cypress not found in package.json; Cypress specs cannot run in this repository yet.' }
    } else { Aviso 'package.json not found; confirm manually that the target repository uses Cypress.' }

    $destinoSkills = Join-Path $raiz ".$Destino\skills"
    if (-not (Test-Path -LiteralPath $destinoSkills) -and $PSCmdlet.ShouldProcess($destinoSkills, 'Criar pasta de skills')) {
        New-Item -ItemType Directory -Path $destinoSkills -Force | Out-Null
    }
    foreach ($skill in $skills) {
        $alvo = Join-Path $destinoSkills $skill.Name
        if (Test-Path -LiteralPath $alvo) {
            if (-not $Forcar) { Info "Kept (already exists): $($skill.Name)"; continue }
            if ($PSCmdlet.ShouldProcess($alvo, 'Remove previous version')) { Remove-Item -LiteralPath $alvo -Recurse -Force }
        }
        if ($PSCmdlet.ShouldProcess($alvo, 'Instalar skill Cypress')) {
            Copy-Item -LiteralPath $skill.FullName -Destination $alvo -Recurse
            Info "Instalada: $($skill.Name)"
        }
    }

    if (-not $SemGitignore) {
        $gitignore = Join-Path $raiz '.gitignore'
        $texto = if (Test-Path -LiteralPath $gitignore) { [System.IO.File]::ReadAllText($gitignore) } else { '' }
        $linhas = $texto -split "`r?`n" | ForEach-Object { $_.Trim().TrimStart('/').TrimEnd('/') }
        $desejadas = @(@{ Linha = 'qa/target/'; Chave = 'qa/target' }, @{ Linha = 'config/*-secrets.json'; Chave = 'config/*-secrets.json' }, @{ Linha = '.env'; Chave = '.env' })
        $faltam = @($desejadas | Where-Object { $linhas -notcontains $_.Chave })
        if ($faltam.Count -and $PSCmdlet.ShouldProcess($gitignore, 'Add ignore rules')) {
            $prefix = if ($texto.Length -and -not $texto.EndsWith("`n")) { [Environment]::NewLine } else { '' }
            $bloco = $prefix + '# Cypress QA skills' + [Environment]::NewLine + (($faltam | ForEach-Object { $_.Linha }) -join [Environment]::NewLine) + [Environment]::NewLine
            [System.IO.File]::AppendAllText($gitignore, $bloco, $utf8SemBom)
        }
    }

    if (-not $SemMcp) {
        $mcpPath = Join-Path $raiz '.vscode\mcp.json'
        if (-not (Test-Path -LiteralPath $mcpPath)) {
            $mcp = [pscustomobject]@{ servers = [pscustomobject]@{ atlassian = [pscustomobject]@{ type = 'http'; url = 'https://mcp.atlassian.com/v1/mcp' } } }
            if ($PSCmdlet.ShouldProcess($mcpPath, 'Criar MCP Atlassian')) {
                New-Item -ItemType Directory -Path (Split-Path $mcpPath) -Force | Out-Null
                [System.IO.File]::WriteAllText($mcpPath, ($mcp | ConvertTo-Json -Depth 10), $utf8SemBom)
            }
        } else {
            try {
                $json = Get-Content -LiteralPath $mcpPath -Raw | ConvertFrom-Json
                if (-not ($json.PSObject.Properties.Name -contains 'servers')) { $json | Add-Member -NotePropertyName servers -NotePropertyValue ([pscustomobject]@{}) }
                $jaTem = $json.servers.PSObject.Properties | Where-Object { $_.Name -match 'atlassian' -or $_.Value.url -match 'mcp\.atlassian\.com' }
                if (-not $jaTem -and $PSCmdlet.ShouldProcess($mcpPath, 'Acrescentar MCP Atlassian')) {
                    $json.servers | Add-Member -NotePropertyName atlassian -NotePropertyValue ([pscustomobject]@{ type = 'http'; url = 'https://mcp.atlassian.com/v1/mcp' })
                    [System.IO.File]::WriteAllText($mcpPath, ($json | ConvertTo-Json -Depth 20), $utf8SemBom)
                }
            } catch { Aviso 'mcp.json contains comments or invalid JSON; add the Atlassian server manually.' }
        }
    }

    $secretsDestino = Join-Path $raiz "config\$Ambiente-secrets.json"
    $secretsRel = "config/$Ambiente-secrets.json"
    if (-not $SemSecrets -and -not ((Test-Path -LiteralPath $secretsDestino) -and -not $Forcar)) {
        $fonte = $SecretsArquivo
        if (-not $fonte -and -not $NaoPerguntar -and -not $WhatIfPreference) {
            Info 'O Xray Cloud requer XRAY_CLIENT_ID e XRAY_CLIENT_SECRET.'
            $fonte = Read-Host 'Caminho do arquivo JSON de secrets (ENTER cria um template vazio)'
        }
        if ($fonte) { $fonte = $fonte.Trim().Trim('"').Trim("'") }
        $conteudo = $null
        if ($fonte -and (Test-Path -LiteralPath $fonte -PathType Leaf)) {
            $bruto = [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $fonte).Path)
            try { $null = $bruto | ConvertFrom-Json; $conteudo = $bruto }
            catch { Aviso 'The selected file is not valid JSON; a template will be created.' }
            if ($conteudo -and $conteudo -notmatch 'client[_-]?id') { Aviso 'Confirm that the file contains Xray credentials.' }
        } elseif ($fonte) { Aviso "File not found: $fonte. A template will be created." }
        $template = -not $conteudo
        if ($template) {
            $conteudo = @'
{
  "XRAY_CLIENT_ID": "",
  "XRAY_CLIENT_SECRET": "",
  "JIRA_PROJECT_KEY": "",
  "JIRA_BASE_URL": ""
}
'@
        }
        if ($PSCmdlet.ShouldProcess($secretsDestino, $(if ($template) { 'Criar template de secrets' } else { 'Copiar secrets' }))) {
            New-Item -ItemType Directory -Path (Split-Path $secretsDestino) -Force | Out-Null
            [System.IO.File]::WriteAllText($secretsDestino, $conteudo, $utf8SemBom)
            if ($template) { Info "Template criado em $secretsRel; preencha-o antes de usar Xray." } else { Info "Secrets copiados para $secretsRel." }
            & git -C $raiz check-ignore -q -- $secretsRel 2>$null
            if ($LASTEXITCODE -eq 0) { Info "$secretsRel is ignored by Git." }
            else { Aviso "$secretsRel is NOT ignored by Git. Do not commit it; add config/*-secrets.json to .gitignore." }
        }
    } elseif ($SemSecrets) { Info 'Secrets ignorados (-SemSecrets).' }
    else { Info "$secretsRel already exists and was kept (use -Forcar to replace)." }

    Write-Host "`nCypress installation completed in: $raiz" -ForegroundColor Green
    Write-Host "Review changes with git -C `"$raiz`" status. Nothing was committed."
}
finally {
    if ($extraido -and (Test-Path -LiteralPath $extraido)) { Remove-Item -LiteralPath $extraido -Recurse -Force -ErrorAction SilentlyContinue }
}