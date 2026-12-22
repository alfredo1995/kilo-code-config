# Windows PowerShell 5.1
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$zip = Join-Path $root 'config.zip'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
try {
    Expand-Archive -LiteralPath $zip -DestinationPath $tmp
    $path = Join-Path $tmp 'scripts/install.ps1'
    $content = Get-Content -LiteralPath $path -Raw -Encoding UTF8
    $content = $content -replace '(?m)^\s*\$KILO_CONFIG_REPO\s*=.*$', '$KILO_CONFIG_REPO = Split-Path -Parent $PSScriptRoot'
    $content = $content.Replace('MCP servers configurados: $($kiloJsonc.mcp | Get-Member |','MCP servers configurados: $(($kiloJsonc.mcp | Get-Member |')
    $content = $content.Replace("Select-Object -ExpandProperty Name -Join ', ')", "Select-Object -ExpandProperty Name) -join ', ')")
    $content = $content.Replace('Copy-Item -LiteralPath "$KILO_CONFIG_REPO\config\agent\*"','Copy-Item -Path "$KILO_CONFIG_REPO\config\agent\*"')
    $content = $content.Replace('Copy-Item -LiteralPath "$KILO_CONFIG_REPO\config\command\*"','Copy-Item -Path "$KILO_CONFIG_REPO\config\command\*"')
    Set-Content -LiteralPath $path -Value $content -Encoding UTF8
    Get-ChildItem -LiteralPath (Join-Path $tmp 'scripts') -Filter '*.ps1' -Recurse | ForEach-Object {
        $source = Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8
        Set-Content -LiteralPath $_.FullName -Value $source -Encoding UTF8
        $tokens = $null
        $errors = $null
        [System.Management.Automation.Language.Parser]::ParseFile($_.FullName,[ref]$tokens,[ref]$errors) | Out-Null
        if ($errors.Count) { throw ($errors | Out-String) }
    }
    $out = Join-Path $tmp 'repaired.zip'
    Compress-Archive -Path (Join-Path $tmp 'config'),(Join-Path $tmp 'scripts'),(Join-Path $tmp 'docs'),(Join-Path $tmp 'README.md') -DestinationPath $out
    Copy-Item -LiteralPath $zip -Destination "$zip.original" -Force
    Copy-Item -LiteralPath $out -Destination $zip -Force
} finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
