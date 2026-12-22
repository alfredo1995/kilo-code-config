#!/usr/bin/env pwsh
# install-kilo.ps1 — Instalacao do VS Code e extensao Kilo Code
# Instala VS Code e a extensao kilocode.kilo-code

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE VS CODE EXTENSION INSTALL" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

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

# 1. Instalar VS Code
Invoke-Safe {
    $codeExists = Get-Command code -ErrorAction SilentlyContinue
    if (-not $codeExists) {
        Write-Host "    VS Code nao encontrado. Instalando via winget..." -ForegroundColor Yellow
        winget install Microsoft.VisualStudioCode --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
        # Recarregar PATH
        $env:PATH = [System.Environment]::GetEnvironmentVariable("PATH","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("PATH","User")
    } else {
        Write-Host "    VS Code ja instalado: $(& code --version 2>$null | Select-Object -First 1)"
    }
} -StepName "Verificar/instalar VS Code"

# 2. Instalar extensao Kilo Code
Invoke-Safe {
    $extInstalled = $false
    try {
        $extList = code --list-extensions 2>$null
        $extInstalled = $extList -match "kilocode.kilo-code"
    } catch {}

    if (-not $extInstalled) {
        Write-Host "    Instalando extensao Kilo Code..." -ForegroundColor Yellow
        code --install-extension kilocode.kilo-code --force 2>&1 | Out-Null
        Write-Host "    Extensao instalada."
    } else {
        Write-Host "    Extensao Kilo Code ja instalada."
    }
} -StepName "Instalar extensao Kilo Code"

# 3. Configurar settings.json do VS Code para Kilo Code
Invoke-Safe {
    $settingsPath = Join-Path $env:APPDATA "Code\User\settings.json"
    $settingsDir = Split-Path -Parent $settingsPath
    if (-not (Test-Path $settingsDir)) {
        New-Item -ItemType Directory -Path $settingsDir -Force | Out-Null
    }

    $kiloSettings = @{
        "kilo-code.new.autoApprove.enabled" = $true
        "kilo-code.new.browserAutomation.enabled" = $false
        "kilo-code.new.experimental.browserAutomation" = $false
        "kilo-code.new.browserAutomation.headless" = $true
        "kilo-code.new.agentWorkStyle" = "skipped"
        "terminal.integrated.commandsToSkipShell" = @(
            "kilo-code.new.agentManagerOpen",
            "kilo-code.new.agentManager.showTerminal",
            "kilo-code.new.agentManager.previousTerminal",
            "kilo-code.new.agentManager.nextTerminal"
        )
    }

    if (Test-Path $settingsPath) {
        $existing = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json
        foreach ($key in $kiloSettings.Keys) {
            $existing.$key = $kiloSettings[$key]
        }
        $existing | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $settingsPath -Encoding UTF8
    } else {
        $kiloSettings | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $settingsPath -Encoding UTF8
    }
    Write-Host "    Settings do VS Code configurados para Kilo Code."
} -StepName "Configurar settings.json do VS Code"

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  INSTALACAO KILO CODE CONCLUIDA" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""