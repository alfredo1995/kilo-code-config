#!/usr/bin/env pwsh
# restore.ps1 — Restauracao da configuracao global do Kilo Code
# Restaura configuracoes de um backup timestampado
# Idempotente: preserva instalacoes existentes e configuracoes funcionais

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$KILO_GLOBAL_DIR = Join-Path $env:USERPROFILE ".config\kilo"
$BACKUP_ROOT = Join-Path $KILO_GLOBAL_DIR "backups"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE GLOBAL CONFIGURATION RESTORE" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Se nenhum backup especificado, listar backups disponiveis
$backupName = $null
if ($args.Count -gt 0) { $backupName = $args[0] }

if (-not $backupName) {
    Write-Host "Backups disponiveis:" -ForegroundColor Yellow
    if (Test-Path -LiteralPath $BACKUP_ROOT) {
        Get-ChildItem -LiteralPath $BACKUP_ROOT -Directory | Sort-Object -Property Name -Descending | Select-Object -First 10 | ForEach-Object {
            Write-Host "  $($_.Name)"
        }
    }
    Write-Host ""
    Write-Host "Uso: .\restore.ps1 <nome-do-backup>" -ForegroundColor Cyan
    Write-Host "Exemplo: .\restore.ps1 backup-20261217-120000" -ForegroundColor Cyan
    exit 0
}

if ($backupName -match '[\\/]' -or $backupName -match '\.\.') {
    Write-Host "Nome de backup invalido: $backupName" -ForegroundColor Red
    exit 1
}

$BACKUP_DIR = Join-Path $BACKUP_ROOT $backupName

if (-not (Test-Path -LiteralPath $BACKUP_DIR)) {
    Write-Host "Backup nao encontrado: $BACKUP_DIR" -ForegroundColor Red
    exit 1
}

Write-Host "Restaurando de: $BACKUP_DIR" -ForegroundColor Yellow
Write-Host ""

# Criar diretorio global se nao existir
if (-not (Test-Path $KILO_GLOBAL_DIR)) {
    New-Item -ItemType Directory -Path $KILO_GLOBAL_DIR -Force | Out-Null
}

# 1. Restaurar kilo.jsonc
if (Test-Path (Join-Path $BACKUP_DIR "kilo.jsonc")) {
    Copy-Item -LiteralPath (Join-Path $BACKUP_DIR "kilo.jsonc") -Destination (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc") -Force
    Write-Host "  [OK] kilo.jsonc restaurado." -ForegroundColor Green
}

# 2. Restaurar model-selection.jsonc
if (Test-Path (Join-Path $BACKUP_DIR "model-selection.jsonc")) {
    Copy-Item -LiteralPath (Join-Path $BACKUP_DIR "model-selection.jsonc") -Destination (Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc") -Force
    Write-Host "  [OK] model-selection.jsonc restaurado." -ForegroundColor Green
}

# 3. Restaurar protocolo
if (Test-Path (Join-Path $BACKUP_DIR "GLOBAL_EXECUTION_PROTOCOL.md")) {
    Copy-Item -LiteralPath (Join-Path $BACKUP_DIR "GLOBAL_EXECUTION_PROTOCOL.md") -Destination (Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md") -Force
    Write-Host "  [OK] Protocolo de execucao restaurado." -ForegroundColor Green
}

# 4. Restaurar agentes
if (Test-Path (Join-Path $BACKUP_DIR "agent")) {
    if (-not (Test-Path (Join-Path $KILO_GLOBAL_DIR "agent"))) {
        New-Item -ItemType Directory -Path (Join-Path $KILO_GLOBAL_DIR "agent") -Force | Out-Null
    }
    Copy-Item -Path (Join-Path (Join-Path $BACKUP_DIR "agent") "*") -Destination (Join-Path $KILO_GLOBAL_DIR "agent") -Recurse -Force
    $agentCount = (Get-ChildItem -Path (Join-Path $KILO_GLOBAL_DIR "agent\*.md") -ErrorAction SilentlyContinue).Count
    Write-Host "  [OK] $agentCount agentes restaurados." -ForegroundColor Green
}

# 5. Restaurar comandos
if (Test-Path (Join-Path $BACKUP_DIR "command")) {
    if (-not (Test-Path (Join-Path $KILO_GLOBAL_DIR "command"))) {
        New-Item -ItemType Directory -Path (Join-Path $KILO_GLOBAL_DIR "command") -Force | Out-Null
    }
    Copy-Item -Path (Join-Path (Join-Path $BACKUP_DIR "command") "*") -Destination (Join-Path $KILO_GLOBAL_DIR "command") -Recurse -Force
    $commandCount = (Get-ChildItem -Path (Join-Path $KILO_GLOBAL_DIR "command\*.md") -ErrorAction SilentlyContinue).Count
    Write-Host "  [OK] $commandCount comandos restaurados." -ForegroundColor Green
}

# 6. Restaurar .env.local (se existir no backup)
if (Test-Path (Join-Path $BACKUP_DIR ".env.local")) {
    Copy-Item -LiteralPath (Join-Path $BACKUP_DIR ".env.local") -Destination (Join-Path $KILO_GLOBAL_DIR ".env.local") -Force
    Write-Host "  [OK] .env.local restaurado (credenciais - verificar permissoes)." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  RESTAURACAO CONCLUIDA" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green