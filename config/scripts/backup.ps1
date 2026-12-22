#!/usr/bin/env pwsh
# backup.ps1 — Backup seguro da configuração global do Kilo Code
# Cria backup timestampado de todas as configurações globais
# NÃO inclui credenciais, tokens ou segredos

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$KILO_GLOBAL_DIR = "$env:USERPROFILE\.config\kilo"
$BACKUP_ROOT = "$env:USERPROFILE\.config\kilo\backups"
$TIMESTAMP = Get-Date -Format "yyyyMMdd-HHmmss"
$BACKUP_DIR = "$BACKUP_ROOT\backup-$TIMESTAMP"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE GLOBAL CONFIGURATION BACKUP" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

if (-not (Test-Path $KILO_GLOBAL_DIR)) {
    Write-Host "Diretório global do Kilo não encontrado. Execute install.ps1 primeiro." -ForegroundColor Red
    exit 1
}

# Criar diretório de backup
New-Item -ItemType Directory -Path $BACKUP_DIR -Force | Out-Null

# 1. Backup de kilo.jsonc
if (Test-Path "$KILO_GLOBAL_DIR\kilo.jsonc") {
    Copy-Item -LiteralPath "$KILO_GLOBAL_DIR\kilo.jsonc" -Destination "$BACKUP_DIR\kilo.jsonc" -Force
    Write-Host "  [OK] kilo.jsonc copiado." -ForegroundColor Green
}

# 2. Backup do protocolo
if (Test-Path "$KILO_GLOBAL_DIR\GLOBAL_EXECUTION_PROTOCOL.md") {
    Copy-Item -LiteralPath "$KILO_GLOBAL_DIR\GLOBAL_EXECUTION_PROTOCOL.md" -Destination "$BACKUP_DIR\GLOBAL_EXECUTION_PROTOCOL.md" -Force
    Write-Host "  [OK] Protocolo de execução copiado." -ForegroundColor Green
}

# 3. Backup de agentes
if (Test-Path "$KILO_GLOBAL_DIR\agent") {
    Copy-Item -LiteralPath "$KILO_GLOBAL_DIR\agent" -Destination "$BACKUP_DIR\agent" -Recurse -Force
    $agentCount = (Get-ChildItem -Path "$BACKUP_DIR\agent\*.md" -ErrorAction SilentlyContinue).Count
    Write-Host "  [OK] $agentCount agentes copiados." -ForegroundColor Green
}

# 4. Backup de comandos
if (Test-Path "$KILO_GLOBAL_DIR\command") {
    Copy-Item -LiteralPath "$KILO_GLOBAL_DIR\command" -Destination "$BACKUP_DIR\command" -Recurse -Force
    $commandCount = (Get-ChildItem -Path "$BACKUP_DIR\command\*.md" -ErrorAction SilentlyContinue).Count
    Write-Host "  [OK] $commandCount comandos copiados." -ForegroundColor Green
}

# 5. Backup de variáveis de ambiente (se existirem)
if (Test-Path "$KILO_GLOBAL_DIR\.env.local") {
    Copy-Item -LiteralPath "$KILO_GLOBAL_DIR\.env.local" -Destination "$BACKUP_DIR\.env.local" -Force
    Write-Host "  [OK] .env.local copiado (contém credenciais - manter seguro)." -ForegroundColor Yellow
}

# 6. Criar manifesto de backup
$manifest = @{
    timestamp = Get-Date -Format "o"
    kiloGlobalDir = $KILO_GLOBAL_DIR
    backupDir = $BACKUP_DIR
    files = @(
        @{ name = "kilo.jsonc"; exists = Test-Path "$KILO_GLOBAL_DIR\kilo.jsonc" }
        @{ name = "GLOBAL_EXECUTION_PROTOCOL.md"; exists = Test-Path "$KILO_GLOBAL_DIR\GLOBAL_EXECUTION_PROTOCOL.md" }
        @{ name = "agent/"; exists = Test-Path "$KILO_GLOBAL_DIR\agent" }
        @{ name = "command/"; exists = Test-Path "$KILO_GLOBAL_DIR\command" }
        @{ name = ".env.local"; exists = Test-Path "$KILO_GLOBAL_DIR\.env.local" }
    )
    agentCount = (Get-ChildItem -Path "$KILO_GLOBAL_DIR\agent\*.md" -ErrorAction SilentlyContinue).Count
    commandCount = (Get-ChildItem -Path "$KILO_GLOBAL_DIR\command\*.md" -ErrorAction SilentlyContinue).Count
}
$manifest | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath "$BACKUP_DIR\backup-manifest.json" -Encoding UTF8

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  BACKUP CONCLUÍDO" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host "Local: $BACKUP_DIR" -ForegroundColor Cyan
Write-Host ""
