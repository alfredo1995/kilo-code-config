#!/usr/bin/env pwsh
# install.ps1 — Kilo Code Global Configuration Installation
# Instala completa do ambiente Kilo Code em uma nova máquina Windows
# Requer: PowerShell 5.1+, acesso à internet, conta GitHub (para repositório privado)
# Custo: R$ 0,00 (apenas ferramentas e modelos gratuitos)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Definition
$KILO_GLOBAL_DIR = "$env:USERPROFILE\.config\kilo"
$KILO_CONFIG_REPO = Split-Path -Parent $PSScriptRoot

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE GLOBAL CONFIGURATION INSTALL" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Função para executar com tratamento de erro
function Invoke-Safe {
    param([ScriptBlock]$ScriptBlock, [string]$StepName)
    try {
        Write-Host "  [INSTALANDO] $StepName..." -ForegroundColor Yellow
        & $ScriptBlock
        Write-Host "  [OK] $StepName concluído." -ForegroundColor Green
    }
    catch {
        $errMsg = $_.Exception.Message
        Write-Host ("  [ERRO] Falha em " + $StepName + ": " + $errMsg) -ForegroundColor Red
        throw
    }
}

# 1. Verificar PowerShell
Invoke-Safe {
    $psVersion = $PSVersionTable.PSVersion
    if ($psVersion.Major -lt 5) {
        throw "PowerShell 5.1 ou superior é necessário. Versão atual: $psVersion"
    }
    Write-Host "    PowerShell $($psVersion.Major).$($psVersion.Minor) detectado."
} -StepName "Verificar PowerShell"

# 2. Criar diretório de configuração global
Invoke-Safe {
    if (-not (Test-Path $KILO_GLOBAL_DIR)) {
        New-Item -ItemType Directory -Path $KILO_GLOBAL_DIR -Force | Out-Null
    }
    Write-Host "    Diretório: $KILO_GLOBAL_DIR"
} -StepName "Criar diretório global Kilo"

# 3. Copiar configurações do repositório
Invoke-Safe {
    # Copiar kilo.jsonc
    Copy-Item -LiteralPath "$KILO_CONFIG_REPO\config\kilo.jsonc" -Destination "$KILO_GLOBAL_DIR\kilo.jsonc" -Force
    # Copiar protocolo
    Copy-Item -LiteralPath "$KILO_CONFIG_REPO\config\GLOBAL_EXECUTION_PROTOCOL.md" -Destination "$KILO_GLOBAL_DIR\GLOBAL_EXECUTION_PROTOCOL.md" -Force
    # Copiar agentes
    if (Test-Path "$KILO_CONFIG_REPO\config\agent") {
        Copy-Item -LiteralPath "$KILO_CONFIG_REPO\config\agent\*" -Destination "$KILO_GLOBAL_DIR\agent\" -Recurse -Force
    }
    # Copiar comandos
    if (Test-Path "$KILO_CONFIG_REPO\config\command") {
        Copy-Item -LiteralPath "$KILO_CONFIG_REPO\config\command\*" -Destination "$KILO_GLOBAL_DIR\command\" -Recurse -Force
    }
    Write-Host "    Configurações copiadas do repositório."
} -StepName "Copiar configurações globais"

# 4. Instalar Node.js e npm (se necessário)
Invoke-Safe {
    $nodeExists = Get-Command node -ErrorAction SilentlyContinue
    if (-not $nodeExists) {
        Write-Host "    Node.js não encontrado. Instalando via winget..." -ForegroundColor Yellow
        winget install OpenJS.NodeJS.LTS --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
    } else {
        Write-Host "    Node.js $($nodeExists.Source) já instalado."
    }
    $npmExists = Get-Command npm -ErrorAction SilentlyContinue
    if (-not $npmExists) {
        throw "npm não disponível após instalação do Node.js."
    }
    Write-Host "    npm $(& npm --version 2>$null) disponível."
} -StepName "Verificar/instalar Node.js e npm"

# 5. Instalar Git (se necessário)
Invoke-Safe {
    $gitExists = Get-Command git -ErrorAction SilentlyContinue
    if (-not $gitExists) {
        Write-Host "    Git não encontrado. Instalando via winget..." -ForegroundColor Yellow
        winget install Git.Git --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
    } else {
        Write-Host "    Git $(& git --version 2>$null) já instalado."
    }
} -StepName "Verificar/instalar Git"

# 6. Instalar GitHub CLI (se necessário)
Invoke-Safe {
    $ghExists = Get-Command gh -ErrorAction SilentlyContinue
    if (-not $ghExists) {
        Write-Host "    GitHub CLI não encontrado. Instalando via winget..." -ForegroundColor Yellow
        winget install GitHub.cli --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
    } else {
        Write-Host "    GitHub CLI já instalado."
    }
} -StepName "Verificar/instalar GitHub CLI"

# 7. Configurar MCP servers no kilo.jsonc
Invoke-Safe {
    $kiloJsonc = Get-Content -LiteralPath "$KILO_GLOBAL_DIR\kilo.jsonc" -Raw | ConvertFrom-Json
    Write-Host "    MCP servers configurados: $($kiloJsonc.mcp | Get-Member | Where-Object { $_.MemberType -eq 'NoteProperty' } | Select-Object -ExpandProperty Name) -join ', ')"
} -StepName "Validar configuração MCP"

# 8. Verificar agentes
Invoke-Safe {
    $agentCount = (Get-ChildItem -Path "$KILO_GLOBAL_DIR\agent\*.md" -ErrorAction SilentlyContinue).Count
    Write-Host "    $agentCount agentes especializados instalados."
} -StepName "Validar agentes"

# 9. Verificar comandos
Invoke-Safe {
    $commandCount = (Get-ChildItem -Path "$KILO_GLOBAL_DIR\command\*.md" -ErrorAction SilentlyContinue).Count
    Write-Host "    $commandCount comandos globais instalados."
} -StepName "Validar comandos"

# 10. Criar .env de exemplo para credenciais
Invoke-Safe {
    $envExample = @"
# Kilo Code Environment Variables
# Copie este arquivo para .env.local e preencha com suas credenciais
# NUNCA commite credenciais reais no Git

# GitHub MCP (opcional - para operações autenticadas)
# GITHUB_TOKEN=seu_personal_access_token

# PostgreSQL MCP (opcional - para banco remoto)
# POSTGRES_CONNECTION_STRING=postgresql://user:pass@host:5432/db

# Google Drive MCP (opcional - para integração Google Drive)
# GDRIVE_CREDENTIALS=caminho_para_credenciais_oauth2

# Brave Search MCP (opcional - para busca web)
# BRAVE_API_KEY=sua_chave_brave

# SQLite, Filesystem, Playwright, Chrome DevTools, Context7, Docker
# não requerem variáveis de ambiente adicionais
"@
    Set-Content -LiteralPath "$KILO_GLOBAL_DIR\.env.example" -Value $envExample -Encoding UTF8
    Write-Host "    .env.example criado em $KILO_GLOBAL_DIR"
} -StepName "Criar template de variáveis de ambiente"

# 11. Configurar perfil do PowerShell para carregar configuração global
Invoke-Safe {
    $profilePath = "$env:USERPROFILE\Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1"
    $profileDir = Split-Path -Parent $profilePath
    if (-not (Test-Path $profileDir)) {
        New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
    }
    $profileContent = @"
# Kilo Code Global Configuration
# Carrega variáveis e caminhos globais do Kilo Code
$env:KILO_GLOBAL_CONFIG = "$KILO_GLOBAL_DIR"
"@
    if (-not (Test-Path $profilePath)) {
        Set-Content -LiteralPath $profilePath -Value $profileContent -Encoding UTF8
    } else {
        $existing = Get-Content -LiteralPath $profilePath -Raw
        if ($existing -notmatch "Kilo Code Global Configuration") {
            Add-Content -LiteralPath $profilePath -Value "`n$profileContent" -Encoding UTF8
        }
    }
    Write-Host "    Perfil do PowerShell configurado."
} -StepName "Configurar perfil PowerShell"

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  INSTALAÇÃO CONCLUÍDA COM SUCESSO" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "Próximos passos:" -ForegroundColor Cyan
Write-Host "  1. Reinicie o PowerShell ou o VS Code para carregar o perfil"
Write-Host "  2. Configure variáveis de ambiente necessárias em $KILO_GLOBAL_DIR\.env.local"
Write-Host "  3. Para autenticação GitHub: gh auth login"
Write-Host "  4. Valide a instalação executando: .\doctor.ps1"
Write-Host ""


