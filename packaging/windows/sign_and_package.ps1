$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = (Resolve-Path (Join-Path $scriptDir "..\..")).Path
$appExe = Join-Path $repoRoot "dist\FlashRead\bin\FlashRead.exe"
$issPath = Join-Path $scriptDir "FlashRead.iss"
$cerPath = Join-Path $scriptDir "FlashReadLocalCert.cer"
$setupExe = Join-Path $repoRoot "dist\FlashRead-Setup-1.0.0.exe"

if (-not (Test-Path $appExe)) {
    throw "Cannot find built binary: $appExe"
}

# 1. Locate signtool.exe
$signtool = Get-ChildItem "C:\Program Files (x86)\Windows Kits\10\bin\*\x64\signtool.exe" -ErrorAction SilentlyContinue |
    Sort-Object FullName -Descending |
    Select-Object -First 1 -ExpandProperty FullName
if (-not $signtool) {
    throw "signtool.exe not found under Windows Kits 10"
}
Write-Host "[1/5] Using signtool: $signtool"

# 2. Ensure local free code signing certificate exists
$certSubject = "CN=FlashRead Local Publisher"
$cert = Get-ChildItem Cert:\CurrentUser\My |
    Where-Object { $_.Subject -eq $certSubject -and $_.HasPrivateKey -and $_.NotAfter -gt (Get-Date).AddMonths(1) } |
    Sort-Object NotAfter -Descending |
    Select-Object -First 1

if (-not $cert) {
    Write-Host "[2/5] Creating free self-signed SHA-256 CodeSigning certificate..."
    $cert = New-SelfSignedCertificate `
        -Type CodeSigningCert `
        -Subject $certSubject `
        -FriendlyName "FlashRead Local Code Signing" `
        -KeyAlgorithm RSA `
        -KeyLength 2048 `
        -HashAlgorithm SHA256 `
        -CertStoreLocation "Cert:\CurrentUser\My" `
        -NotAfter (Get-Date).AddYears(5)
} else {
    Write-Host "[2/5] Reusing existing local certificate: $($cert.Thumbprint)"
}

# 3. Export .cer and trust it in LocalMachine\Root & LocalMachine\TrustedPublisher
Export-Certificate -Cert $cert -FilePath $cerPath -Type CERT -Force | Out-Null
Write-Host "[3/5] Exported public cert: $cerPath"

foreach ($storePath in @("Cert:\LocalMachine\Root", "Cert:\LocalMachine\TrustedPublisher")) {
    $exists = Get-ChildItem $storePath | Where-Object { $_.Thumbprint -eq $cert.Thumbprint }
    if (-not $exists) {
        Import-Certificate -FilePath $cerPath -CertStoreLocation $storePath | Out-Null
        Write-Host "      Trusted certificate in $storePath"
    } else {
        Write-Host "      Certificate already trusted in $storePath"
    }
}

function Sign-Exe {
    param([Parameter(Mandatory=$true)][string]$FilePath)

    Write-Host "      Signing $FilePath ..."
    & $signtool sign /sha1 $cert.Thumbprint /fd SHA256 /d "FlashRead" /tr "http://timestamp.digicert.com" /td SHA256 $FilePath
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Timestamp server failed; retrying signature without timestamp..."
        & $signtool sign /sha1 $cert.Thumbprint /fd SHA256 /d "FlashRead" $FilePath
        if ($LASTEXITCODE -ne 0) {
            throw "signtool failed for $FilePath with exit code $LASTEXITCODE"
        }
    }

    $sig = Get-AuthenticodeSignature $FilePath
    if ($sig.Status -ne "Valid") {
        throw "Signature verification failed for $FilePath : Status=$($sig.Status) ($($sig.StatusMessage))"
    }
    & icacls $FilePath /setintegritylevel Medium | Out-Null
    Write-Host "      Verified signature Valid: $FilePath"
}

# 4. Sign FlashRead.exe before bundling into setup
Write-Host "[4/5] Signing main application binary..."
Sign-Exe -FilePath $appExe

# 5. Locate ISCC.exe, ensure UTF-8 BOM on .iss, compile installer, and sign installer
$isccCandidates = @(
    "C:\Program Files (x86)\Inno Setup 6\ISCC.exe",
    "C:\Program Files\Inno Setup 6\ISCC.exe",
    "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
)
$iscc = $isccCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) {
    throw "Inno Setup 6 (ISCC.exe) not found"
}

# Ensure UTF-8 with BOM so Inno Setup parses Chinese task labels properly
$issContent = Get-Content -Path $issPath -Raw -Encoding UTF8
[System.IO.File]::WriteAllText($issPath, $issContent, (New-Object System.Text.UTF8Encoding($true)))

Write-Host "[5/5] Compiling installer with ISCC: $iscc"
& $iscc $issPath
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $setupExe)) {
    throw "ISCC compilation failed with exit code $LASTEXITCODE"
}

Sign-Exe -FilePath $setupExe
Write-Host "SUCCESS: Installer ready at $setupExe"
