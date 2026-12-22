$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$zip = Join-Path $root 'config.zip'
if (!(Test-Path $zip)) { throw 'config.zip ausente' }
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (!(Test-Path $csc)) { throw 'Compilador .NET Framework ausente' }
$out = Join-Path $root 'dist'
New-Item -ItemType Directory -Force $out | Out-Null
$src = Join-Path $env:TEMP ('kilo-setup-' + [guid]::NewGuid() + '.cs')
@'
using System;
using System.IO;
using System.IO.Compression;
using System.Diagnostics;
using System.Reflection;
class Setup {
 static int Main() {
  string dir = Path.Combine(Path.GetTempPath(), "KiloSetup-" + Guid.NewGuid().ToString("N"));
  try {
   Directory.CreateDirectory(dir);
   using(var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("config.zip"))
   using(var z = new ZipArchive(s, ZipArchiveMode.Read)) {
    foreach(var e in z.Entries) {
     string p = Path.GetFullPath(Path.Combine(dir,e.FullName));
     if(!p.StartsWith(dir + Path.DirectorySeparatorChar,StringComparison.OrdinalIgnoreCase)) throw new Exception("Invalid archive path");
     if(String.IsNullOrEmpty(e.Name)) { Directory.CreateDirectory(p); continue; }
     Directory.CreateDirectory(Path.GetDirectoryName(p));
     e.ExtractToFile(p);
    }
   }
   Console.WriteLine("Kilo Code Setup - restauracao de configuracao");
   Console.WriteLine("Execute somente se confiar no conteudo do backup.");
   Console.Write("Continuar? [s/N] ");
   if(!String.Equals(Console.ReadLine(),"s",StringComparison.OrdinalIgnoreCase)) return 2;
   var psi = new ProcessStartInfo("powershell.exe", "-NoProfile -File \"" + Path.Combine(dir,"scripts","install.ps1") + "\"");
   psi.WorkingDirectory=dir; psi.UseShellExecute=false;
   using(var p=Process.Start(psi)) { p.WaitForExit(); return p.ExitCode; }
  } catch(Exception e) { Console.Error.WriteLine(e.Message); return 1; }
  finally { try { Directory.Delete(dir,true); } catch {} }
 }
}
'@ | Set-Content -LiteralPath $src -Encoding UTF8
try {
 $exe = Join-Path $out 'KiloCode-Setup.exe'
 & $csc /nologo /target:exe /platform:x64 "/out:$exe" "/resource:$zip,config.zip" /reference:System.IO.Compression.dll /reference:System.IO.Compression.FileSystem.dll $src
 if ($LASTEXITCODE -ne 0) { throw 'Falha na compilacao' }
 Get-FileHash -Algorithm SHA256 $exe
} finally { Remove-Item -LiteralPath $src -Force -ErrorAction SilentlyContinue }
