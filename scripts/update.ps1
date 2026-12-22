#Requires -Version 5.1
# update.ps1 — Atualizacao segura e idempotente das configuracoes globais do Kilo Code (v2.0)

param(
    [string]$FilesystemRoot = $env:USERPROFILE
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$SCRIPT_DIR = $PSScriptRoot
if (-not $SCRIPT_DIR) { $SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Path }
if (Test-Path -LiteralPath (Join-Path $SCRIPT_DIR "..\config\kilo.jsonc")) {
    $KILO_CONFIG_REPO = (Resolve-Path -LiteralPath (Join-Path $SCRIPT_DIR "..")).Path
} elseif (Test-Path -LiteralPath (Join-Path $SCRIPT_DIR "config\kilo.jsonc")) {
    $KILO_CONFIG_REPO = (Resolve-Path -LiteralPath $SCRIPT_DIR).Path
} else {
    throw "config\kilo.jsonc nao encontrado a partir de '$SCRIPT_DIR'."
}

$KILO_GLOBAL_DIR = Join-Path $env:USERPROFILE ".config\kilo"
$BACKUP_SCRIPT = Join-Path $SCRIPT_DIR "backup.ps1"

function Strip-JsonComments {
    param([string]$Json)
    $pattern = '("(?:\\.|[^"\\])*")|//[^\r\n]*|/\*[\s\S]*?\*/'
    return [regex]::Replace($Json, $pattern, { param($m) if ($m.Groups[1].Success) { $m.Groups[1].Value } else { "" } })
}

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE UPDATE 2.0" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

if (-not (Test-Path -LiteralPath $KILO_GLOBAL_DIR)) {
    New-Item -ItemType Directory -Path $KILO_GLOBAL_DIR -Force | Out-Null
} elseif (Test-Path -LiteralPath $BACKUP_SCRIPT) {
    Write-Host "  [ETAPA] Criando backup automatico antes da atualizacao..." -ForegroundColor Yellow
    & $BACKUP_SCRIPT | Out-Null
}

# kilo.jsonc (preserva escopo local de Filesystem MCP)
$kiloRaw = [System.IO.File]::ReadAllText((Join-Path $KILO_CONFIG_REPO "config\kilo.jsonc"), [System.Text.Encoding]::UTF8)
$kiloObj = (Strip-JsonComments $kiloRaw) | ConvertFrom-Json
if ($kiloObj.mcp -and $kiloObj.mcp.filesystem -and $kiloObj.mcp.filesystem.command) {
    $cmds = @($kiloObj.mcp.filesystem.command)
    if ($cmds.Count -ge 1) {
        $cmds[$cmds.Count - 1] = $FilesystemRoot
        $kiloObj.mcp.filesystem.command = $cmds
    }
}
[System.IO.File]::WriteAllText((Join-Path $KILO_GLOBAL_DIR "kilo.jsonc"), ($kiloObj | ConvertTo-Json -Depth 12), $Utf8NoBom)
Write-Host "  [OK] kilo.jsonc atualizado (UTF-8 sem BOM)." -ForegroundColor Green

# model-selection.jsonc
$msSrc = Join-Path $KILO_CONFIG_REPO "config\model-selection.jsonc"
if (Test-Path -LiteralPath $msSrc) {
    Copy-Item -LiteralPath $msSrc -Destination (Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc") -Force
    Write-Host "  [OK] model-selection.jsonc atualizado." -ForegroundColor Green
}

# Protocolo global
$protoSrc = Join-Path $KILO_CONFIG_REPO "config\GLOBAL_EXECUTION_PROTOCOL.md"
if (Test-Path -LiteralPath $protoSrc) {
    $proto = [System.IO.File]::ReadAllText($protoSrc, [System.Text.Encoding]::UTF8)
    $proto = $proto.Replace('C:\Users\7\.config\kilo', $KILO_GLOBAL_DIR)
    [System.IO.File]::WriteAllText((Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md"), $proto, $Utf8NoBom)
    Write-Host "  [OK] GLOBAL_EXECUTION_PROTOCOL.md atualizado." -ForegroundColor Green
}

# Agentes e comandos (idempotente, sem -LiteralPath com curinga)
foreach ($sub in @("agent", "command")) {
    $srcDir = Join-Path $KILO_CONFIG_REPO ("config\" + $sub)
    $dstDir = Join-Path $KILO_GLOBAL_DIR $sub
    if (Test-Path -LiteralPath $srcDir) {
        New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
        Get-ChildItem -LiteralPath $srcDir -Filter "*.md" -File | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $dstDir $_.Name) -Force
        }
        $count = @(Get-ChildItem -LiteralPath $dstDir -Filter "*.md" -File).Count
        Write-Host "  [OK] $count arquivo(s) em $sub\ sincronizados." -ForegroundColor Green
    }
}

Write-Host "========================================" -ForegroundColor Green
Write-Host "  ATUALIZACAO CONCLUIDA" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green