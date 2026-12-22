#!/usr/bin/env pwsh
# install.ps1 — Kilo Code Global Configuration Installation
# Instalação completa do ambiente Kilo Code em uma nova máquina Windows
# Requer: PowerShell 5.1+, acesso à internet, conta GitHub (para repositório privado)
# Custo: R$ 0,00 (apenas ferramentas e modelos gratuitos)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

# Detectar diretório do script de forma robusta
$SCRIPT_DIR = $PSScriptRoot
if (-not $SCRIPT_DIR -or (-not (Test-Path $SCRIPT_DIR))) {
    $SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Definition
}
if (-not $SCRIPT_DIR -or (-not (Test-Path $SCRIPT_DIR))) {
    $SCRIPT_DIR = (Get-Location).Path
}

$KILO_GLOBAL_DIR = Join-Path $env:USERPROFILE ".config\kilo"
$KILO_CONFIG_REPO = $SCRIPT_DIR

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
        Write-Host "  [OK] $StepName concluido." -ForegroundColor Green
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
        throw "PowerShell 5.1 ou superior e necessario. Versao atual: $psVersion"
    }
    Write-Host "    PowerShell $($psVersion.Major).$($psVersion.Minor) detectado."
} -StepName "Verificar PowerShell"

# 2. Criar diretório de configuração global
Invoke-Safe {
    if (-not (Test-Path $KILO_GLOBAL_DIR)) {
        New-Item -ItemType Directory -Path $KILO_GLOBAL_DIR -Force | Out-Null
    }
    Write-Host "    Diretorio: $KILO_GLOBAL_DIR"
} -StepName "Criar diretorio global Kilo"

# 3. Copiar configurações do repositório
Invoke-Safe {
    # Copiar kilo.jsonc
    Copy-Item -LiteralPath (Join-Path $KILO_CONFIG_REPO "config\kilo.jsonc") -Destination (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc") -Force
    # Copiar protocolo
    Copy-Item -LiteralPath (Join-Path $KILO_CONFIG_REPO "config\GLOBAL_EXECUTION_PROTOCOL.md") -Destination (Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md") -Force
    # Copiar model-selection.jsonc
    if (Test-Path (Join-Path $KILO_CONFIG_REPO "config\model-selection.jsonc")) {
        Copy-Item -LiteralPath (Join-Path $KILO_CONFIG_REPO "config\model-selection.jsonc") -Destination (Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc") -Force
    }
    # Copiar agentes
    $agentSource = Join-Path $KILO_CONFIG_REPO "config\agent"
    if (Test-Path $agentSource) {
        $agentDest = Join-Path $KILO_GLOBAL_DIR "agent"
        if (-not (Test-Path $agentDest)) {
            New-Item -ItemType Directory -Path $agentDest -Force | Out-Null
        }
        Copy-Item -Path (Join-Path $agentSource "*") -Destination $agentDest -Recurse -Force
    }
    # Copiar comandos
    $commandSource = Join-Path $KILO_CONFIG_REPO "config\command"
    if (Test-Path $commandSource) {
        $commandDest = Join-Path $KILO_GLOBAL_DIR "command"
        if (-not (Test-Path $commandDest)) {
            New-Item -ItemType Directory -Path $commandDest -Force | Out-Null
        }
        Copy-Item -Path (Join-Path $commandSource "*") -Destination $commandDest -Recurse -Force
    }
    Write-Host "    Configuracoes copiadas do repositorio."
} -StepName "Copiar configuracoes globais"

# 4. Instalar Node.js e npm (se necessário)
Invoke-Safe {
    $nodeExists = Get-Command node -ErrorAction SilentlyContinue
    if (-not $nodeExists) {
        Write-Host "    Node.js nao encontrado. Instalando via winget..." -ForegroundColor Yellow
        winget install OpenJS.NodeJS.LTS --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
        # Recarregar PATH
        $env:PATH = [System.Environment]::GetEnvironmentVariable("PATH","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("PATH","User")
    } else {
        Write-Host "    Node.js $($nodeExists.Source) ja instalado."
    }
    $npmExists = Get-Command npm -ErrorAction SilentlyContinue
    if (-not $npmExists) {
        throw "npm nao disponivel apos instalacao do Node.js."
    }
    Write-Host "    npm $(& npm --version 2>$null) disponivel."
} -StepName "Verificar/instalar Node.js e npm"

# 5. Instalar Git (se necessário)
Invoke-Safe {
    $gitExists = Get-Command git -ErrorAction SilentlyContinue
    if (-not $gitExists) {
        Write-Host "    Git nao encontrado. Instalando via winget..." -ForegroundColor Yellow
        winget install Git.Git --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
        $env:PATH = [System.Environment]::GetEnvironmentVariable("PATH","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("PATH","User")
    } else {
        Write-Host "    Git $(& git --version 2>$null) ja instalado."
    }
} -StepName "Verificar/instalar Git"

# 6. Instalar GitHub CLI (se necessário)
Invoke-Safe {
    $ghExists = Get-Command gh -ErrorAction SilentlyContinue
    if (-not $ghExists) {
        Write-Host "    GitHub CLI nao encontrado. Instalando via winget..." -ForegroundColor Yellow
        winget install GitHub.cli --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
        $env:PATH = [System.Environment]::GetEnvironmentVariable("PATH","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("PATH","User")
    } else {
        Write-Host "    GitHub CLI ja instalado."
    }
} -StepName "Verificar/instalar GitHub CLI"

# 7. Instalar Wrangler (se necessário)
Invoke-Safe {
    $wranglerExists = Get-Command wrangler -ErrorAction SilentlyContinue
    if (-not $wranglerExists) {
        Write-Host "    Wrangler nao encontrado. Instalando via npm..." -ForegroundColor Yellow
        npm install -g wrangler 2>&1 | Out-Null
    } else {
        Write-Host "    Wrangler ja instalado."
    }
} -StepName "Verificar/instalar Wrangler"

# 8. Configurar MCP servers no kilo.jsonc
Invoke-Safe {
    $kiloJsonc = Get-Content -LiteralPath (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc") -Raw | ConvertFrom-Json
    $mcpNames = $kiloJsonc.mcp | Get-Member | Where-Object { $_.MemberType -eq 'NoteProperty' } | Select-Object -ExpandProperty Name
    Write-Host "    MCP servers configurados: $($mcpNames -join ', ')"
} -StepName "Validar configuracao MCP"

# 9. Verificar agentes
Invoke-Safe {
    $agentCount = (Get-ChildItem -Path (Join-Path $KILO_GLOBAL_DIR "agent\*.md") -ErrorAction SilentlyContinue).Count
    Write-Host "    $agentCount agentes especializados instalados."
} -StepName "Validar agentes"

# 10. Verificar comandos
Invoke-Safe {
    $commandCount = (Get-ChildItem -Path (Join-Path $KILO_GLOBAL_DIR "command\*.md") -ErrorAction SilentlyContinue).Count
    Write-Host "    $commandCount comandos globais instalados."
} -StepName "Validar comandos"

# 11. Criar .env de exemplo para credenciais
Invoke-Safe {
    $envExample = @"
# Kilo Code Environment Variables
# Copie este arquivo para .env.local e preencha com suas credenciais
# NUNCA commite credenciais reais no Git

# GitHub MCP (opcional - para operacoes autenticadas)
# GITHUB_TOKEN=seu_personal_access_token

# PostgreSQL MCP (opcional - para banco remoto)
# POSTGRES_CONNECTION_STRING=postgresql://user:pass@host:5432/db

# Google Drive MCP (opcional - para integracao Google Drive)
# GDRIVE_CREDENTIALS=caminho_para_credenciais_oauth2

# Brave Search MCP (opcional - para busca web)
# BRAVE_API_KEY=sua_chave_brave

# SQLite, Filesystem, Playwright, Chrome DevTools, Context7, Docker
# nao requerem variaveis de ambiente adicionais
"@
    Set-Content -LiteralPath (Join-Path $KILO_GLOBAL_DIR ".env.example") -Value $envExample -Encoding UTF8
    Write-Host "    .env.example criado em $KILO_GLOBAL_DIR"
} -StepName "Criar template de variaveis de ambiente"

# 12. Configurar perfil do PowerShell para carregar configuração global
Invoke-Safe {
    $profilePath = Join-Path $env:USERPROFILE "Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1"
    $profileDir = Split-Path -Parent $profilePath
    if (-not (Test-Path $profileDir)) {
        New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
    }
    $profileContent = @"
# Kilo Code Global Configuration
# Carrega variaveis e caminhos globais do Kilo Code
`$env:KILO_GLOBAL_CONFIG = "$KILO_GLOBAL_DIR"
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

# 13. Instalar VS Code e extensão Kilo Code (se necessário)
Invoke-Safe {
    $codeExists = Get-Command code -ErrorAction SilentlyContinue
    if (-not $codeExists) {
        Write-Host "    VS Code nao encontrado. Instalando via winget..." -ForegroundColor Yellow
        winget install Microsoft.VisualStudioCode --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
        $env:PATH = [System.Environment]::GetEnvironmentVariable("PATH","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("PATH","User")
    } else {
        Write-Host "    VS Code ja instalado."
    }
    
    # Instalar extensão Kilo Code
    $extInstalled = code --list-extensions 2>$null | Select-String "kilocode.kilo-code"
    if (-not $extInstalled) {
        Write-Host "    Instalando extensao Kilo Code..." -ForegroundColor Yellow
        code --install-extension kilocode.kilo-code --force 2>&1 | Out-Null
    } else {
        Write-Host "    Extensao Kilo Code ja instalada."
    }
} -StepName "Verificar/instalar VS Code e extensao Kilo Code"

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  INSTALACAO CONCLUIDA COM SUCESSO" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "Proximos passos:" -ForegroundColor Cyan
Write-Host "  1. Reinicie o PowerShell ou o VS Code para carregar o perfil"
Write-Host "  2. Configure variaveis de ambiente necessarias em $KILO_GLOBAL_DIR\.env.local"
Write-Host "  3. Para autenticacao GitHub: gh auth login"
Write-Host "  4. Valide a instalacao executando: .\doctor.ps1"
Write-Host ""