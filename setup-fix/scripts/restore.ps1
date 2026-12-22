#!/usr/bin/env pwsh
# restore.ps1 — Restauração da configuração global do Kilo Code
# Restaura configurações de um backup timestampado
# Idempotente: preserva instalações existentes e configurações funcionais

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$KILO_GLOBAL_DIR = "$env:USERPROFILE\.config\kilo"
$BACKUP_ROOT = "$env:USERPROFILE\.config\kilo\backups"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE GLOBAL CONFIGURATION RESTORE" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Se nenhum backup especificado, listar backups disponíveis
$backupName = $null
if ($args.Count -gt 0) { $backupName = $args[0] }

if (-not $backupName) {
    Write-Host "Backups disponíveis:" -ForegroundColor Yellow
    if (Test-Path $BACKUP_ROOT) {
        Get-ChildItem -LiteralPath $BACKUP_ROOT -Directory | Sort-Object -Descending | Select-Object -First 10 | ForEach-Object {
            Write-Host "  $($_.Name)"
        }
    }
    Write-Host ""
    Write-Host "Uso: .\restore.ps1 <nome-do-backup>" -ForegroundColor Cyan
    Write-Host "Exemplo: .\restore.ps1 backup-20261217-120000" -ForegroundColor Cyan
    exit 0
}

$BACKUP_DIR = "$BACKUP_ROOT\$backupName"

if (-not (Test-Path $BACKUP_DIR)) {
    Write-Host "Backup não encontrado: $BACKUP_DIR" -ForegroundColor Red
    exit 1
}

Write-Host "Restaurando de: $BACKUP_DIR" -ForegroundColor Yellow
Write-Host ""

# Criar diretório global se não existir
if (-not (Test-Path $KILO_GLOBAL_DIR)) {
    New-Item -ItemType Directory -Path $KILO_GLOBAL_DIR -Force | Out-Null
}

# 1. Restaurar kilo.jsonc
if (Test-Path "$BACKUP_DIR\kilo.jsonc") {
    Copy-Item -LiteralPath "$BACKUP_DIR\kilo.jsonc" -Destination "$KILO_GLOBAL_DIR\kilo.jsonc" -Force
    Write-Host "  [OK] kilo.jsonc restaurado." -ForegroundColor Green
}

# 2. Restaurar protocolo
if (Test-Path "$BACKUP_DIR\GLOBAL_EXECUTION_PROTOCOL.md") {
    Copy-Item -LiteralPath "$BACKUP_DIR\GLOBAL_EXECUTION_PROTOCOL.md" -Destination "$KILO_GLOBAL_DIR\GLOBAL_EXECUTION_PROTOCOL.md" -Force
    Write-Host "  [OK] Protocolo de execução restaurado." -ForegroundColor Green
}

# 3. Restaurar agentes
if (Test-Path "$BACKUP_DIR\agent") {
    if (-not (Test-Path "$KILO_GLOBAL_DIR\agent")) {
        New-Item -ItemType Directory -Path "$KILO_GLOBAL_DIR\agent" -Force | Out-Null
    }
    Copy-Item -LiteralPath "$BACKUP_DIR\agent\*" -Destination "$KILO_GLOBAL_DIR\agent\" -Recurse -Force
    $agentCount = (Get-ChildItem -Path "$KILO_GLOBAL_DIR\agent\*.md" -ErrorAction SilentlyContinue).Count
    Write-Host "  [OK] $agentCount agentes restaurados." -ForegroundColor Green
}

# 4. Restaurar comandos
if (Test-Path "$BACKUP_DIR\command") {
    if (-not (Test-Path "$KILO_GLOBAL_DIR\command")) {
        New-Item -ItemType Directory -Path "$KILO_GLOBAL_DIR\command" -Force | Out-Null
    }
    Copy-Item -LiteralPath "$BACKUP_DIR\command\*" -Destination "$KILO_GLOBAL_DIR\command\" -Recurse -Force
    $commandCount = (Get-ChildItem -Path "$KILO_GLOBAL_DIR\command\*.md" -ErrorAction SilentlyContinue).Count
    Write-Host "  [OK] $commandCount comandos restaurados." -ForegroundColor Green
}

# 5. Restaurar .env.local (se existir no backup)
if (Test-Path "$BACKUP_DIR\.env.local") {
    Copy-Item -LiteralPath "$BACKUP_DIR\.env.local" -Destination "$KILO_GLOBAL_DIR\.env.local" -Force
    Write-Host "  [OK] .env.local restaurado (credenciais - verificar permissões)." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  RESTAURAÇÃO CONCLUÍDA" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
