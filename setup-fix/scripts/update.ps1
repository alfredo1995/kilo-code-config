#!/usr/bin/env pwsh
# update.ps1 — Atualização das configurações globais do Kilo Code
# Sincroniza configurações locais com o repositório remoto
# Idempotente: pode ser executado múltiplas vezes com mesmo resultado

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Definition
$KILO_GLOBAL_DIR = "$env:USERPROFILE\.config\kilo"
$KILO_CONFIG_REPO = "$SCRIPT_DIR\.."

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE GLOBAL CONFIGURATION UPDATE" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

function Invoke-Safe {
    param([ScriptBlock]$ScriptBlock, [string]$StepName)
    try {
        Write-Host "  [ATUALIZANDO] $StepName..." -ForegroundColor Yellow
        & $ScriptBlock
        Write-Host "  [OK] $StepName concluído." -ForegroundColor Green
    }
    catch {
        $errMsg = $_.Exception.Message
        Write-Host ("  [AVISO] Falha em " + $StepName + ": " + $errMsg) -ForegroundColor Yellow
    }
}

# Verificar se o diretório global existe
if (-not (Test-Path $KILO_GLOBAL_DIR)) {
    Write-Host "Diretório global do Kilo não encontrado. Execute install.ps1 primeiro." -ForegroundColor Red
    exit 1
}

# 1. Atualizar kilo.jsonc
Invoke-Safe {
    $source = "$KILO_CONFIG_REPO\config\kilo.jsonc"
    $dest = "$KILO_GLOBAL_DIR\kilo.jsonc"
    if (Test-Path $source) {
        Copy-Item -LiteralPath $source -Destination $dest -Force
        Write-Host "    kilo.jsonc atualizado."
    }
} -StepName "Atualizar kilo.jsonc"

# 2. Atualizar GLOBAL_EXECUTION_PROTOCOL.md
Invoke-Safe {
    $source = "$KILO_CONFIG_REPO\config\GLOBAL_EXECUTION_PROTOCOL.md"
    $dest = "$KILO_GLOBAL_DIR\GLOBAL_EXECUTION_PROTOCOL.md"
    if (Test-Path $source) {
        Copy-Item -LiteralPath $source -Destination $dest -Force
        Write-Host "    Protocolo de execução atualizado."
    }
} -StepName "Atualizar protocolo de execução"

# 3. Atualizar agentes
Invoke-Safe {
    $sourceDir = "$KILO_CONFIG_REPO\config\agent"
    $destDir = "$KILO_GLOBAL_DIR\agent"
    if (Test-Path $sourceDir) {
        if (-not (Test-Path $destDir)) {
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        }
        Copy-Item -LiteralPath "$sourceDir\*" -Destination $destDir -Recurse -Force
        $count = (Get-ChildItem -Path "$destDir\*.md" -ErrorAction SilentlyContinue).Count
        Write-Host "    $count agentes atualizados."
    }
} -StepName "Atualizar agentes"

# 4. Atualizar comandos
Invoke-Safe {
    $sourceDir = "$KILO_CONFIG_REPO\config\command"
    $destDir = "$KILO_GLOBAL_DIR\command"
    if (Test-Path $sourceDir) {
        if (-not (Test-Path $destDir)) {
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        }
        Copy-Item -LiteralPath "$sourceDir\*" -Destination $destDir -Recurse -Force
        $count = (Get-ChildItem -Path "$destDir\*.md" -ErrorAction SilentlyContinue).Count
        Write-Host "    $count comandos atualizados."
    }
} -StepName "Atualizar comandos"

# 5. Verificar integridade
Invoke-Safe {
    $errors = @()
    if (-not (Test-Path "$KILO_GLOBAL_DIR\kilo.jsonc")) { $errors += "kilo.jsonc ausente" }
    if (-not (Test-Path "$KILO_GLOBAL_DIR\GLOBAL_EXECUTION_PROTOCOL.md")) { $errors += "Protocolo ausente" }
    $agentCount = (Get-ChildItem -Path "$KILO_GLOBAL_DIR\agent\*.md" -ErrorAction SilentlyContinue).Count
    if ($agentCount -eq 0) { $errors += "Nenhum agente encontrado" }
    $commandCount = (Get-ChildItem -Path "$KILO_GLOBAL_DIR\command\*.md" -ErrorAction SilentlyContinue).Count
    if ($commandCount -eq 0) { $errors += "Nenhum comando encontrado" }

    if ($errors.Count -gt 0) {
        Write-Host "    Erros de integridade: $($errors -Join ', ')" -ForegroundColor Red
    } else {
        Write-Host "    Integridade verificada: $agentCount agentes, $commandCount comandos."
    }
} -StepName "Verificar integridade"

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  ATUALIZAÇÃO CONCLUÍDA" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
