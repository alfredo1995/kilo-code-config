#Requires -Version 5.1
# Build-Setup.ps1 — Gera config.zip limpo e compila dist\KiloCode-Setup.exe (WinForms nativo)
# Uso:
#   .\Build-Setup.ps1                                 (Edicao Generica — segura para GitHub Releases)
#   .\Build-Setup.ps1 -PersonalBackupEnc backup.enc   (Edicao Pessoal — NAO PUBLIQUE NO GITHUB)

param(
    [string]$PersonalBackupEnc = ""
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$root = $PSScriptRoot
if (-not $root) { $root = (Get-Location).Path }

$configSrc = Join-Path $root "config"
if (-not (Test-Path -LiteralPath (Join-Path $configSrc "kilo.jsonc"))) {
    throw "config\kilo.jsonc nao encontrado em $root"
}

$scriptsSrc = Join-Path $root "scripts"
if (-not (Test-Path -LiteralPath (Join-Path $scriptsSrc "install.ps1"))) {
    throw "scripts\install.ps1 nao encontrado em $root"
}

# 1. Validacao sintatica de todos os scripts PowerShell
Write-Host "Validando sintaxe PowerShell de todos os scripts..." -ForegroundColor Cyan
Get-ChildItem -LiteralPath $scriptsSrc -Filter "*.ps1" -File | ForEach-Object {
    $tokens = $null
    $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$tokens, [ref]$errors) | Out-Null
    if ($errors.Count -gt 0) {
        throw ("Erro de sintaxe em {0}: {1}" -f $_.Name, ($errors | Out-String))
    }
    Write-Host "  [OK] $($_.Name)" -ForegroundColor Green
}

# 2. Gerar config.zip limpo (sem CREDENTIALS_AUDIT.md nem .env.local)
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("kilo-pkg-" + [guid]::NewGuid().ToString("N"))
$zipOut = Join-Path $root "config.zip"
try {
    New-Item -ItemType Directory -Path $tmp -Force | Out-Null
    Copy-Item -LiteralPath $configSrc -Destination (Join-Path $tmp "config") -Recurse -Force
    Copy-Item -LiteralPath $scriptsSrc -Destination (Join-Path $tmp "scripts") -Recurse -Force
    $cfgReadme = Join-Path $root "README.md"
    if (Test-Path -LiteralPath $cfgReadme) {
        Copy-Item -LiteralPath $cfgReadme -Destination (Join-Path $tmp "README.md") -Force
    }
    # Remover quaisquer arquivos sensiveis acidentais antes de empacotar
    Get-ChildItem -LiteralPath $tmp -Recurse -Force | Where-Object {
        $_.Name -match '^\.env\.local$|\.enc$|^CREDENTIALS_AUDIT\.md$'
    } | Remove-Item -Force -ErrorAction SilentlyContinue

    if (Test-Path -LiteralPath $zipOut) { Remove-Item -LiteralPath $zipOut -Force }
    Compress-Archive -Path (Join-Path $tmp "*") -DestinationPath $zipOut -CompressionLevel Optimal
    Write-Host "config.zip gerado com sucesso." -ForegroundColor Green
}
finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

# 3. Compilar KiloCodeSetup.cs -> dist\KiloCode-Setup.exe (+ SHA256)
$compileArgs = @{}
if ($PersonalBackupEnc) { $compileArgs["PersonalBackupEnc"] = $PersonalBackupEnc }
& (Join-Path $root "compile.ps1") @compileArgs

$exeName = if ($PersonalBackupEnc) { "KiloCode-Setup-Personal.exe" } else { "KiloCode-Setup.exe" }
$exePath = Join-Path (Join-Path $root "dist") $exeName
$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $exePath).Hash
$shaFile = "$exePath.sha256"
[System.IO.File]::WriteAllText($shaFile, "$hash  $exeName`r`n", (New-Object System.Text.UTF8Encoding($false)))
Write-Host "SHA256 salvo em: $shaFile" -ForegroundColor Cyan

