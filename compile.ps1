$ErrorActionPreference = "Stop"

$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$src = 'C:\Users\7\Documents\GitHub\kilo-code-config\KiloCodeSetup.cs'
$zip = 'C:\Users\7\Documents\GitHub\kilo-code-config\config.zip'
$out = 'C:\Users\7\Documents\GitHub\kilo-code-config\dist\KiloCode-Setup.exe'

if (-not (Test-Path $csc)) { throw "Compilador .NET Framework nao encontrado: $csc" }
if (-not (Test-Path $zip)) { throw "config.zip nao encontrado: $zip" }
if (-not (Test-Path $src)) { throw "Arquivo fonte nao encontrado: $src" }

New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null

Write-Host "Compilando $src -> $out" -ForegroundColor Cyan
Write-Host "Usando compilador: $csc" -ForegroundColor DarkGray

& $csc /nologo /target:winexe /platform:x64 "/out:$out" "/resource:$zip,config.zip" /reference:System.IO.Compression.dll /reference:System.IO.Compression.FileSystem.dll /reference:System.Windows.Forms.dll /reference:System.Drawing.dll $src

if ($LASTEXITCODE -ne 0) { throw "Falha na compilacao (exit code: $LASTEXITCODE)" }

Write-Host "Compilacao bem-sucedida!" -ForegroundColor Green
Get-FileHash -Algorithm SHA256 $out