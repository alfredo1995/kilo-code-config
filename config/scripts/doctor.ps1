#!/usr/bin/env pwsh
# doctor.ps1 — Diagnóstico e reparação da configuração global do Kilo Code
# Verifica integridade de todos os componentes e sugere correções

$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

$KILO_GLOBAL_DIR = "$env:USERPROFILE\.config\kilo"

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
            Write-Host "         Correção: $Fix" -ForegroundColor Yellow
            $fixes += $Fix
        }
        $issues += $Name
    }
}

# 1. Verificar diretório global
$globalDirExists = Test-Path $KILO_GLOBAL_DIR
Test-Component -Name "Diretório global Kilo" -Ok $globalDirExists -Detail $KILO_GLOBAL_DIR -Fix "Execute install.ps1 para criar"

# 2. Verificar kilo.jsonc
$kiloJsoncExists = Test-Path "$KILO_GLOBAL_DIR\kilo.jsonc"
Test-Component -Name "kilo.jsonc" -Ok $kiloJsoncExists -Detail "Configuração global (modelo, permissões, MCPs)" -Fix "Execute update.ps1 para restaurar"

if ($kiloJsoncExists) {
    try {
        $kiloJsonc = Get-Content -LiteralPath "$KILO_GLOBAL_DIR\kilo.jsonc" -Raw | ConvertFrom-Json
        $mcpCount = ($kiloJsonc.mcp | Get-Member | Where-Object { $_.MemberType -eq 'NoteProperty' }).Count
        Test-Component -Name "MCP servers configurados" -Ok ($mcpCount -gt 0) -Detail "$mcpCount servidores MCP" -Fix "Verificar kilo.jsonc"
        $agentModel = $kiloJsonc.model
        Test-Component -Name "Modelo principal" -Ok ($agentModel -ne $null) -Detail "$agentModel" -Fix "Verificar kilo.jsonc"
    }
    catch {
        Test-Component -Name "kilo.jsonc válido" -Ok $false -Detail "Erro ao analisar JSON: $_" -Fix "Corrigir sintaxe JSON em kilo.jsonc"
    }
}

# 3. Verificar agentes
$agentDir = "$KILO_GLOBAL_DIR\agent"
$agentExists = Test-Path $agentDir
if ($agentExists) {
    $agentCount = (Get-ChildItem -Path "$agentDir\*.md" -ErrorAction SilentlyContinue).Count
    Test-Component -Name "Agentes especializados" -Ok ($agentCount -eq 20) -Detail "$agentCount de 20 agentes" -Fix "Execute update.ps1 para restaurar agentes"
} else {
    Test-Component -Name "Agentes especializados" -Ok $false -Detail "Diretório de agentes não encontrado" -Fix "Execute update.ps1 para restaurar agentes"
}

# 4. Verificar comandos
$commandDir = "$KILO_GLOBAL_DIR\command"
$commandExists = Test-Path $commandDir
if ($commandExists) {
    $commandCount = (Get-ChildItem -Path "$commandDir\*.md" -ErrorAction SilentlyContinue).Count
    Test-Component -Name "Comandos globais" -Ok ($commandCount -ge 6) -Detail "$commandCount comandos" -Fix "Execute update.ps1 para restaurar comandos"
} else {
    Test-Component -Name "Comandos globais" -Ok $false -Detail "Diretório de comandos não encontrado" -Fix "Execute update.ps1 para restaurar comandos"
}

# 5. Verificar protocolo
$protocolExists = Test-Path "$KILO_GLOBAL_DIR\GLOBAL_EXECUTION_PROTOCOL.md"
Test-Component -Name "Protocolo de execução" -Ok $protocolExists -Detail "GLOBAL_EXECUTION_PROTOCOL.md" -Fix "Execute update.ps1 para restaurar protocolo"

# 6. Verificar ferramentas CLI
$tools = @(
    @{ Name = "node"; Command = "node"; Fix = "Instalar Node.js LTS via winget" },
    @{ Name = "npm"; Command = "npm"; Fix = "Instalar Node.js (inclui npm)" },
    @{ Name = "git"; Command = "git"; Fix = "Instalar Git via winget" },
    @{ Name = "gh"; Command = "gh"; Fix = "Instalar GitHub CLI via winget" },
    @{ Name = "npx"; Command = "npx"; Fix = "Instalar Node.js (inclui npx)" },
    @{ Name = "wrangler"; Command = "wrangler"; Fix = "Instalar Wrangler via npm (opcional)" }
)

foreach ($tool in $tools) {
    $cmd = Get-Command $tool.Command -ErrorAction SilentlyContinue
    if ($cmd) {
        $version = & $tool.Command --version 2>$null | Select-Object -First 1
        Test-Component -Name $tool.Name -Ok $true -Detail "Versão: $version"
    } else {
        Test-Component -Name $tool.Name -Ok $false -Detail "Não encontrado no PATH" -Fix $tool.Fix
    }
}

# 7. Verificar MCP servers (testar se os pacotes estão disponíveis via npx)
Write-Host ""
Write-Host "  Verificação de pacotes MCP:" -ForegroundColor Cyan
$mcps = @(
    @{ Name = "playwright"; Package = "@playwright/mcp@latest" },
    @{ Name = "chrome-devtools"; Package = "chrome-devtools-mcp@latest" },
    @{ Name = "filesystem"; Package = "@modelcontextprotocol/server-filesystem" },
    @{ Name = "github"; Package = "@modelcontextprotocol/server-github" },
    @{ Name = "sqlite"; Package = "mcp-server-sqlite" },
    @{ Name = "context7"; Package = "@upstash/context7-mcp" },
    @{ Name = "docker"; Package = "mcp-server-docker" },
    @{ Name = "brave-search"; Package = "@modelcontextprotocol/server-brave-search" }
)

foreach ($mcp in $mcps) {
    try {
        $result = & npx --yes $mcp.Package --help 2>$null | Select-Object -First 1
        if ($result) {
            Test-Component -Name "MCP: $($mcp.Name)" -Ok $true -Detail "Pacote disponível via npx"
        } else {
            Test-Component -Name "MCP: $($mcp.Name)" -Ok $false -Detail "Pacote não respondeu" -Fix "Verificar conexão com npm registry"
        }
    }
    catch {
        Test-Component -Name "MCP: $($mcp.Name)" -Ok $false -Detail "Erro ao verificar pacote" -Fix "Verificar conexão com npm registry"
    }
}

# 8. Verificar variáveis de ambiente para MCPs autenticados
Write-Host ""
Write-Host "  Variáveis de ambiente para MCPs autenticados:" -ForegroundColor Cyan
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
            Write-Host "  [OPCIONAL] $($envVar.Name) - não configurado ($($envVar.For))" -ForegroundColor DarkGray
        } else {
            Test-Component -Name "Env: $($envVar.Name)" -Ok $false -Detail "Não configurado ($($envVar.For))" -Fix "Definir variável de ambiente"
        }
    }
}

# 9. Resumo
Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
if ($issues.Count -eq 0) {
    Write-Host "  DIAGNÓSTICO: TODOS OS COMPONENTES OK" -ForegroundColor Green
}
else {
    Write-Host "  DIAGNÓSTICO: $($issues.Count) PROBLEMA(S) ENCONTRADO(S)" -ForegroundColor Red
    Write-Host ""
    Write-Host "Problemas:" -ForegroundColor Yellow
    $issues | ForEach-Object { Write-Host "  - $_" -ForegroundColor Yellow }
}
Write-Host "========================================" -ForegroundColor Cyan
