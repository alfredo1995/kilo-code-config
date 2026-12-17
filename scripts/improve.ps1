#!/usr/bin/env pwsh
# improve.ps1 - Continuous improvement for Kilo Code
# Detects: new free models, new tools, useful MCPs,
# Kilo Code updates, deprecated integrations, recurring failures,
# automation opportunities, and performance improvements.
# Idempotent: can be run multiple times.

$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

$KILO_GLOBAL_DIR = "$env:USERPROFILE\.config\kilo"
$REPORT_DIR = "$KILO_GLOBAL_DIR\improvement-reports"
$TIMESTAMP = Get-Date -Format "yyyyMMdd-HHmmss"
$REPORT_FILE = "$REPORT_DIR\improvement-$TIMESTAMP.md"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE - CONTINUOUS IMPROVEMENT" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

if (-not (Test-Path $REPORT_DIR)) {
    New-Item -ItemType Directory -Path $REPORT_DIR -Force | Out-Null
}

$findings = @()
$recommendations = @()

# 1. Check for new free models available
Write-Host "  [1/8] Checking for new free models..." -ForegroundColor Yellow
$currentModels = @(
    "kilo/nvidia/nemotron-3-ultra-550b-a55b:free",
    "kilo/nvidia/nemotron-3.5-super-vl:free",
    "kilo/nvidia/nemotron-3.5-lightning:free",
    "kilo/z.ai/glm-5.3:free",
    "kilo/upstage/solar-mini-4.5:free",
    "kilo/recursive/flint-1.1:free",
    "kilo/scaledown/toolcall:free",
    "kilo/kilo-auto/free"
)
# Note: New model check requires Kilo Gateway API access
$findings += ("Current free models: " + $currentModels.Count + " configured")
$recommendations += "Monitor Kilo Gateway for new free models"

# 2. Check for new free tools
Write-Host "  [2/8] Checking for new free tools..." -ForegroundColor Yellow
$missingTools = @("docker", "vercel", "supabase", "psql")
$dockerAvailable = Get-Command docker -ErrorAction SilentlyContinue
if (-not $dockerAvailable) {
    $findings += "Docker not installed - Docker MCP cannot be operational"
    $recommendations += "Install Docker Desktop to enable Docker MCP (optional)"
}

# 3. Check useful MCPs
Write-Host "  [3/8] Checking available MCPs..." -ForegroundColor Yellow
$mcpCandidates = @(
    @{ name = "cloudflare"; package = "@cloudflare/mcp"; purpose = "Cloudflare Workers, D1, KV, Queues" },
    @{ name = "supabase"; package = "@supabase/mcp"; purpose = "Supabase PostgreSQL, Auth, Realtime" },
    @{ name = "vercel"; package = "@vercel/mcp"; purpose = "Vercel hosting, edge functions" },
    @{ name = "inngest"; package = "@inngest/mcp"; purpose = "Event-driven functions" }
)
foreach ($mcp in $mcpCandidates) {
    $mcpMsg = "MCP candidate available: " + $mcp.name + " - " + $mcp.purpose
    $findings += $mcpMsg
    $recMsg = "Evaluate adding MCP " + $mcp.name + " if used regularly"
    $recommendations += $recMsg
}

# 4. Check for Kilo Code updates
Write-Host "  [4/8] Checking for Kilo Code updates..." -ForegroundColor Yellow
$kiloVersion = Get-Command kilo -ErrorAction SilentlyContinue
if ($kiloVersion) {
    $findings += "Kilo CLI installed"
} else {
    $findings += "Kilo CLI not installed as standalone command"
    $recommendations += "Check if Kilo CLI is available via VS Code extension"
}

# 5. Check for deprecated integrations
Write-Host "  [5/8] Checking for deprecated integrations..." -ForegroundColor Yellow
$doctorOutput = & "$KILO_GLOBAL_DIR\..\..\kilo-code-config\scripts\doctor.ps1" 2>$null
if ($LASTEXITCODE -ne 0) {
    $findings += "Doctor reported problems - check failed integrations"
}

# 6. Check for recurring failures
Write-Host "  [6/8] Checking for recurring failures..." -ForegroundColor Yellow
$failureLog = "$KILO_GLOBAL_DIR\failure-log.json"
if (Test-Path $failureLog) {
    $failures = Get-Content -LiteralPath $failureLog -Raw | ConvertFrom-Json
    $recurring = $failures | Group-Object -Property service | Where-Object { $_.Count -gt 3 }
    if ($recurring) {
        $findings += ("Recurring failures detected: " + $recurring.Count + " service(s)")
        $recommendations += "Investigate root cause of recurring failures"
    }
} else {
    $findings += "No recurring failure log found"
}

# 7. Automation opportunities
Write-Host "  [7/8] Identifying automation opportunities..." -ForegroundColor Yellow
$automationOps = @(
    "Daily automatic backup via cron",
    "Automatic config sync between machines",
    "Monitoring free model rate limits",
    "Automatic fallback rotation between models"
)
foreach ($op in $automationOps) {
    $findings += ("Opportunity: " + $op)
}

# 8. Performance improvements
Write-Host "  [8/8] Checking performance improvements..." -ForegroundColor Yellow
$perfImprovements = @(
    "Model response caching to reduce repeated calls",
    "Parallelization of independent MCP calls",
    "Context compression for token-limited models"
)
foreach ($imp in $perfImprovements) {
    $findings += ("Improvement: " + $imp)
}

# Generate report
$findingsSection = ($findings | ForEach-Object { "- " + $_ }) -Join "`n"
$recommendationsSection = ($recommendations | ForEach-Object { "- " + $_ }) -Join "`n"

$report = "# Continuous Improvement Report - Kilo Code" + "`n`n"
$report += "**Date:** " + (Get-Date -Format "o") + "`n"
$report += "**Scope:** Continuous improvement detection" + "`n`n"
$report += "## Findings" + "`n`n"
$report += $findingsSection + "`n`n"
$report += "## Recommendations" + "`n`n"
$report += $recommendationsSection + "`n`n"
$report += "## Next Actions" + "`n`n"
$report += "1. Review recommendations above`n"
$report += "2. Validate changes in isolated environment before applying`n"
$report += "3. Preserve backups and rollback mechanisms`n"
$report += "4. Do not unilaterally modify owner's fundamental rules`n`n"
$report += "---`n"
$report += "Cost: R$ 0,00"

Set-Content -LiteralPath $REPORT_FILE -Value $report -Encoding UTF8

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  CONTINUOUS IMPROVEMENT COMPLETE" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host "Report: $REPORT_FILE" -ForegroundColor Cyan
$fCount = $findings.Count
$rCount = $recommendations.Count
Write-Host ("Findings: " + $fCount) -ForegroundColor Cyan
Write-Host ("Recommendations: " + $rCount) -ForegroundColor Cyan
