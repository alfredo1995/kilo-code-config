#Requires -Version 5.1
# backup.ps1 — Backup seguro da configuracao global do Kilo Code (v2.0)
# NAO inclui credenciais em texto puro por padrao (use -IncludeSecrets apenas se necessario)

param(
    [switch]$IncludeSecrets
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$KILO_GLOBAL_DIR = Join-Path $env:USERPROFILE ".config\kilo"
$BACKUP_ROOT = Join-Path $KILO_GLOBAL_DIR "backups"
$TIMESTAMP = Get-Date -Format "yyyyMMdd-HHmmss"
$BACKUP_DIR = Join-Path $BACKUP_ROOT "backup-$TIMESTAMP"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE GLOBAL CONFIGURATION BACKUP" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

if (-not (Test-Path $KILO_GLOBAL_DIR)) {
    Write-Host "Diretorio global do Kilo nao encontrado. Execute install.ps1 primeiro." -ForegroundColor Red
    exit 1
}

# Criar diretorio de backup
New-Item -ItemType Directory -Path $BACKUP_DIR -Force | Out-Null

# 1. Backup de kilo.jsonc
if (Test-Path (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc")) {
    Copy-Item -LiteralPath (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc") -Destination (Join-Path $BACKUP_DIR "kilo.jsonc") -Force
    Write-Host "  [OK] kilo.jsonc copiado." -ForegroundColor Green
}

# 2. Backup de model-selection.jsonc
if (Test-Path (Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc")) {
    Copy-Item -LiteralPath (Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc") -Destination (Join-Path $BACKUP_DIR "model-selection.jsonc") -Force
    Write-Host "  [OK] model-selection.jsonc copiado." -ForegroundColor Green
}

# 3. Backup do protocolo
if (Test-Path (Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md")) {
    Copy-Item -LiteralPath (Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md") -Destination (Join-Path $BACKUP_DIR "GLOBAL_EXECUTION_PROTOCOL.md") -Force
    Write-Host "  [OK] Protocolo de execucao copiado." -ForegroundColor Green
}

# 4. Backup de agentes
$agentDir = Join-Path $KILO_GLOBAL_DIR "agent"
if (Test-Path $agentDir) {
    Copy-Item -LiteralPath $agentDir -Destination (Join-Path $BACKUP_DIR "agent") -Recurse -Force
    $agentCount = (Get-ChildItem -Path (Join-Path $BACKUP_DIR "agent\*.md") -ErrorAction SilentlyContinue).Count
    Write-Host "  [OK] $agentCount agentes copiados." -ForegroundColor Green
}

# 5. Backup de comandos
$commandDir = Join-Path $KILO_GLOBAL_DIR "command"
if (Test-Path $commandDir) {
    Copy-Item -LiteralPath $commandDir -Destination (Join-Path $BACKUP_DIR "command") -Recurse -Force
    $commandCount = (Get-ChildItem -Path (Join-Path $BACKUP_DIR "command\*.md") -ErrorAction SilentlyContinue).Count
    Write-Host "  [OK] $commandCount comandos copiados." -ForegroundColor Green
}

# 6. Backup de variaveis de ambiente (somente se -IncludeSecrets for informado)
$envLocalPath = Join-Path $KILO_GLOBAL_DIR ".env.local"
if ($IncludeSecrets -and (Test-Path -LiteralPath $envLocalPath)) {
    Copy-Item -LiteralPath $envLocalPath -Destination (Join-Path $BACKUP_DIR ".env.local") -Force
    Write-Host "  [AVISO] .env.local copiado (contem credenciais - mantenha em local seguro)." -ForegroundColor Yellow
} elseif (Test-Path -LiteralPath $envLocalPath) {
    Write-Host "  [INFO] .env.local ignorado (use credentials.ps1 backup para backup criptografado)." -ForegroundColor DarkGray
}

# 7. Criar manifesto de backup
$manifest = @{
    timestamp = Get-Date -Format "o"
    kiloGlobalDir = $KILO_GLOBAL_DIR
    backupDir = $BACKUP_DIR
    files = @(
        @{ name = "kilo.jsonc"; exists = Test-Path (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc") }
        @{ name = "model-selection.jsonc"; exists = Test-Path (Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc") }
        @{ name = "GLOBAL_EXECUTION_PROTOCOL.md"; exists = Test-Path (Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md") }
        @{ name = "agent/"; exists = Test-Path (Join-Path $KILO_GLOBAL_DIR "agent") }
        @{ name = "command/"; exists = Test-Path (Join-Path $KILO_GLOBAL_DIR "command") }
        @{ name = ".env.local"; exists = Test-Path $envLocalPath }
    )
    agentCount = (Get-ChildItem -Path (Join-Path $KILO_GLOBAL_DIR "agent\*.md") -ErrorAction SilentlyContinue).Count
    commandCount = (Get-ChildItem -Path (Join-Path $KILO_GLOBAL_DIR "command\*.md") -ErrorAction SilentlyContinue).Count
}
$manifest | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $BACKUP_DIR "backup-manifest.json") -Encoding UTF8

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  BACKUP CONCLUIDO" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host "Local: $BACKUP_DIR" -ForegroundColor Cyan
Write-Host ""