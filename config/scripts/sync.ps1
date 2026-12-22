#!/usr/bin/env pwsh
# sync.ps1 — Sincronização de configurações entre repositório e máquina local
# Sincroniza configurações globais do Kilo Code em ambas as direções
# Idempotente: pode ser executado múltiplas vezes

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Definition
$KILO_GLOBAL_DIR = "$env:USERPROFILE\.config\kilo"
$KILO_CONFIG_REPO = "$SCRIPT_DIR\.."

$direction = "both"
if ($args.Count -gt 0) { $direction = $args[0] }

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE GLOBAL CONFIGURATION SYNC" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Direção: $direction" -ForegroundColor Yellow
Write-Host ""

function Invoke-Safe {
    param([ScriptBlock]$ScriptBlock, [string]$StepName)
    try {
        Write-Host "  [SINCRONIZANDO] $StepName..." -ForegroundColor Yellow
        & $ScriptBlock
        Write-Host "  [OK] $StepName concluído." -ForegroundColor Green
    }
    catch {
        $errMsg = $_.Exception.Message
        Write-Host ("  [ERRO] Falha em " + $StepName + ": " + $errMsg) -ForegroundColor Red
    }
}

# Validar que o repositório existe
if (-not (Test-Path $KILO_CONFIG_REPO)) {
    Write-Host "Repositório de configuração não encontrado: $KILO_CONFIG_REPO" -ForegroundColor Red
    exit 1
}

# Sincronizar do repositório para o local (push config to machine)
if ($direction -in @("repo-to-local", "both")) {
    Invoke-Safe {
        if (-not (Test-Path $KILO_GLOBAL_DIR)) {
            New-Item -ItemType Directory -Path $KILO_GLOBAL_DIR -Force | Out-Null
        }

        # kilo.jsonc
        if (Test-Path "$KILO_CONFIG_REPO\config\kilo.jsonc") {
            Copy-Item -LiteralPath "$KILO_CONFIG_REPO\config\kilo.jsonc" -Destination "$KILO_GLOBAL_DIR\kilo.jsonc" -Force
            Write-Host "    kilo.jsonc: repositório → local"
        }

        # Protocolo
        if (Test-Path "$KILO_CONFIG_REPO\config\GLOBAL_EXECUTION_PROTOCOL.md") {
            Copy-Item -LiteralPath "$KILO_CONFIG_REPO\config\GLOBAL_EXECUTION_PROTOCOL.md" -Destination "$KILO_GLOBAL_DIR\GLOBAL_EXECUTION_PROTOCOL.md" -Force
            Write-Host "    Protocolo: repositório → local"
        }

        # Agentes
        if (Test-Path "$KILO_CONFIG_REPO\config\agent") {
            if (-not (Test-Path "$KILO_GLOBAL_DIR\agent")) {
                New-Item -ItemType Directory -Path "$KILO_GLOBAL_DIR\agent" -Force | Out-Null
            }
            Copy-Item -LiteralPath "$KILO_CONFIG_REPO\config\agent\*" -Destination "$KILO_GLOBAL_DIR\agent\" -Recurse -Force
            Write-Host "    Agentes: repositório → local"
        }

        # Comandos
        if (Test-Path "$KILO_CONFIG_REPO\config\command") {
            if (-not (Test-Path "$KILO_GLOBAL_DIR\command")) {
                New-Item -ItemType Directory -Path "$KILO_GLOBAL_DIR\command" -Force | Out-Null
            }
            Copy-Item -LiteralPath "$KILO_CONFIG_REPO\config\command\*" -Destination "$KILO_GLOBAL_DIR\command\" -Recurse -Force
            Write-Host "    Comandos: repositório → local"
        }
    } -StepName "Sincronizar repositório → máquina local"
}

# Sincronizar do local para o repositório (pull config from machine)
if ($direction -in @("local-to-repo", "both")) {
    Invoke-Safe {
        # kilo.jsonc
        if (Test-Path "$KILO_GLOBAL_DIR\kilo.jsonc") {
            Copy-Item -LiteralPath "$KILO_GLOBAL_DIR\kilo.jsonc" -Destination "$KILO_CONFIG_REPO\config\kilo.jsonc" -Force
            Write-Host "    kilo.jsonc: local → repositório"
        }

        # Protocolo
        if (Test-Path "$KILO_GLOBAL_DIR\GLOBAL_EXECUTION_PROTOCOL.md") {
            Copy-Item -LiteralPath "$KILO_GLOBAL_DIR\GLOBAL_EXECUTION_PROTOCOL.md" -Destination "$KILO_CONFIG_REPO\config\GLOBAL_EXECUTION_PROTOCOL.md" -Force
            Write-Host "    Protocolo: local → repositório"
        }

        # Agentes
        if (Test-Path "$KILO_GLOBAL_DIR\agent") {
            if (-not (Test-Path "$KILO_CONFIG_REPO\config\agent")) {
                New-Item -ItemType Directory -Path "$KILO_CONFIG_REPO\config\agent" -Force | Out-Null
            }
            Copy-Item -LiteralPath "$KILO_GLOBAL_DIR\agent\*" -Destination "$KILO_CONFIG_REPO\config\agent\" -Recurse -Force
            Write-Host "    Agentes: local → repositório"
        }

        # Comandos
        if (Test-Path "$KILO_GLOBAL_DIR\command") {
            if (-not (Test-Path "$KILO_CONFIG_REPO\config\command")) {
                New-Item -ItemType Directory -Path "$KILO_CONFIG_REPO\config\command" -Force | Out-Null
            }
            Copy-Item -LiteralPath "$KILO_GLOBAL_DIR\command\*" -Destination "$KILO_CONFIG_REPO\config\command\" -Recurse -Force
            Write-Host "    Comandos: local → repositório"
        }
    } -StepName "Sincronizar máquina local → repositório"
}

# Verificar integridade após sincronização
Invoke-Safe {
    $agentCount = (Get-ChildItem -Path "$KILO_GLOBAL_DIR\agent\*.md" -ErrorAction SilentlyContinue).Count
    $commandCount = (Get-ChildItem -Path "$KILO_GLOBAL_DIR\command\*.md" -ErrorAction SilentlyContinue).Count
    Write-Host ""
    Write-Host "  Integridade: $agentCount agentes, $commandCount comandos no diretório global." -ForegroundColor Green
} -StepName "Verificar integridade pós-sincronização"

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  SINCRONIZAÇÃO CONCLUÍDA" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
