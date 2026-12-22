#!/usr/bin/env pwsh
# sync.ps1 — Sincronizacao de configuracoes entre repositorio e maquina local
# Sincroniza configuracoes globais do Kilo Code em ambas as direcoes
# Idempotente: pode ser executado multiplas vezes

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$SCRIPT_DIR = $PSScriptRoot
$KILO_GLOBAL_DIR = Join-Path $env:USERPROFILE ".config\kilo"
$KILO_CONFIG_REPO = Join-Path $SCRIPT_DIR ".."

$direction = "both"
if ($args.Count -gt 0) { $direction = $args[0] }

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE GLOBAL CONFIGURATION SYNC" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Direcao: $direction" -ForegroundColor Yellow
Write-Host ""

function Invoke-Safe {
    param([ScriptBlock]$ScriptBlock, [string]$StepName)
    try {
        Write-Host "  [SINCRONIZANDO] $StepName..." -ForegroundColor Yellow
        & $ScriptBlock
        Write-Host "  [OK] $StepName concluido." -ForegroundColor Green
    }
    catch {
        $errMsg = $_.Exception.Message
        Write-Host ("  [ERRO] Falha em " + $StepName + ": " + $errMsg) -ForegroundColor Red
    }
}

# Validar que o repositorio existe
if (-not (Test-Path $KILO_CONFIG_REPO)) {
    Write-Host "Repositorio de configuracao nao encontrado: $KILO_CONFIG_REPO" -ForegroundColor Red
    exit 1
}

# Sincronizar do repositorio para o local (push config to machine)
if ($direction -in @("repo-to-local", "both")) {
    Invoke-Safe {
        if (-not (Test-Path $KILO_GLOBAL_DIR)) {
            New-Item -ItemType Directory -Path $KILO_GLOBAL_DIR -Force | Out-Null
        }

        # kilo.jsonc
        if (Test-Path (Join-Path $KILO_CONFIG_REPO "config\kilo.jsonc")) {
            Copy-Item -LiteralPath (Join-Path $KILO_CONFIG_REPO "config\kilo.jsonc") -Destination (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc") -Force
            Write-Host "    kilo.jsonc: repositorio -> local"
        }

        # model-selection.jsonc
        if (Test-Path (Join-Path $KILO_CONFIG_REPO "config\model-selection.jsonc")) {
            Copy-Item -LiteralPath (Join-Path $KILO_CONFIG_REPO "config\model-selection.jsonc") -Destination (Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc") -Force
            Write-Host "    model-selection.jsonc: repositorio -> local"
        }

        # Protocolo
        if (Test-Path (Join-Path $KILO_CONFIG_REPO "config\GLOBAL_EXECUTION_PROTOCOL.md")) {
            Copy-Item -LiteralPath (Join-Path $KILO_CONFIG_REPO "config\GLOBAL_EXECUTION_PROTOCOL.md") -Destination (Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md") -Force
            Write-Host "    Protocolo: repositorio -> local"
        }

        # Agentes
        $agentSource = Join-Path $KILO_CONFIG_REPO "config\agent"
        if (Test-Path $agentSource) {
            $agentDest = Join-Path $KILO_GLOBAL_DIR "agent"
            if (-not (Test-Path $agentDest)) {
                New-Item -ItemType Directory -Path $agentDest -Force | Out-Null
            }
            Copy-Item -Path (Join-Path $agentSource "*") -Destination $agentDest -Recurse -Force
            Write-Host "    Agentes: repositorio -> local"
        }

        # Comandos
        $commandSource = Join-Path $KILO_CONFIG_REPO "config\command"
        if (Test-Path $commandSource) {
            $commandDest = Join-Path $KILO_GLOBAL_DIR "command"
            if (-not (Test-Path $commandDest)) {
                New-Item -ItemType Directory -Path $commandDest -Force | Out-Null
            }
            Copy-Item -Path (Join-Path $commandSource "*") -Destination $commandDest -Recurse -Force
            Write-Host "    Comandos: repositorio -> local"
        }
    } -StepName "Sincronizar repositorio -> maquina local"
}

# Sincronizar do local para o repositorio (pull config from machine)
if ($direction -in @("local-to-repo", "both")) {
    Invoke-Safe {
        # kilo.jsonc
        if (Test-Path (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc")) {
            Copy-Item -LiteralPath (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc") -Destination (Join-Path $KILO_CONFIG_REPO "config\kilo.jsonc") -Force
            Write-Host "    kilo.jsonc: local -> repositorio"
        }

        # model-selection.jsonc
        if (Test-Path (Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc")) {
            Copy-Item -LiteralPath (Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc") -Destination (Join-Path $KILO_CONFIG_REPO "config\model-selection.jsonc") -Force
            Write-Host "    model-selection.jsonc: local -> repositorio"
        }

        # Protocolo
        if (Test-Path (Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md")) {
            Copy-Item -LiteralPath (Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md") -Destination (Join-Path $KILO_CONFIG_REPO "config\GLOBAL_EXECUTION_PROTOCOL.md") -Force
            Write-Host "    Protocolo: local -> repositorio"
        }

        # Agentes
        $agentSource = Join-Path $KILO_GLOBAL_DIR "agent"
        if (Test-Path $agentSource) {
            $agentDest = Join-Path $KILO_CONFIG_REPO "config\agent"
            if (-not (Test-Path $agentDest)) {
                New-Item -ItemType Directory -Path $agentDest -Force | Out-Null
            }
            Copy-Item -Path (Join-Path $agentSource "*") -Destination $agentDest -Recurse -Force
            Write-Host "    Agentes: local -> repositorio"
        }

        # Comandos
        $commandSource = Join-Path $KILO_GLOBAL_DIR "command"
        if (Test-Path $commandSource) {
            $commandDest = Join-Path $KILO_CONFIG_REPO "config\command"
            if (-not (Test-Path $commandDest)) {
                New-Item -ItemType Directory -Path $commandDest -Force | Out-Null
            }
            Copy-Item -Path (Join-Path $commandSource "*") -Destination $commandDest -Recurse -Force
            Write-Host "    Comandos: local -> repositorio"
        }
    } -StepName "Sincronizar maquina local -> repositorio"
}

# Verificar integridade apos sincronizacao
Invoke-Safe {
    $agentCount = (Get-ChildItem -Path (Join-Path $KILO_GLOBAL_DIR "agent\*.md") -ErrorAction SilentlyContinue).Count
    $commandCount = (Get-ChildItem -Path (Join-Path $KILO_GLOBAL_DIR "command\*.md") -ErrorAction SilentlyContinue).Count
    Write-Host ""
    Write-Host "  Integridade: $agentCount agentes, $commandCount comandos no diretorio global." -ForegroundColor Green
} -StepName "Verificar integridade pos-sincronizacao"

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  SINCRONIZACAO CONCLUIDA" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green