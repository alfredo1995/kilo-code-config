#Requires -Version 5.1
# compile.ps1 — Compila o instalador grafico KiloCode-Setup.exe sem caminhos fixos

param(
    [string]$PersonalBackupEnc = ""
)

$ErrorActionPreference = "Stop"

$root = $PSScriptRoot
if (-not $root) { $root = (Get-Location).Path }

$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$src = Join-Path $root "KiloCodeSetup.cs"
$zip = Join-Path $root "config.zip"
$outDir = Join-Path $root "dist"
$outExe = if ($PersonalBackupEnc) { Join-Path $outDir "KiloCode-Setup-Personal.exe" } else { Join-Path $outDir "KiloCode-Setup.exe" }

if (-not (Test-Path -LiteralPath $csc)) { throw "Compilador .NET Framework x64 nao encontrado: $csc" }
if (-not (Test-Path -LiteralPath $zip)) { throw "config.zip nao encontrado em $zip" }
if (-not (Test-Path -LiteralPath $src)) { throw "Arquivo fonte nao encontrado em $src" }

New-Item -ItemType Directory -Force -Path $outDir | Out-Null

$cscArgs = @(
    "/nologo",
    "/target:winexe",
    "/platform:x64",
    "/out:$outExe",
    "/resource:$zip,config.zip",
    "/reference:System.IO.Compression.dll",
    "/reference:System.IO.Compression.FileSystem.dll",
    "/reference:System.Windows.Forms.dll",
    "/reference:System.Drawing.dll"
)

if ($PersonalBackupEnc) {
    if (-not (Test-Path -LiteralPath $PersonalBackupEnc)) {
        throw "Backup criptografado nao encontrado: $PersonalBackupEnc"
    }
    $cscArgs += "/resource:$PersonalBackupEnc,backup.enc"
    Write-Host "Compilando EDICAO PESSOAL (com backup.enc embutido — NAO PUBLIQUE NO GITHUB)!" -ForegroundColor Yellow
}

$cscArgs += $src
Write-Host "Compilando $src -> $outExe" -ForegroundColor Cyan
& $csc @cscArgs
if ($LASTEXITCODE -ne 0) { throw "Falha na compilacao (exit code: $LASTEXITCODE)" }

$hash = Get-FileHash -Algorithm SHA256 -LiteralPath $outExe
Write-Host "Compilacao concluida!" -ForegroundColor Green
Write-Host ("SHA256: {0}" -f $hash.Hash) -ForegroundColor Cyan