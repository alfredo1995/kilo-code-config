#Requires -Version 5.1
# doctor.ps1 — Diagnostico real da configuracao global do Kilo Code (v2.0)
# Inclui handshake JSON-RPC MCP (initialize + tools/list) com timeout e kill seguro

param(
    [switch]$SkipMcpHandshake,
    [int]$McpTimeoutSeconds = 20
)

$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

$KILO_GLOBAL_DIR = Join-Path $env:USERPROFILE ".config\kilo"
$issues = New-Object System.Collections.Generic.List[string]

function Strip-JsonComments {
    param([string]$Json)
    $pattern = '("(?:\\.|[^"\\])*")|//[^\r\n]*|/\*[\s\S]*?\*/'
    return [regex]::Replace($Json, $pattern, { param($m) if ($m.Groups[1].Success) { $m.Groups[1].Value } else { "" } })
}

function Test-Component {
    param([string]$Name, [bool]$Ok, [string]$Detail, [string]$Fix, [switch]$Optional)
    if ($Ok) {
        Write-Host "  [OK] $Name" -ForegroundColor Green
        if ($Detail) { Write-Host "       $Detail" -ForegroundColor DarkGray }
    } elseif ($Optional) {
        Write-Host "  [OPCIONAL] $Name" -ForegroundColor Yellow
        if ($Detail) { Write-Host "       $Detail" -ForegroundColor DarkGray }
    } else {
        Write-Host "  [FALHA] $Name" -ForegroundColor Red
        if ($Detail) { Write-Host "       $Detail" -ForegroundColor DarkGray }
        if ($Fix) { Write-Host "       Correcao: $Fix" -ForegroundColor Yellow }
        $issues.Add($Name) | Out-Null
    }
}

function Test-McpStdioHandshake {
    param([string[]]$CommandParts, [int]$TimeoutSeconds = 20)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $CommandParts[0]
    if ($CommandParts.Count -gt 1) {
        $psi.Arguments = ($CommandParts[1..($CommandParts.Count - 1)] | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -join " "
    }
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true

    $proc = $null
    try {
        $proc = [System.Diagnostics.Process]::Start($psi)
        $initMsg = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"kilo-doctor","version":"2.0"}}}'
        $notifMsg = '{"jsonrpc":"2.0","method":"notifications/initialized"}'
        $listMsg = '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'

        $proc.StandardInput.WriteLine($initMsg)
        $proc.StandardInput.Flush()

        $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
        $initOk = $false
        $toolCount = -1

        while ((Get-Date) -lt $deadline) {
            $task = $proc.StandardOutput.ReadLineAsync()
            if (-not $task.Wait(500)) {
                if ($proc.HasExited) { break }
                continue
            }
            $line = $task.Result
            if ($null -eq $line) { break }
            if ($line -match '"id"\s*:\s*1' -and $line -match '"result"') {
                $initOk = $true
                $proc.StandardInput.WriteLine($notifMsg)
                $proc.StandardInput.WriteLine($listMsg)
                $proc.StandardInput.Flush()
            } elseif ($initOk -and $line -match '"id"\s*:\s*2' -and $line -match '"tools"') {
                try {
                    $obj = $line | ConvertFrom-Json
                    $toolCount = @($obj.result.tools).Count
                } catch { $toolCount = 0 }
                break
            }
        }
        return @{ Ok = $initOk; Tools = $toolCount }
    }
    catch {
        return @{ Ok = $false; Tools = -1; Error = $_.Exception.Message }
    }
    finally {
        if ($proc -and -not $proc.HasExited) {
            try {
                # Encerrar arvore de processos (evita npx/node zumbis no Windows)
                & taskkill.exe /PID $proc.Id /T /F 2>$null | Out-Null
            } catch {
                try { $proc.Kill() } catch {}
            }
        }
        if ($proc) { $proc.Dispose() }
    }
}

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  KILO CODE DOCTOR 2.0" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# 1. Diretorio global
Test-Component -Name "Diretorio global Kilo" -Ok (Test-Path -LiteralPath $KILO_GLOBAL_DIR) -Detail $KILO_GLOBAL_DIR -Fix "Execute install.ps1"

# 2. kilo.jsonc (suporta comentarios JSONC)
$kiloPath = Join-Path $KILO_GLOBAL_DIR "kilo.jsonc"
$kiloObj = $null
if (Test-Path -LiteralPath $kiloPath) {
    try {
        $raw = [System.IO.File]::ReadAllText($kiloPath, [System.Text.Encoding]::UTF8)
        $kiloObj = (Strip-JsonComments $raw) | ConvertFrom-Json
        $mcpNames = @($kiloObj.mcp.PSObject.Properties | ForEach-Object { $_.Name })
        Test-Component -Name "kilo.jsonc" -Ok $true -Detail ("Modelo: {0} | {1} MCPs" -f $kiloObj.model, $mcpNames.Count)
    } catch {
        Test-Component -Name "kilo.jsonc" -Ok $false -Detail ("Erro JSONC: " + $_.Exception.Message) -Fix "Corrigir kilo.jsonc"
    }
} else {
    Test-Component -Name "kilo.jsonc" -Ok $false -Detail "Arquivo nao encontrado" -Fix "Execute install.ps1"
}

# 3. model-selection.jsonc
$msPath = Join-Path $KILO_GLOBAL_DIR "model-selection.jsonc"
$msOk = $false
if (Test-Path -LiteralPath $msPath) {
    try {
        $msRaw = [System.IO.File]::ReadAllText($msPath, [System.Text.Encoding]::UTF8)
        $null = (Strip-JsonComments $msRaw) | ConvertFrom-Json
        $msOk = $true
    } catch {}
}
Test-Component -Name "model-selection.jsonc" -Ok $msOk -Detail "Selecao dinamica de modelos gratuitos" -Fix "Execute update.ps1"

# 4. Agentes e comandos
$agentDir = Join-Path $KILO_GLOBAL_DIR "agent"
$agentCount = if (Test-Path -LiteralPath $agentDir) { @(Get-ChildItem -LiteralPath $agentDir -Filter "*.md" -File).Count } else { 0 }
Test-Component -Name "Agentes especializados" -Ok ($agentCount -eq 20) -Detail "$agentCount de 20 agentes" -Fix "Execute update.ps1"

$cmdDir = Join-Path $KILO_GLOBAL_DIR "command"
$cmdCount = if (Test-Path -LiteralPath $cmdDir) { @(Get-ChildItem -LiteralPath $cmdDir -Filter "*.md" -File).Count } else { 0 }
Test-Component -Name "Comandos globais" -Ok ($cmdCount -ge 6) -Detail "$cmdCount comandos" -Fix "Execute update.ps1"

Test-Component -Name "Protocolo de execucao" -Ok (Test-Path -LiteralPath (Join-Path $KILO_GLOBAL_DIR "GLOBAL_EXECUTION_PROTOCOL.md")) -Detail "GLOBAL_EXECUTION_PROTOCOL.md" -Fix "Execute update.ps1"

# 5. Ferramentas CLI
foreach ($tool in @(
    @{ Name = "node"; Opt = $false; Fix = "Instalar Node.js LTS" },
    @{ Name = "npm"; Opt = $false; Fix = "Instalar Node.js" },
    @{ Name = "npx"; Opt = $false; Fix = "Instalar Node.js" },
    @{ Name = "git"; Opt = $false; Fix = "Instalar Git" },
    @{ Name = "gh"; Opt = $true; Fix = "Instalar GitHub CLI" },
    @{ Name = "python"; Opt = $true; Fix = "Instalar Python 3" },
    @{ Name = "wrangler"; Opt = $true; Fix = "npm install -g wrangler" },
    @{ Name = "code"; Opt = $false; Fix = "Instalar VS Code" }
)) {
    $cmd = Get-Command $tool.Name -ErrorAction SilentlyContinue
    if ($cmd) {
        $ver = (& $tool.Name --version 2>$null | Select-Object -First 1)
        Test-Component -Name "CLI: $($tool.Name)" -Ok $true -Detail "$ver"
    } else {
        Test-Component -Name "CLI: $($tool.Name)" -Ok $false -Optional:$tool.Opt -Detail "Nao encontrado no PATH" -Fix $tool.Fix
    }
}

# 6. Extensao Kilo Code
$extOk = $false
if (Get-Command code -ErrorAction SilentlyContinue) {
    $extList = @(& code --list-extensions 2>$null)
    $extOk = $extList -contains "kilocode.kilo-code"
}
Test-Component -Name "Extensao kilocode.kilo-code" -Ok $extOk -Detail "VS Code extension" -Fix "code --install-extension kilocode.kilo-code"

# 7. MCPs (handshake real JSON-RPC com taskkill /T /F para evitar processos pendentes)
if ($kiloObj -and $kiloObj.mcp -and -not $SkipMcpHandshake) {
    Write-Host "`n  Validando handshake MCP (initialize + tools/list)..." -ForegroundColor Cyan
    foreach ($prop in $kiloObj.mcp.PSObject.Properties) {
        $name = $prop.Name
        $cfg = $prop.Value
        if (-not $cfg.enabled) {
            Test-Component -Name "MCP: $name" -Ok $true -Optional -Detail "Desabilitado no kilo.jsonc"
            continue
        }
        $cmdParts = @($cfg.command)
        $res = Test-McpStdioHandshake -CommandParts $cmdParts -TimeoutSeconds $McpTimeoutSeconds
        if ($res.Ok) {
            $detail = if ($res.Tools -ge 0) { "Handshake OK ($($res.Tools) ferramentas)" } else { "Handshake OK" }
            Test-Component -Name "MCP: $name" -Ok $true -Detail $detail
        } else {
            $optMcp = $name -in @("github", "postgres", "google-drive", "web-search", "docker")
            Test-Component -Name "MCP: $name" -Ok $false -Optional:$optMcp -Detail "Handshake nao respondeu dentro de ${McpTimeoutSeconds}s (verifique credenciais/dependencia)"
        }
    }
}

Write-Host "`n========================================" -ForegroundColor Cyan
if ($issues.Count -eq 0) {
    Write-Host "  DIAGNOSTICO: TODOS OS COMPONENTES OBRIGATORIOS OK" -ForegroundColor Green
} else {
    Write-Host "  DIAGNOSTICO: $($issues.Count) PROBLEMA(S) ENCONTRADO(S)" -ForegroundColor Red
}
Write-Host "========================================" -ForegroundColor Cyan
exit $issues.Count