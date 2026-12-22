#Requires -Version 5.1
# install.ps1 — Kilo Code Global Configuration Installation (v2.0)
# Instalacao completa e idempotente do ambiente Kilo Code no Windows 10/11 x64
# Requer: PowerShell 5.1+, acesso a internet (para downloads)
# Custo: R$ 0,00 (apenas ferramentas e modelos gratuitos)

param(
    [switch]$SkipDependencies,
    [switch]$SkipVSCode,
    [switch]$IncludeDocker,
    [string]$FilesystemRoot = $env:USERPROFILE
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

# UTF-8 seguro no PowerShell 5.1
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# Detectar diretorio raiz do pacote/repositorio de forma robusta
$SCRIPT_DIR = $PSScriptRoot
if (-not $SCRIPT_DIR -or -not (Test-Path -LiteralPath $SCRIPT_DIR)) {
    $SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Path
}
if (-not $SCRIPT_DIR -or -not (Test-Path -LiteralPath $SCRIPT_DIR)) {
    $SCRIPT_DIR = (Get-Location).Path
}

# Suporta execucao tanto dentro de scripts\ quanto na raiz do pacote
if (Test-Path -LiteralPath (Join-Path $SCRIPT_DIR "..\config\kilo.jsonc")) {
    $KILO_CONFIG_REPO = (Resolve-Path -LiteralPath (Join-Path $SCRIPT_DIR "..")).Path
} elseif (Test-Path -LiteralPath (Join-Path $SCRIPT_DIR "config\kilo.jsonc")) {
    $KILO_CONFIG_REPO = (Resolve-Path -LiteralPath $SCRIPT_DIR).Path
} else {
    throw "Nao foi possivel localizar a pasta 'config\kilo.jsonc' a partir de '$SCRIPT_DIR'."
}

$KILO_GLOBAL_DIR = Join-Path $env:USERPROFILE ".config\kilo"
$BACKUP_ROOT = Join-Path $KILO_GLOBAL_DIR "backups"
$LOG_FILE = Join-Path $env:TEMP ("kilo-install-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".log")

function Write-Utf8NoBom {
    param([string]$Path, [string]$Content)
    [System.IO.File]::WriteAllText($Path, $Content, $Utf8NoBom)
}

function Read-Utf8Text {
    param([string]$Path)
    return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
}

function Strip-JsonComments {
    param([string]$Json)
    # Remove comentarios // e /* */ preservando strings
    $pattern = '("(?:\\.|[^"\\])*")|//[^\r\n]*|/\*[\s\S]*?\*/'
    return [regex]::Replace($Json, $pattern, { param($m) if ($m.Groups[1].Success) { $m.Groups[1].Value } else { "" } })
}

function Refresh-Path {
    $machine = [System.Environment]::GetEnvironmentVariable("Path", "Machine")
    $user = [System.Environment]::GetEnvironmentVariable("Path", "User")
    $env:PATH = ($machine, $user | Where-Object { $_ }) -join ";"
}

function Write-Log {
    param([string]$Message, [string]$Color = "Gray")
    $line = "[{0}] {1}" -f (Get-Date -Format "HH:mm:ss"), $Message
    Write-Host $line -ForegroundColor $Color
    try { Add-Content -LiteralPath $LOG_FILE -Value $line -Encoding UTF8 } catch {}
}

function Invoke-Safe {
    param([ScriptBlock]$ScriptBlock, [string]$StepName, [switch]$Optional)
    try {
        Write-Log "[ETAPA] $StepName..." "Yellow"
        & $ScriptBlock
        Write-Log "[OK] $StepName concluido." "Green"
    }
    catch {
        $errMsg = $_.Exception.Message
        if ($Optional) {
            Write-Log "[AVISO] Falha opcional em $StepName`: $errMsg" "Yellow"
        } else {
            Write-Log "[ERRO] Falha em $StepName`: $errMsg" "Red"
            throw
        }
    }
}

function Install-WingetPackage {
    param([string]$PackageId, [string]$DisplayName)
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw "winget nao encontrado. Instale o App Installer na Microsoft Store ou instale $DisplayName manualmente."
    }
    Write-Log "  Instalando $DisplayName ($PackageId) via winget..." "Cyan"
    $proc = Start-Process -FilePath "winget" -ArgumentList @("install", "--id", $PackageId, "-e", "--silent", "--accept-package-agreements", "--accept-source-agreements") -Wait -PassThru -NoNewWindow
    # 0 = sucesso, -1978335189 = ja instalado
    if ($proc.ExitCode -ne 0 -and $proc.ExitCode -ne -1978335189) {
        throw "winget retornou codigo $($proc.ExitCode) ao instalar $DisplayName."
    }
    Refresh-Path
}

Write-Log "========================================" "Cyan"
Write-Log "  KILO CODE SETUP 2.0 - INSTALACAO" "Cyan"
Write-Log "  Origem: $KILO_CONFIG_REPO" "Cyan"
Write-Log "  Destino: $KILO_GLOBAL_DIR" "Cyan"
Write-Log "========================================" "Cyan"

# 1. Verificar PowerShell e arquitetura
Invoke-Safe -StepName "Verificar pre-requisitos" -ScriptBlock {
    $psVersion = $PSVersionTable.PSVersion
    if ($psVersion.Major -lt 5 -or ($psVersion.Major -eq 5 -and $psVersion.Minor -lt 1)) {
        throw "PowerShell 5.1 ou superior e necessario. Versao atual: $psVersion"
    }
    if (-not [Environment]::Is64BitOperatingSystem) {
        throw "Sistema operacional 64 bits (x64) e obrigatorio."
    }
    Write-Log "  PowerShell $($psVersion.Major).$($psVersion.Minor) | x64 OK"
}

# 2. Backup de seguranca caso ja exista instalacao
$rollbackBackup = $null
if (Test-Path -LiteralPath (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc")) {
    Invoke-Safe -StepName "Backup automatico da configuracao existente" -Optional -ScriptBlock {
        $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
        $rollbackBackup = Join-Path $BACKUP_ROOT "pre-install-$stamp"
        New-Item -ItemType Directory -Path $rollbackBackup -Force | Out-Null
        foreach ($item in @("kilo.jsonc", "model-selection.jsonc", "GLOBAL_EXECUTION_PROTOCOL.md", "agent", "command")) {
            $src = Join-Path $KILO_GLOBAL_DIR $item
            if (Test-Path -LiteralPath $src) {
                Copy-Item -LiteralPath $src -Destination (Join-Path $rollbackBackup $item) -Recurse -Force
            }
        }
        Write-Log "  Backup salvo em: $rollbackBackup"
    }
}

# 3. Criar diretorio global
Invoke-Safe -StepName "Criar diretorio global Kilo" -ScriptBlock {
    foreach ($sub in @($KILO_GLOBAL_DIR, (Join-Path $KILO_GLOBAL_DIR "agent"), (Join-Path $KILO_GLOBAL_DIR "command"), $BACKUP_ROOT)) {
        if (-not (Test-Path -LiteralPath $sub)) {
            New-Item -ItemType Directory -Path $sub -Force | Out-Null
        }
    }
}

# 4. Copiar configuracoes globais (com rollback em caso de erro)
Invoke-Safe -StepName "Copiar configuracoes globais" -ScriptBlock {
    try {
        # kilo.jsonc — ajustar Filesystem MCP para usar $FilesystemRoot (menor privilegio)
        $kiloRaw = Read-Utf8Text (Join-Path $KILO_CONFIG_REPO "config\kilo.jsonc")
        $kiloObj = (Strip-JsonComments $kiloRaw) | ConvertFrom-Json
        if ($kiloObj.mcp -and $kiloObj.mcp.filesystem -and $kiloObj.mcp.filesystem.command) {
            $cmds = @($kiloObj.mcp.filesystem.command)
            if ($cmds.Count -ge 1) {
                $cmds[$cmds.Count - 1] = $FilesystemRoot
                $kiloObj.mcp.filesystem.command = $cmds
            }
        }
        Write-Utf8NoBom (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc") ($kiloObj | ConvertTo-Json -Depth 12)

        # Protocolo — substituir referencia fixa de usuario pelo diretorio real
        $protoPath = Join-Path $KILO_CONFIG_REPO "config\GLOBAL_EXECUTION_PROTOCOL.md"
        if (Test-Path -LiteralPath $protoPath) {
            $protoText = Read-Utf8Text $protoPath
            $protoText = $protoText.Replace('C:\Users\7\.config\kilo', $KILO_GLOBAL_DIR)
            Write-Utf8NoBom (Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md") $protoText
        }

        # model-selection.jsonc
        $msPath = Join-Path $KILO_CONFIG_REPO "config\model-selection.jsonc"
        if (Test-Path -LiteralPath $msPath) {
            Copy-Item -LiteralPath $msPath -Destination (Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc") -Force
        }

        # Agentes (sem -LiteralPath com curinga!)
        $agentSource = Join-Path $KILO_CONFIG_REPO "config\agent"
        if (Test-Path -LiteralPath $agentSource) {
            Get-ChildItem -LiteralPath $agentSource -Filter "*.md" -File | ForEach-Object {
                Copy-Item -LiteralPath $_.FullName -Destination (Join-Path (Join-Path $KILO_GLOBAL_DIR "agent") $_.Name) -Force
            }
        }

        # Comandos (sem -LiteralPath com curinga!)
        $commandSource = Join-Path $KILO_CONFIG_REPO "config\command"
        if (Test-Path -LiteralPath $commandSource) {
            Get-ChildItem -LiteralPath $commandSource -Filter "*.md" -File | ForEach-Object {
                Copy-Item -LiteralPath $_.FullName -Destination (Join-Path (Join-Path $KILO_GLOBAL_DIR "command") $_.Name) -Force
            }
        }
    }
    catch {
        if ($rollbackBackup -and (Test-Path -LiteralPath $rollbackBackup)) {
            Write-Log "  Executando rollback automatico a partir de $rollbackBackup..." "Yellow"
            foreach ($item in @("kilo.jsonc", "model-selection.jsonc", "GLOBAL_EXECUTION_PROTOCOL.md")) {
                $bItem = Join-Path $rollbackBackup $item
                if (Test-Path -LiteralPath $bItem) {
                    Copy-Item -LiteralPath $bItem -Destination (Join-Path $KILO_GLOBAL_DIR $item) -Force
                }
            }
        }
        throw
    }
}

# 5. Dependencias (Node.js, Git, GitHub CLI, Python, Wrangler, Docker opcional)
if (-not $SkipDependencies) {
    Invoke-Safe -StepName "Verificar/instalar Node.js LTS" -ScriptBlock {
        if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
            Install-WingetPackage -PackageId "OpenJS.NodeJS.LTS" -DisplayName "Node.js LTS"
        } else {
            Write-Log "  Node.js ja instalado: $(& node --version 2>$null)"
        }
        if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
            throw "npm nao encontrado no PATH apos verificar Node.js."
        }
    }

    Invoke-Safe -StepName "Verificar/instalar Git" -ScriptBlock {
        if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
            Install-WingetPackage -PackageId "Git.Git" -DisplayName "Git"
        } else {
            Write-Log "  Git ja instalado: $(& git --version 2>$null)"
        }
    }

    Invoke-Safe -StepName "Verificar/instalar GitHub CLI" -Optional -ScriptBlock {
        if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
            Install-WingetPackage -PackageId "GitHub.cli" -DisplayName "GitHub CLI"
        } else {
            Write-Log "  GitHub CLI ja instalado: $(& gh --version 2>$null | Select-Object -First 1)"
        }
    }

    Invoke-Safe -StepName "Verificar/instalar Python 3" -Optional -ScriptBlock {
        if (-not (Get-Command python -ErrorAction SilentlyContinue)) {
            Install-WingetPackage -PackageId "Python.Python.3.12" -DisplayName "Python 3.12"
        } else {
            Write-Log "  Python ja instalado: $(& python --version 2>$null)"
        }
    }

    Invoke-Safe -StepName "Verificar/instalar Wrangler" -Optional -ScriptBlock {
        if (-not (Get-Command wrangler -ErrorAction SilentlyContinue)) {
            Write-Log "  Instalando wrangler globalmente via npm..."
            & npm install -g wrangler --no-audit --no-fund 2>&1 | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "npm install -g wrangler falhou (exit $LASTEXITCODE)." }
        } else {
            Write-Log "  Wrangler ja instalado: $(& wrangler --version 2>$null | Select-Object -First 1)"
        }
    }

    if ($IncludeDocker) {
        Invoke-Safe -StepName "Verificar/instalar Docker Desktop" -Optional -ScriptBlock {
            if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
                Install-WingetPackage -PackageId "Docker.DockerDesktop" -DisplayName "Docker Desktop"
            } else {
                Write-Log "  Docker ja instalado."
            }
        }
    }
}

# 6. Validar kilo.jsonc, agentes e comandos (sintaxe corrigida sem -Join em Select-Object)
Invoke-Safe -StepName "Validar configuracao MCP, agentes e comandos" -ScriptBlock {
    $kiloJsonc = (Strip-JsonComments (Read-Utf8Text (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc"))) | ConvertFrom-Json
    $mcpNames = @($kiloJsonc.mcp.PSObject.Properties | ForEach-Object { $_.Name })
    Write-Log ("  MCP servers configurados ({0}): {1}" -f $mcpNames.Count, ($mcpNames -join ", "))

    $agentCount = @(Get-ChildItem -LiteralPath (Join-Path $KILO_GLOBAL_DIR "agent") -Filter "*.md" -File -ErrorAction SilentlyContinue).Count
    $commandCount = @(Get-ChildItem -LiteralPath (Join-Path $KILO_GLOBAL_DIR "command") -Filter "*.md" -File -ErrorAction SilentlyContinue).Count
    Write-Log "  $agentCount agentes especializados instalados."
    Write-Log "  $commandCount comandos globais instalados."
}

# 7. Criar template .env.example
Invoke-Safe -StepName "Criar template .env.example" -ScriptBlock {
    $envExample = @"
# Kilo Code Environment Variables
# Copie para .env.local e preencha suas credenciais localmente
# NUNCA commite credenciais reais no Git

GITHUB_TOKEN=
POSTGRES_CONNECTION_STRING=
GDRIVE_CREDENTIALS=
BRAVE_API_KEY=
"@
    Write-Utf8NoBom (Join-Path $KILO_GLOBAL_DIR ".env.example") $envExample
}

# 8. Configurar perfil PowerShell (idempotente)
Invoke-Safe -StepName "Configurar perfil PowerShell" -ScriptBlock {
    $profilePath = $PROFILE.CurrentUserCurrentHost
    if (-not $profilePath) {
        $profilePath = Join-Path ([Environment]::GetFolderPath("MyDocuments")) "WindowsPowerShell\Microsoft.PowerShell_profile.ps1"
    }
    $profileDir = Split-Path -Parent $profilePath
    if (-not (Test-Path -LiteralPath $profileDir)) {
        New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
    }
    $marker = "# Kilo Code Global Configuration"
    $block = "`r`n$marker`r`n`$env:KILO_GLOBAL_CONFIG = `"$KILO_GLOBAL_DIR`"`r`n"
    if (-not (Test-Path -LiteralPath $profilePath)) {
        Write-Utf8NoBom $profilePath ($block.TrimStart())
    } else {
        $existing = Read-Utf8Text $profilePath
        if ($existing -notmatch [regex]::Escape($marker)) {
            [System.IO.File]::AppendAllText($profilePath, $block, $Utf8NoBom)
        }
    }
}

# 9. Instalar VS Code, extensao kilocode.kilo-code e settings.json via install-kilo.ps1
if (-not $SkipVSCode) {
    $installKilo = Join-Path $SCRIPT_DIR "install-kilo.ps1"
    if (Test-Path -LiteralPath $installKilo) {
        & $installKilo
    } else {
        Invoke-Safe -StepName "Instalar VS Code e extensao Kilo Code" -Optional -ScriptBlock {
            if (-not (Get-Command code -ErrorAction SilentlyContinue)) {
                Install-WingetPackage -PackageId "Microsoft.VisualStudioCode" -DisplayName "Visual Studio Code"
            }
            $extList = @(& code --list-extensions 2>$null)
            if ($extList -notcontains "kilocode.kilo-code") {
                & code --install-extension kilocode.kilo-code --force 2>&1 | Out-Null
            }
        }
    }
}

Write-Log "========================================" "Green"
Write-Log "  INSTALACAO CONCLUIDA COM SUCESSO" "Green"
Write-Log "  Log: $LOG_FILE" "Cyan"
Write-Log "========================================" "Green"