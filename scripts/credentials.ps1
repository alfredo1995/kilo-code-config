#!/usr/bin/env pwsh
# credentials.ps1 — Gerenciamento seguro de credenciais do Kilo Code
# Backup e restauracao criptografada de credenciais usando AES-256

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$KILO_GLOBAL_DIR = Join-Path $env:USERPROFILE ".config\kilo"
$CRED_DIR = Join-Path $KILO_GLOBAL_DIR "credentials"
$BACKUP_DIR = Join-Path $KILO_GLOBAL_DIR "backups"

function Show-Help {
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "  KILO CODE CREDENTIAL MANAGER" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Uso: .\credentials.ps1 <comando> [opcoes]"
    Write-Host ""
    Write-Host "Comandos:"
    Write-Host "  backup     - Criar backup criptografado das credenciais"
    Write-Host "  restore    - Restaurar credenciais de backup criptografado"
    Write-Host "  list       - Listar credenciais conhecidas (sem mostrar valores)"
    Write-Host "  validate   - Validar credenciais configuradas"
    Write-Host ""
    Write-Host "Opcoes:"
    Write-Host "  -Password <string>     - Senha mestra para criptografia"
    Write-Host "  -Output <path>         - Arquivo de saida para backup"
    Write-Host "  -Input <path>          - Arquivo de entrada para restauracao"
    Write-Host ""
    Write-Host "Exemplos:"
    Write-Host "  .\credentials.ps1 backup -Password 'MinhaSenh@123' -Output backup.enc"
    Write-Host "  .\credentials.ps1 restore -Password 'MinhaSenh@123' -Input backup.enc"
    Write-Host "  .\credentials.ps1 list"
    Write-Host "  .\credentials.ps1 validate"
}

# Funcao para criptografar usando AES-256
function Encrypt-Data {
    param(
        [byte[]]$Data,
        [string]$Password
    )
    $salt = [System.Security.Cryptography.RandomNumberGenerator]::GetBytes(16)
    $keyBytes = (New-Object System.Security.Cryptography.Rfc2898DeriveBytes($Password, $salt, 100000, [System.Security.Cryptography.HashAlgorithmName]::SHA256)).GetBytes(32)
    $iv = [System.Security.Cryptography.RandomNumberGenerator]::GetBytes(16)
    
    $aes = [System.Security.Cryptography.Aes]::Create()
    $aes.Key = $keyBytes
    $aes.IV = $iv
    $aes.Mode = [System.Security.Cryptography.CipherMode]::CBC
    $aes.Padding = [System.Security.Cryptography.PaddingMode]::PKCS7
    
    $encryptor = $aes.CreateEncryptor()
    $encrypted = $encryptor.TransformFinalBlock($Data, 0, $Data.Length)
    
    # Combinar: Salt (16) + IV (16) + Encrypted Data
    $result = New-Object byte[] ($salt.Length + $iv.Length + $encrypted.Length)
    [System.Buffer]::BlockCopy($salt, 0, $result, 0, $salt.Length)
    [System.Buffer]::BlockCopy($iv, 0, $result, $salt.Length, $iv.Length)
    [System.Buffer]::BlockCopy($encrypted, 0, $result, $salt.Length + $iv.Length, $encrypted.Length)
    
    return [Convert]::ToBase64String($result)
}

# Funcao para descriptografar
function Decrypt-Data {
    param(
        [string]$Base64Data,
        [string]$Password
    )
    $data = [Convert]::FromBase64String($Base64Data)
    
    if ($data.Length -lt 32) {
        throw "Dados criptografados invalidos"
    }
    
    $salt = New-Object byte[] 16
    $iv = New-Object byte[] 16
    [System.Buffer]::BlockCopy($data, 0, $salt, 0, 16)
    [System.Buffer]::BlockCopy($data, 16, $iv, 0, 16)
    $encrypted = New-Object byte[] ($data.Length - 32)
    [System.Buffer]::BlockCopy($data, 32, $encrypted, 0, $data.Length - 32)
    
    $keyBytes = (New-Object System.Security.Cryptography.Rfc2898DeriveBytes($Password, $salt, 100000, [System.Security.Cryptography.HashAlgorithmName]::SHA256)).GetBytes(32)
    
    $aes = [System.Security.Cryptography.Aes]::Create()
    $aes.Key = $keyBytes
    $aes.IV = $iv
    $aes.Mode = [System.Security.Cryptography.CipherMode]::CBC
    $aes.Padding = [System.Security.Cryptography.PaddingMode]::PKCS7
    
    $decryptor = $aes.CreateDecryptor()
    $decrypted = $decryptor.TransformFinalBlock($encrypted, 0, $encrypted.Length)
    
    return [System.Text.Encoding]::UTF8.GetString($decrypted)
}

# Coletar credenciais do ambiente
function Get-Credentials {
    $creds = @{}
    
    # Variaveis de ambiente conhecidas
    $envVars = @(
        "GITHUB_TOKEN",
        "POSTGRES_CONNECTION_STRING", 
        "BRAVE_API_KEY",
        "GDRIVE_CREDENTIALS",
        "OPENAI_API_KEY",
        "ANTHROPIC_API_KEY",
        "OPENROUTER_API_KEY",
        "AZURE_OPENAI_API_KEY",
        "GOOGLE_API_KEY",
        "AWS_ACCESS_KEY_ID",
        "AWS_SECRET_ACCESS_KEY",
        "DOCKER_HUB_TOKEN",
        "CLOUDFLARE_API_TOKEN",
        "VERCEL_TOKEN",
        "SUPABASE_ACCESS_TOKEN"
    )
    
    foreach ($var in $envVars) {
        $value = Get-Item "Env:\$var" -ErrorAction SilentlyContinue
        if ($value) {
            $creds[$var] = $value.Value
        }
    }
    
    # Arquivo .env.local
    $envLocalPath = Join-Path $KILO_GLOBAL_DIR ".env.local"
    if (Test-Path $envLocalPath) {
        $content = Get-Content -LiteralPath $envLocalPath -Raw
        $creds[".env.local"] = $content
    }
    
    # GitHub CLI token (se autenticado)
    try {
        $ghToken = gh auth token 2>$null
        if ($ghToken) {
            $creds["GITHUB_CLI_TOKEN"] = $ghToken.Trim()
        }
    } catch {}
    
    return $creds
}

# Validar credenciais
function Test-Credentials {
    $creds = Get-Credentials
    $results = @()
    
    if ($creds.ContainsKey("GITHUB_TOKEN") -or $creds.ContainsKey("GITHUB_CLI_TOKEN")) {
        try {
            $status = gh auth status 2>&1
            if ($status -match "Logged in") {
                $results += "✅ GitHub: Autenticado"
            } else {
                $results += "❌ GitHub: Nao autenticado"
            }
        } catch {
            $results += "❌ GitHub: Erro ao verificar"
        }
    } else {
        $results += "⚠️ GitHub: Nenhuma credencial encontrada"
    }
    
    if ($creds.ContainsKey("BRAVE_API_KEY")) {
        $results += "✅ Brave Search: API Key configurada"
    } else {
        $results += "⚠️ Brave Search: BRAVE_API_KEY nao configurada"
    }
    
    if ($creds.ContainsKey("POSTGRES_CONNECTION_STRING")) {
        $results += "✅ PostgreSQL: Connection string configurada"
    } else {
        $results += "⚠️ PostgreSQL: POSTGRES_CONNECTION_STRING nao configurada"
    }
    
    if ($creds.ContainsKey("GDRIVE_CREDENTIALS")) {
        $results += "✅ Google Drive: Credenciais configuradas"
    } else {
        $results += "⚠️ Google Drive: GDRIVE_CREDENTIALS nao configurada"
    }
    
    return $results
}

# Main
$command = if ($args.Count -gt 0) { $args[0] } else { "help" }
$params = @{}
for ($i = 1; $i -lt $args.Count; $i++) {
    if ($args[$i].StartsWith("-")) {
        $key = $args[$i].TrimStart("-")
        if ($i + 1 -lt $args.Count -and -not $args[$i+1].StartsWith("-")) {
            $params[$key] = $args[$i+1]
            $i++
        } else {
            $params[$key] = $true
        }
    }
}

switch ($command) {
    "backup" {
        $password = $params["Password"]
        if (-not $password) {
            Write-Host "Senha mestra e obrigatoria para backup. Use -Password" -ForegroundColor Red
            exit 1
        }
        
        $creds = Get-Credentials
        if ($creds.Count -eq 0) {
            Write-Host "Nenhuma credencial encontrada para backup." -ForegroundColor Yellow
            exit 0
        }
        
        $json = $creds | ConvertTo-Json -Depth 10 -Compress
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
        $encrypted = Encrypt-Data -Data $bytes -Password $password
        
        $outputPath = $params["Output"]
        if (-not $outputPath) {
            $timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
            $outputPath = Join-Path $BACKUP_DIR "credentials-$timestamp.enc"
        }
        
        Set-Content -LiteralPath $outputPath -Value $encrypted -Encoding UTF8
        Write-Host "Backup criptografado salvo em: $outputPath" -ForegroundColor Green
        Write-Host "Credenciais incluídas: $($creds.Keys -join ', ')" -ForegroundColor Cyan
    }
    
    "restore" {
        $password = $params["Password"]
        if (-not $password) {
            Write-Host "Senha mestra e obrigatoria para restauracao. Use -Password" -ForegroundColor Red
            exit 1
        }
        
        $inputPath = $params["Input"]
        if (-not $inputPath -or -not (Test-Path $inputPath)) {
            Write-Host "Arquivo de backup nao encontrado. Use -Input" -ForegroundColor Red
            exit 1
        }
        
        $encrypted = Get-Content -LiteralPath $inputPath -Raw
        try {
            $json = Decrypt-Data -Base64Data $encrypted -Password $password
            $creds = $json | ConvertFrom-Json
            
            Write-Host "Credenciais restauradas:" -ForegroundColor Green
            foreach ($key in $creds.Keys) {
                if ($key -eq ".env.local") {
                    $envLocalPath = Join-Path $KILO_GLOBAL_DIR ".env.local"
                    Set-Content -LiteralPath $envLocalPath -Value $creds[$key] -Encoding UTF8
                    Write-Host "  ✅ .env.local restaurado"
                } else {
                    # Definir variavel de ambiente para a sessao atual
                    [Environment]::SetEnvironmentVariable($key, $creds[$key], "User")
                    Write-Host "  ✅ $key restaurada (definida no perfil do usuario)"
                }
            }
            Write-Host ""
            Write-Host "IMPORTANTE: Reinicie o terminal/PowerShell para carregar as variaveis restauradas." -ForegroundColor Yellow
            Write-Host "As variaveis foram salvas no perfil do usuario (persistem apos reinicializacao)." -ForegroundColor Cyan
        }
        catch {
            Write-Host "Falha na descriptografia. Senha incorreta ou arquivo corrompido." -ForegroundColor Red
            exit 1
        }
    }
    
    "list" {
        $creds = Get-Credentials
        if ($creds.Count -eq 0) {
            Write-Host "Nenhuma credencial encontrada." -ForegroundColor Yellow
        } else {
            Write-Host "Credenciais detectadas (valores ocultos):" -ForegroundColor Cyan
            foreach ($key in $creds.Keys) {
                $value = $creds[$key]
                $masked = if ($value.Length -gt 8) { $value.Substring(0,4) + "****" + $value.Substring($value.Length-4) } else { "****" }
                Write-Host "  $key = $masked"
            }
        }
    }
    
    "validate" {
        Write-Host "Validando credenciais..." -ForegroundColor Cyan
        $results = Test-Credentials
        foreach ($r in $results) {
            Write-Host "  $r"
        }
    }
    
    default {
        Show-Help
    }
}