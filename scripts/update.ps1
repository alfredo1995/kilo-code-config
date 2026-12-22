#!/usr/bin/env pwsh
# update.ps1 — Atualizacao das configuracoes globais do Kilo Code
# Sincroniza configuracoes locais com o repositorio remoto
# Idempotente: pode ser executado multiplas vezes com mesmo resultado

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$SCRIPT_DIR = $PSScriptRoot
$KILO_GLOBAL_DIR = Join-Path $env:USERPROFILE ".config\kilo"
$KILO_CONFIG_REPO = Join-Path $SCRIPT_DIR ".."

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE GLOBAL CONFIGURATION UPDATE" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

function Invoke-Safe {
    param([ScriptBlock]$ScriptBlock, [string]$StepName)
    try {
        Write-Host "  [ATUALIZANDO] $StepName..." -ForegroundColor Yellow
        & $ScriptBlock
        Write-Host "  [OK] $StepName concluido." -ForegroundColor Green
    }
    catch {
        $errMsg = $_.Exception.Message
        Write-Host ("  [AVISO] Falha em " + $StepName + ": " + $errMsg) -ForegroundColor Yellow
    }
}

# Verificar se o diretorio global existe
if (-not (Test-Path $KILO_GLOBAL_DIR)) {
    Write-Host "Diretorio global do Kilo nao encontrado. Execute install.ps1 primeiro." -ForegroundColor Red
    exit 1
}

# 1. Atualizar kilo.jsonc
Invoke-Safe {
    $source = Join-Path $KILO_CONFIG_REPO "config\kilo.jsonc"
    $dest = Join-Path $KILO_GLOBAL_DIR "kilo.jsonc"
    if (Test-Path $source) {
        Copy-Item -LiteralPath $source -Destination $dest -Force
        Write-Host "    kilo.jsonc atualizado."
    }
} -StepName "Atualizar kilo.jsonc"

# 2. Atualizar model-selection.jsonc
Invoke-Safe {
    $source = Join-Path $KILO_CONFIG_REPO "config\model-selection.jsonc"
    $dest = Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc"
    if (Test-Path $source) {
        Copy-Item -LiteralPath $source -Destination $dest -Force
        Write-Host "    model-selection.jsonc atualizado."
    }
} -StepName "Atualizar model-selection.jsonc"

# 3. Atualizar GLOBAL_EXECUTION_PROTOCOL.md
Invoke-Safe {
    $source = Join-Path $KILO_CONFIG_REPO "config\GLOBAL_EXECUTION_PROTOCOL.md"
    $dest = Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md"
    if (Test-Path $source) {
        Copy-Item -LiteralPath $source -Destination $dest -Force
        Write-Host "    Protocolo de execucao atualizado."
    }
} -StepName "Atualizar protocolo de execucao"

# 4. Atualizar agentes
Invoke-Safe {
    $sourceDir = Join-Path $KILO_CONFIG_REPO "config\agent"
    $destDir = Join-Path $KILO_GLOBAL_DIR "agent"
    if (Test-Path $sourceDir) {
        if (-not (Test-Path $destDir)) {
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        }
        Copy-Item -Path (Join-Path $sourceDir "*") -Destination $destDir -Recurse -Force
        $count = (Get-ChildItem -Path (Join-Path $destDir "*.md") -ErrorAction SilentlyContinue).Count
        Write-Host "    $count agentes atualizados."
    }
} -StepName "Atualizar agentes"

# 5. Atualizar comandos
Invoke-Safe {
    $sourceDir = Join-Path $KILO_CONFIG_REPO "config\command"
    $destDir = Join-Path $KILO_GLOBAL_DIR "command"
    if (Test-Path $sourceDir) {
        if (-not (Test-Path $destDir)) {
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        }
        Copy-Item -Path (Join-Path $sourceDir "*") -Destination $destDir -Recurse -Force
        $count = (Get-ChildItem -Path (Join-Path $destDir "*.md") -ErrorAction SilentlyContinue).Count
        Write-Host "    $count comandos atualizados."
    }
} -StepName "Atualizar comandos"

# 6. Verificar integridade
Invoke-Safe {
    $errors = @()
    if (-not (Test-Path (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc"))) { $errors += "kilo.jsonc ausente" }
    if (-not (Test-Path (Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc"))) { $errors += "model-selection.jsonc ausente" }
    if (-not (Test-Path (Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md"))) { $errors += "Protocolo ausente" }
    $agentCount = (Get-ChildItem -Path (Join-Path $KILO_GLOBAL_DIR "agent\*.md") -ErrorAction SilentlyContinue).Count
    if ($agentCount -eq 0) { $errors += "Nenhum agente encontrado" }
    $commandCount = (Get-ChildItem -Path (Join-Path $KILO_GLOBAL_DIR "command\*.md") -ErrorAction SilentlyContinue).Count
    if ($commandCount -eq 0) { $errors += "Nenhum comando encontrado" }

    if ($errors.Count -gt 0) {
        Write-Host "    Erros de integridade: $($errors -join ', ')" -ForegroundColor Red
    } else {
        Write-Host "    Integridade verificada: $agentCount agentes, $commandCount comandos."
    }
} -StepName "Verificar integridade"

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  ATUALIZACAO CONCLUIDA" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green