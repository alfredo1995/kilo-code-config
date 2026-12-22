#!/usr/bin/env pwsh
# install-kilo.ps1 — Instalação do Kilo Code com um único comando
# Prepara uma nova máquina Windows com todo o ambiente Kilo Code
#
# Uso:
#   powershell -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/USUARIO/kilo-code-config/main/scripts/install-kilo.ps1 | iex"
#
# Ou localmente:
#   .\scripts\install-kilo.ps1
#
# Custo: R$ 0,00 (apenas ferramentas e modelos gratuitos)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$KILO_GLOBAL_DIR = "$env:USERPROFILE\.config\kilo"
$REPO_URL = "https://github.com/USERNAME/kilo-code-config.git" # Atualizar com o URL real
$TEMP_DIR = "$env:TEMP\kilo-code-config-install"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE — INSTALAÇÃO ÚNICO COMANDO" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# 1. Verificar PowerShell
$psVersion = $PSVersionTable.PSVersion
if ($psVersion.Major -lt 5) {
    throw "PowerShell 5.1 ou superior é necessário."
}
Write-Host "  [OK] PowerShell $($psVersion.Major).$($psVersion.Minor)" -ForegroundColor Green

# 2. Criar diretório temporário para o repositório
if (-not (Test-Path $TEMP_DIR)) {
    New-Item -ItemType Directory -Path $TEMP_DIR -Force | Out-Null
}

# 3. Clonar ou atualizar repositório de configuração
$repoPath = "$TEMP_DIR\kilo-code-config"
if (-not (Test-Path "$repoPath\.git")) {
    Write-Host "  [INSTALANDO] Clonando repositório de configuração..." -ForegroundColor Yellow
    git clone $REPO_URL $repoPath 2>&1 | Out-Null
    Write-Host "  [OK] Repositório clonado." -ForegroundColor Green
} else {
    Write-Host "  [ATUALIZANDO] Repositório já existe. Atualizando..." -ForegroundColor Yellow
    git -C $repoPath pull origin main 2>&1 | Out-Null
    Write-Host "  [OK] Repositório atualizado." -ForegroundColor Green
}

# 4. Executar instalação completa
Write-Host "  [EXECUTANDO] Script de instalação..." -ForegroundColor Yellow
& "$repoPath\scripts\install.ps1"

# 5. Verificar instalação
Write-Host ""
Write-Host "  [VERIFICANDO] Integridade da instalação..." -ForegroundColor Yellow
& "$repoPath\scripts\doctor.ps1"

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  INSTALAÇÃO ÚNICO COMANDO CONCLUÍDA" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "O ambiente Kilo Code está pronto para uso." -ForegroundColor Cyan
Write-Host "Configure credenciais opcionais em: $KILO_GLOBAL_DIR\.env.local" -ForegroundColor Cyan
Write-Host ""
