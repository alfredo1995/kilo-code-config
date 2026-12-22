#Requires -Version 5.1
# credentials.ps1 — Gerenciador seguro de credenciais do Kilo Code (v2.0)
# Criptografia autenticada Encrypt-then-MAC: AES-256-CBC + HMAC-SHA256 + PBKDF2-SHA256 (100.000 iteracoes)
# Compativel com formato legado v1 (somente leitura) e novo formato autenticado KENC2:

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$KILO_GLOBAL_DIR = Join-Path $env:USERPROFILE ".config\kilo"
$BACKUP_DIR = Join-Path $KILO_GLOBAL_DIR "backups"

$KnownEnvVars = @(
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

function Get-SecretPassword {
    param([hashtable]$Params)
    if ($env:KILO_MASTER_PASSWORD) { return $env:KILO_MASTER_PASSWORD }
    if ($Params["Password"]) { return [string]$Params["Password"] }
    $secure = Read-Host -Prompt "Digite a senha mestra" -AsSecureString
    $ptr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { return [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($ptr) }
    finally { [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

function Compare-BytesConstantTime {
    param([byte[]]$A, [byte[]]$B)
    if ($A.Length -ne $B.Length) { return $false }
    $diff = 0
    for ($i = 0; $i -lt $A.Length; $i++) {
        $diff = $diff -bor ($A[$i] -bxor $B[$i])
    }
    return ($diff -eq 0)
}

function Protect-KiloData {
    param([byte[]]$Data, [string]$Password)
    $salt = New-Object byte[] 16
    $iv = New-Object byte[] 16
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $rng.GetBytes($salt)
    $rng.GetBytes($iv)
    $rng.Dispose()

    # Deriva 64 bytes: 32 bytes AES-256 + 32 bytes HMAC-SHA256
    $kdf = New-Object System.Security.Cryptography.Rfc2898DeriveBytes($Password, $salt, 100000, [System.Security.Cryptography.HashAlgorithmName]::SHA256)
    $keyMaterial = $kdf.GetBytes(64)
    $kdf.Dispose()
    $encKey = $keyMaterial[0..31]
    $macKey = $keyMaterial[32..63]

    $aes = [System.Security.Cryptography.Aes]::Create()
    $aes.Key = $encKey
    $aes.IV = $iv
    $aes.Mode = [System.Security.Cryptography.CipherMode]::CBC
    $aes.Padding = [System.Security.Cryptography.PaddingMode]::PKCS7
    $encryptor = $aes.CreateEncryptor()
    $cipher = $encryptor.TransformFinalBlock($Data, 0, $Data.Length)
    $aes.Dispose()

    # MAC sobre salt + iv + ciphertext (Encrypt-then-MAC)
    $toMac = New-Object byte[] ($salt.Length + $iv.Length + $cipher.Length)
    [Buffer]::BlockCopy($salt, 0, $toMac, 0, $salt.Length)
    [Buffer]::BlockCopy($iv, 0, $toMac, $salt.Length, $iv.Length)
    [Buffer]::BlockCopy($cipher, 0, $toMac, $salt.Length + $iv.Length, $cipher.Length)

    $hmac = New-Object System.Security.Cryptography.HMACSHA256 -ArgumentList (,$macKey)
    $tag = $hmac.ComputeHash($toMac)
    $hmac.Dispose()

    $payload = New-Object byte[] ($toMac.Length + $tag.Length)
    [Buffer]::BlockCopy($toMac, 0, $payload, 0, $toMac.Length)
    [Buffer]::BlockCopy($tag, 0, $payload, $toMac.Length, $tag.Length)

    return "KENC2:" + [Convert]::ToBase64String($payload)
}

function Unprotect-KiloData {
    param([string]$Encoded, [string]$Password)
    $trimmed = $Encoded.Trim()
    if ($trimmed.StartsWith("KENC2:")) {
        $raw = [Convert]::FromBase64String($trimmed.Substring(6))
        if ($raw.Length -lt 65) { throw "Arquivo KENC2 invalido." }
        $salt = $raw[0..15]
        $iv = $raw[16..31]
        $cipherLen = $raw.Length - 64
        $cipher = New-Object byte[] $cipherLen
        [Buffer]::BlockCopy($raw, 32, $cipher, 0, $cipherLen)
        $tag = New-Object byte[] 32
        [Buffer]::BlockCopy($raw, 32 + $cipherLen, $tag, 0, 32)

        $kdf = New-Object System.Security.Cryptography.Rfc2898DeriveBytes($Password, $salt, 100000, [System.Security.Cryptography.HashAlgorithmName]::SHA256)
        $keyMaterial = $kdf.GetBytes(64)
        $kdf.Dispose()
        $encKey = $keyMaterial[0..31]
        $macKey = $keyMaterial[32..63]

        $toMac = New-Object byte[] (32 + $cipherLen)
        [Buffer]::BlockCopy($raw, 0, $toMac, 0, 32 + $cipherLen)
        $hmac = New-Object System.Security.Cryptography.HMACSHA256 -ArgumentList (,$macKey)
        $expectedTag = $hmac.ComputeHash($toMac)
        $hmac.Dispose()

        if (-not (Compare-BytesConstantTime $tag $expectedTag)) {
            throw "Falha na verificacao de integridade (senha incorreta ou arquivo adulterado)."
        }

        $aes = [System.Security.Cryptography.Aes]::Create()
        $aes.Key = $encKey
        $aes.IV = $iv
        $aes.Mode = [System.Security.Cryptography.CipherMode]::CBC
        $aes.Padding = [System.Security.Cryptography.PaddingMode]::PKCS7
        $decryptor = $aes.CreateDecryptor()
        $plain = $decryptor.TransformFinalBlock($cipher, 0, $cipher.Length)
        $aes.Dispose()
        return [System.Text.Encoding]::UTF8.GetString($plain)
    }

    # Compatibilidade com formato legado v1 (AES-256-CBC sem MAC)
    $data = [Convert]::FromBase64String($trimmed)
    if ($data.Length -lt 33) { throw "Dados criptografados invalidos." }
    $salt = $data[0..15]
    $iv = $data[16..31]
    $cipher = New-Object byte[] ($data.Length - 32)
    [Buffer]::BlockCopy($data, 32, $cipher, 0, $cipher.Length)
    $kdf = New-Object System.Security.Cryptography.Rfc2898DeriveBytes($Password, $salt, 100000, [System.Security.Cryptography.HashAlgorithmName]::SHA256)
    $key = $kdf.GetBytes(32)
    $kdf.Dispose()
    $aes = [System.Security.Cryptography.Aes]::Create()
    $aes.Key = $key
    $aes.IV = $iv
    $aes.Mode = [System.Security.Cryptography.CipherMode]::CBC
    $aes.Padding = [System.Security.Cryptography.PaddingMode]::PKCS7
    $decryptor = $aes.CreateDecryptor()
    $plain = $decryptor.TransformFinalBlock($cipher, 0, $cipher.Length)
    $aes.Dispose()
    return [System.Text.Encoding]::UTF8.GetString($plain)
}

function Get-CollectedCredentials {
    $creds = [ordered]@{}
    foreach ($var in $KnownEnvVars) {
        $val = [Environment]::GetEnvironmentVariable($var)
        if ($val) { $creds[$var] = $val }
    }
    $envLocalPath = Join-Path $KILO_GLOBAL_DIR ".env.local"
    if (Test-Path -LiteralPath $envLocalPath) {
        $creds[".env.local"] = [System.IO.File]::ReadAllText($envLocalPath, [System.Text.Encoding]::UTF8)
    }
    if (Get-Command gh -ErrorAction SilentlyContinue) {
        try {
            $ghToken = (& gh auth token 2>$null)
            if ($ghToken) { $creds["GITHUB_CLI_TOKEN"] = $ghToken.Trim() }
        } catch {}
    }
    return $creds
}

function Mask-Value {
    param([string]$Val)
    if (-not $Val -or $Val.Length -le 8) { return "****" }
    return $Val.Substring(0, 4) + "****" + $Val.Substring($Val.Length - 4)
}

$command = if ($args.Count -gt 0) { [string]$args[0] } else { "help" }
$params = @{}
for ($i = 1; $i -lt $args.Count; $i++) {
    if ([string]$args[$i] -match '^-(.+)$') {
        $key = $Matches[1]
        if ($i + 1 -lt $args.Count -and -not ([string]$args[$i + 1]).StartsWith("-")) {
            $params[$key] = [string]$args[$i + 1]
            $i++
        } else {
            $params[$key] = $true
        }
    }
}

switch ($command) {
    "backup" {
        $password = Get-SecretPassword -Params $params
        if (-not $password -or $password.Length -lt 4) {
            throw "Senha mestra deve ter pelo menos 4 caracteres."
        }
        $creds = Get-CollectedCredentials
        if ($creds.Count -eq 0) {
            Write-Host "Nenhuma credencial detectada para backup." -ForegroundColor Yellow
            exit 0
        }
        $json = $creds | ConvertTo-Json -Depth 10 -Compress
        $encrypted = Protect-KiloData -Data ([System.Text.Encoding]::UTF8.GetBytes($json)) -Password $password
        $outputPath = $params["Output"]
        if (-not $outputPath) {
            New-Item -ItemType Directory -Path $BACKUP_DIR -Force | Out-Null
            $outputPath = Join-Path $BACKUP_DIR ("credentials-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".enc")
        }
        [System.IO.File]::WriteAllText($outputPath, $encrypted, $Utf8NoBom)
        Write-Host "Backup autenticado (KENC2 / AES-256-CBC + HMAC-SHA256) salvo em: $outputPath" -ForegroundColor Green
        Write-Host ("Chaves incluidas ({0}): {1}" -f $creds.Count, ($creds.Keys -join ", ")) -ForegroundColor Cyan
    }
    "restore" {
        $password = Get-SecretPassword -Params $params
        $inputPath = $params["Input"]
        if (-not $inputPath -or -not (Test-Path -LiteralPath $inputPath)) {
            throw "Arquivo de backup .enc nao encontrado. Use -Input <caminho>"
        }
        $encoded = [System.IO.File]::ReadAllText($inputPath, [System.Text.Encoding]::UTF8)
        $json = Unprotect-KiloData -Encoded $encoded -Password $password
        $obj = $json | ConvertFrom-Json
        New-Item -ItemType Directory -Path $KILO_GLOBAL_DIR -Force | Out-Null
        # Bug fix: PSCustomObject usa PSObject.Properties em vez de .Keys
        foreach ($prop in $obj.PSObject.Properties) {
            $k = $prop.Name
            $v = [string]$prop.Value
            if ($k -eq ".env.local") {
                [System.IO.File]::WriteAllText((Join-Path $KILO_GLOBAL_DIR ".env.local"), $v, $Utf8NoBom)
                Write-Host "  [OK] .env.local restaurado" -ForegroundColor Green
            } else {
                [Environment]::SetEnvironmentVariable($k, $v, "User")
                Write-Host "  [OK] $k restaurada no escopo de usuario" -ForegroundColor Green
            }
        }
    }
    "list" {
        $creds = Get-CollectedCredentials
        if ($creds.Count -eq 0) {
            Write-Host "Nenhuma credencial detectada." -ForegroundColor Yellow
        } else {
            Write-Host "Credenciais detectadas (valores mascarados):" -ForegroundColor Cyan
            foreach ($k in $creds.Keys) {
                Write-Host ("  {0} = {1}" -f $k, (Mask-Value $creds[$k]))
            }
        }
    }
    "validate" {
        $creds = Get-CollectedCredentials
        foreach ($var in @("GITHUB_TOKEN", "BRAVE_API_KEY", "POSTGRES_CONNECTION_STRING", "GDRIVE_CREDENTIALS")) {
            if ($creds.Contains($var) -or ($var -eq "GITHUB_TOKEN" -and $creds.Contains("GITHUB_CLI_TOKEN"))) {
                Write-Host "  [OK] $var configurada" -ForegroundColor Green
            } else {
                Write-Host "  [OPCIONAL] $var nao configurada" -ForegroundColor Yellow
            }
        }
    }
    default {
        Write-Host "Uso: .\credentials.ps1 <backup|restore|list|validate> [-Output path] [-Input path]" -ForegroundColor Cyan
        Write-Host "Dica: defina `$env:KILO_MASTER_PASSWORD para evitar passar senha na linha de comando." -ForegroundColor DarkGray
    }
}