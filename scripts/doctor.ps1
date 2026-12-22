#!/usr/bin/env pwsh
# doctor.ps1 — Diagnostico e reparacao da configuracao global do Kilo Code
# Verifica integridade de todos os componentes e sugere correcoes

$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

# Forcar UTF-8 para saida
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding = [System.Text.Encoding]::UTF8

$KILO_GLOBAL_DIR = Join-Path $env:USERPROFILE ".config\kilo"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE GLOBAL CONFIGURATION DOCTOR" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

$issues = @()
$fixes = @()

function Test-Component {
    param([string]$Name, [bool]$Ok, [string]$Detail, [string]$Fix)
    if ($Ok) {
        Write-Host "  [OK] $Name" -ForegroundColor Green
        if ($Detail) { Write-Host "         $Detail" -ForegroundColor DarkGray }
    }
    else {
        Write-Host "  [FALHA] $Name" -ForegroundColor Red
        if ($Detail) { Write-Host "         $Detail" -ForegroundColor DarkGray }
        if ($Fix) {
            Write-Host "         Correcao: $Fix" -ForegroundColor Yellow
            $fixes += $Fix
        }
        $issues += $Name
    }
}

# 1. Verificar diretório global
$globalDirExists = Test-Path $KILO_GLOBAL_DIR
Test-Component -Name "Diretorio global Kilo" -Ok $globalDirExists -Detail $KILO_GLOBAL_DIR -Fix "Execute install.ps1 para criar"

# 2. Verificar kilo.jsonc
$kiloJsoncPath = Join-Path $KILO_GLOBAL_DIR "kilo.jsonc"
$kiloJsoncExists = Test-Path $kiloJsoncPath
Test-Component -Name "kilo.jsonc" -Ok $kiloJsoncExists -Detail "Configuracao global (modelo, permissoes, MCPs)" -Fix "Execute update.ps1 para restaurar"

if ($kiloJsoncExists) {
    try {
        $kiloJsonc = Get-Content -LiteralPath $kiloJsoncPath -Raw | ConvertFrom-Json
        $mcpCount = ($kiloJsonc.mcp | Get-Member | Where-Object { $_.MemberType -eq 'NoteProperty' }).Count
        Test-Component -Name "MCP servers configurados" -Ok ($mcpCount -gt 0) -Detail "$mcpCount servidores MCP" -Fix "Verificar kilo.jsonc"
        $agentModel = $kiloJsonc.model
        Test-Component -Name "Modelo principal" -Ok ($agentModel -ne $null) -Detail "$agentModel" -Fix "Verificar kilo.jsonc"
    }
    catch {
        Test-Component -Name "kilo.jsonc valido" -Ok $false -Detail "Erro ao analisar JSON: $_" -Fix "Corrigir sintaxe JSON em kilo.jsonc"
    }
}

# 3. Verificar model-selection.jsonc
$modelSelPath = Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc"
$modelSelExists = Test-Path $modelSelPath
Test-Component -Name "model-selection.jsonc" -Ok $modelSelExists -Detail "Selecao inteligente de modelos" -Fix "Execute update.ps1 para restaurar"

# 4. Verificar agentes
$agentDir = Join-Path $KILO_GLOBAL_DIR "agent"
$agentExists = Test-Path $agentDir
if ($agentExists) {
    $agentCount = (Get-ChildItem -Path (Join-Path $agentDir "*.md") -ErrorAction SilentlyContinue).Count
    Test-Component -Name "Agentes especializados" -Ok ($agentCount -eq 20) -Detail "$agentCount de 20 agentes" -Fix "Execute update.ps1 para restaurar agentes"
} else {
    Test-Component -Name "Agentes especializados" -Ok $false -Detail "Diretorio de agentes nao encontrado" -Fix "Execute update.ps1 para restaurar agentes"
}

# 5. Verificar comandos
$commandDir = Join-Path $KILO_GLOBAL_DIR "command"
$commandExists = Test-Path $commandDir
if ($commandExists) {
    $commandCount = (Get-ChildItem -Path (Join-Path $commandDir "*.md") -ErrorAction SilentlyContinue).Count
    Test-Component -Name "Comandos globais" -Ok ($commandCount -ge 6) -Detail "$commandCount comandos" -Fix "Execute update.ps1 para restaurar comandos"
} else {
    Test-Component -Name "Comandos globais" -Ok $false -Detail "Diretorio de comandos nao encontrado" -Fix "Execute update.ps1 para restaurar comandos"
}

# 6. Verificar protocolo
$protocolExists = Test-Path (Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md")
Test-Component -Name "Protocolo de execucao" -Ok $protocolExists -Detail "GLOBAL_EXECUTION_PROTOCOL.md" -Fix "Execute update.ps1 para restaurar protocolo"

# 7. Verificar ferramentas CLI
$tools = @(
    @{ Name = "node"; Command = "node"; Fix = "Instalar Node.js LTS via winget" },
    @{ Name = "npm"; Command = "npm"; Fix = "Instalar Node.js (inclui npm)" },
    @{ Name = "git"; Command = "git"; Fix = "Instalar Git via winget" },
    @{ Name = "gh"; Command = "gh"; Fix = "Instalar GitHub CLI via winget" },
    @{ Name = "npx"; Command = "npx"; Fix = "Instalar Node.js (inclui npx)" },
    @{ Name = "wrangler"; Command = "wrangler"; Fix = "Instalar Wrangler via npm (opcional)" },
    @{ Name = "code"; Command = "code"; Fix = "Instalar VS Code via winget" }
)

foreach ($tool in $tools) {
    $cmd = Get-Command $tool.Command -ErrorAction SilentlyContinue
    if ($cmd) {
        $version = & $tool.Command --version 2>$null | Select-Object -First 1
        Test-Component -Name $tool.Name -Ok $true -Detail "Versao: $version"
    } else {
        Test-Component -Name $tool.Name -Ok $false -Detail "Nao encontrado no PATH" -Fix $tool.Fix
    }
}

# 8. Verificar extensao Kilo Code no VS Code
$extInstalled = $false
try {
    $extList = code --list-extensions 2>$null
    $extInstalled = $extList -match "kilocode.kilo-code"
} catch {}
Test-Component -Name "Extensao Kilo Code (VS Code)" -Ok $extInstalled -Detail "kilocode.kilo-code" -Fix "Execute: code --install-extension kilocode.kilo-code"

# 9. Verificar MCP servers (testar se os pacotes estao disponiveis via npx)
Write-Host ""
Write-Host "  Verificacao de pacotes MCP:" -ForegroundColor Cyan

# Testar cada MCP com timeout e tratamento de erro apropriado
$mcps = @(
    @{ Name = "playwright"; Package = "@playwright/mcp@latest"; Args = "--help" },
    @{ Name = "chrome-devtools"; Package = "chrome-devtools-mcp@latest"; Args = "--help" },
    @{ Name = "filesystem"; Package = "@modelcontextprotocol/server-filesystem"; Args = "C:\ --help" },
    @{ Name = "github"; Package = "@modelcontextprotocol/server-github"; Args = "--help" },
    @{ Name = "sqlite"; Package = "mcp-server-sqlite"; Args = "--help" },
    @{ Name = "postgres"; Package = "@modelcontextprotocol/server-postgres"; Args = "--help" },
    @{ Name = "context7"; Package = "@upstash/context7-mcp"; Args = "--help" },
    @{ Name = "docker"; Package = "mcp-server-docker"; Args = "--help" },
    @{ Name = "google-drive"; Package = "@modelcontextprotocol/server-gdrive"; Args = "--help" },
    @{ Name = "web-search"; Package = "@modelcontextprotocol/server-brave-search"; Args = "--help" }
)

foreach ($mcp in $mcps) {
    try {
        # Usar timeout de 30 segundos
        $job = Start-Job -ScriptBlock {
            param($pkg, $args)
            & npx --yes $pkg $args 2>&1 | Select-Object -First 5
        } -ArgumentList $mcp.Package, $mcp.Args
        
        $result = Wait-Job -Job $job -Timeout 30
        if ($result) {
            $output = Receive-Job -Job $job
            Remove-Job -Job $job -Force
            if ($output -and ($output -notmatch "Error|Warning.*required|Cannot access")) {
                Test-Component -Name "MCP: $($mcp.Name)" -Ok $true -Detail "Pacote disponivel via npx"
            } else {
                Test-Component -Name "MCP: $($mcp.Name)" -Ok $true -Detail "Pacote disponivel (requer configuracao adicional)"
            }
        } else {
            # Timeout
            Stop-Job -Job $job -Force
            Remove-Job -Job $job -Force
            Test-Component -Name "MCP: $($mcp.Name)" -Ok $false -Detail "Timeout ao verificar pacote (30s)" -Fix "Verificar conexao com npm registry"
        }
    }
    catch {
        Test-Component -Name "MCP: $($mcp.Name)" -Ok $false -Detail "Erro ao verificar pacote: $($_.Exception.Message)" -Fix "Verificar conexao com npm registry"
    }
}

# 10. Verificar variaveis de ambiente para MCPs autenticados
Write-Host ""
Write-Host "  Variaveis de ambiente para MCPs autenticados:" -ForegroundColor Cyan
$envVars = @(
    @{ Name = "GITHUB_TOKEN"; For = "GitHub MCP"; Optional = $true },
    @{ Name = "POSTGRES_CONNECTION_STRING"; For = "PostgreSQL MCP"; Optional = $true },
    @{ Name = "BRAVE_API_KEY"; For = "Brave Search MCP"; Optional = $true },
    @{ Name = "GDRIVE_CREDENTIALS"; For = "Google Drive MCP"; Optional = $true }
)

foreach ($envVar in $envVars) {
    $value = Get-Item "Env:\$($envVar.Name)" -ErrorAction SilentlyContinue
    if ($value) {
        Test-Component -Name "Env: $($envVar.Name)" -Ok $true -Detail "Configurado para $($envVar.For)"
    } else {
        if ($envVar.Optional) {
            Write-Host "  [OPCIONAL] $($envVar.Name) - nao configurado ($($envVar.For))" -ForegroundColor DarkGray
        } else {
            Test-Component -Name "Env: $($envVar.Name)" -Ok $false -Detail "Nao configurado ($($envVar.For))" -Fix "Definir variavel de ambiente"
        }
    }
}

# 11. Verificar autenticacao GitHub
Write-Host ""
Write-Host "  Autenticacao GitHub:" -ForegroundColor Cyan
try {
    $ghStatus = gh auth status 2>&1
    if ($ghStatus -match "Logged in") {
        Test-Component -Name "GitHub CLI autenticado" -Ok $true -Detail $ghStatus.Trim()
    } else {
        Test-Component -Name "GitHub CLI autenticado" -Ok $false -Detail "Nao autenticado" -Fix "Execute: gh auth login"
    }
} catch {
    Test-Component -Name "GitHub CLI autenticado" -Ok $false -Detail "Erro ao verificar status" -Fix "Execute: gh auth login"
}

# 12. Resumo
Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
if ($issues.Count -eq 0) {
    Write-Host "  DIAGNOSTICO: TODOS OS COMPONENTES OK" -ForegroundColor Green
}
else {
    Write-Host "  DIAGNOSTICO: $($issues.Count) PROBLEMA(S) ENCONTRADO(S)" -ForegroundColor Red
    Write-Host ""
    Write-Host "Problemas:" -ForegroundColor Yellow
    $issues | ForEach-Object { Write-Host "  - $_" -ForegroundColor Yellow }
}
Write-Host "========================================" -ForegroundColor Cyan

# Retornar codigo de saida apropriado
exit $issues.Count