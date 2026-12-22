#!/usr/bin/env pwsh
# improve.ps1 — Melhoria continua da configuracao Kilo Code
# Analisa o ambiente e sugere/aplica melhorias

$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$KILO_GLOBAL_DIR = Join-Path $env:USERPROFILE ".config\kilo"
$REPORT_DIR = Join-Path $KILO_GLOBAL_DIR "improvement-reports"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE CONTINUOUS IMPROVEMENT" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

if (-not (Test-Path $REPORT_DIR)) {
    New-Item -ItemType Directory -Path $REPORT_DIR -Force | Out-Null
}

$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$reportPath = Join-Path $REPORT_DIR "improvement-$timestamp.md"

$report = @"
# Kilo Code Improvement Report
**Date:** $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")
**User:** $env:USERNAME
**Machine:** $env:COMPUTERNAME

## Current Status
"@

# Verificar componentes
$components = @()

# kilo.jsonc
if (Test-Path (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc")) {
    $kiloJsonc = Get-Content -LiteralPath (Join-Path $KILO_GLOBAL_DIR "kilo.jsonc") -Raw | ConvertFrom-Json
    $components += "✅ kilo.jsonc - Modelo: $($kiloJsonc.model)"
    $components += "✅ Permissions: $($kiloJsonc.permission.Count) configuradas"
    $components += "✅ MCPs: $($kiloJsonc.mcp | Get-Member -MemberType NoteProperty | Measure-Object).Count servidores"
} else {
    $components += "❌ kilo.jsonc - NAO ENCONTRADO"
}

# Agentes
$agentCount = (Get-ChildItem -Path (Join-Path $KILO_GLOBAL_DIR "agent\*.md") -ErrorAction SilentlyContinue).Count
$components += "✅ Agentes: $agentCount de 20"

# Comandos
$commandCount = (Get-ChildItem -Path (Join-Path $KILO_GLOBAL_DIR "command\*.md") -ErrorAction SilentlyContinue).Count
$components += "✅ Comandos: $commandCount"

# Ferramentas
$tools = @("node","npm","git","gh","npx","wrangler","code")
foreach ($tool in $tools) {
    $cmd = Get-Command $tool -ErrorAction SilentlyContinue
    if ($cmd) {
        $ver = & $tool --version 2>$null | Select-Object -First 1
        $components += "✅ ${tool}: $ver"
    } else {
        $components += "❌ ${tool}: NAO INSTALADO"
    }
}

$report += $components -join "`n"
$report += @"

## Recommendations
1. Run `.\doctor.ps1` for detailed diagnostics
2. Run `.\backup.ps1` to create backup before changes
3. Configure missing environment variables for authenticated MCPs
4. Ensure GitHub CLI is authenticated: `gh auth login`
5. Test MCP connectivity with actual tool calls

## Next Steps
- [ ] Validate all 10 MCPs with real tool calls
- [ ] Test agent delegation with sample tasks
- [ ] Verify autonomy permissions in VS Code
- [ ] Update backup with current configuration
"@

Set-Content -LiteralPath $reportPath -Value $report -Encoding UTF8

Write-Host "Relatorio gerado: $reportPath" -ForegroundColor Green
Write-Host ""
Write-Host $components -join "`n"
Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  ANALISE CONCLUIDA" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
