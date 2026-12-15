param(
    [Parameter(Position = 0)]
    [ValidateSet('on', 'off')]
    [string]$Action
)

$ErrorActionPreference = 'Stop'

$Dir       = Split-Path -Parent $MyInvocation.MyCommand.Path
$CaSrc     = Join-Path $Dir 'mitmproxy-ca-cert.pem'
$PassFile  = Join-Path $Dir '.password'
$CaDst     = Join-Path $env:APPDATA 'opencode\mitmproxy-ca.pem'
$ProxyHost = '174.128.205.143'
$ProxyPort = '3128'
$ProxyUser = 'opencode'

# Lokasi umum binary opencode di Windows, dicek berurutan.
$OcCandidates = @(
    (Join-Path $env:LOCALAPPDATA "Programs\ai.opencode.desktop\resources\opencode-cli.exe"),
    (Join-Path $env:USERPROFILE ".opencode\bin\opencode.exe"),
    (Join-Path $env:LOCALAPPDATA "opencode\opencode.exe"),
    (Join-Path $env:USERPROFILE ".bun\bin\opencode.exe"),
    (Join-Path $env:APPDATA "npm\opencode.cmd")
)

$script:OcExe = $null

function Resolve-Opencode {
    foreach ($candidate in $OcCandidates) {
        if (-not [string]::IsNullOrEmpty($candidate) -and (Test-Path -LiteralPath $candidate)) {
            $script:OcExe = $candidate
            Write-Host "[i] opencode ditemukan: $candidate"
            return $true
        }
    }

    $inPath = Get-Command opencode -ErrorAction SilentlyContinue
    if ($inPath) {
        $script:OcExe = $inPath.Source
        Write-Host "[i] opencode ditemukan di PATH: $($inPath.Source)"
        return $true
    }

    Write-Host '[x] opencode tidak ditemukan di komputer ini.'
    Write-Host '    Script mencari di lokasi berikut:'
    foreach ($candidate in $OcCandidates) {
        Write-Host "      - $candidate"
    }
    Write-Host '    Pasang OpenCode atau tambahkan folder opencode ke PATH, lalu jalankan setup lagi.'
    return $false
}

function Read-ProxyPassword {
    if (Test-Path -LiteralPath $PassFile) {
        $pw = (Get-Content -LiteralPath $PassFile -Raw).Trim()
        if ([string]::IsNullOrEmpty($pw)) {
            throw "$PassFile kosong. Hapus file itu lalu jalankan 'on' lagi."
        }
        Write-Host "[i] Password dibaca dari $PassFile"
        return $pw
    }

    Write-Host 'Password proxy belum tersimpan.'
    $secure = Read-Host 'Password proxy' -AsSecureString
    $pw = [System.Net.NetworkCredential]::new('', $secure).Password
    if ([string]::IsNullOrEmpty($pw)) {
        throw 'Password tidak boleh kosong.'
    }

    [System.IO.File]::WriteAllText($PassFile, "$pw`n")
    try {
        $user = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
        & icacls $PassFile /inheritance:r /grant "${user}:F" | Out-Null
    } catch {
        Write-Warning "Gagal membatasi izin $PassFile : $($_.Exception.Message)"
    }
    Write-Host "[i] Password disimpan di $PassFile"
    return $pw
}

function Get-ProxyUrl {
    param([string]$Password)
    $u = [uri]::EscapeDataString($ProxyUser)
    $p = [uri]::EscapeDataString($Password)
    return "http://${u}:${p}@${ProxyHost}:${ProxyPort}"
}

if (-not $Action) {
    $Action = (Read-Host 'Ketik on atau off').Trim().ToLowerInvariant()
}

switch ($Action) {
    'on' {
        if (-not (Resolve-Opencode)) { return }
        if (-not (Test-Path -LiteralPath $CaSrc)) {
            throw "Sertifikat CA tidak ditemukan: $CaSrc"
        }

        $pw = Read-ProxyPassword

        $caDir = Split-Path -Parent $CaDst
        New-Item -ItemType Directory -Force -Path $caDir | Out-Null
        Copy-Item -LiteralPath $CaSrc -Destination $CaDst -Force
        Write-Host "[i] CA dipasang di $CaDst"

        $url = Get-ProxyUrl -Password $pw
        & $script:OcExe service set env HTTPS_PROXY $url
        & $script:OcExe service set env HTTP_PROXY  $url
        & $script:OcExe service set env NODE_EXTRA_CA_CERTS $CaDst
        & $script:OcExe service start

        Write-Host '[ok] Proxy AKTIF. Jalankan satu request model untuk menguji jalur keluar.'
    }

    'off' {
        if (-not (Resolve-Opencode)) { return }

        & $script:OcExe service unset env HTTPS_PROXY 2>$null
        & $script:OcExe service unset env HTTP_PROXY  2>$null
        & $script:OcExe service unset env NODE_EXTRA_CA_CERTS 2>$null
        & $script:OcExe service start 2>$null

        Write-Host '[ok] Proxy NONAKTIF. File .password dan CA tetap disimpan.'
    }
}
