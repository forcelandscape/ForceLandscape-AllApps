[CmdletBinding()]
param([switch]$SadeceRapor)
$ErrorActionPreference = "Continue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$ciftBootKok = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$yedekKok = Join-Path $ciftBootKok "Yedekler"
New-Item -ItemType Directory -Path $yedekKok -Force | Out-Null
$damga = Get-Date -Format "yyyyMMdd_HHmmss"
$satirlar = New-Object System.Collections.Generic.List[string]
function Log([string]$m, [string]$c = "Gray") { Write-Host $m -ForegroundColor $c; $satirlar.Add($m) }

Clear-Host
Log "============================================================" Cyan
Log " GHOST WIN11 — OYUN, VANGUARD, XBOX ve UYUMLULUK SİHİRBAZI" Cyan
Log "============================================================" Cyan

$cv = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion"
$build = [int]$cv.CurrentBuildNumber
$ghostVar = (Test-Path "C:\Windows\GhostToolbox") -or (Test-Path "C:\GhostToolbox") -or ($cv.BuildLabEx -match "Ghost") -or ((Get-ChildItem "C:\Windows" -Filter "*ghost*" -ErrorAction SilentlyContinue).Count -gt 0)
Log "Surum: $($cv.ProductName) | Build $build.$($cv.UBR) | Edition: $($cv.EditionID)" White
Log "Ghost Spectre izi: $ghostVar" Gray

# 1) UAC / Admin Filter
$pol = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System"
Log "`n[1] UAC / Admin Filter (Xbox, Store ve Riot Vanguard icin ZORUNLU)" Cyan
Log "    EnableLUA = $($pol.EnableLUA)  (1 olmali) | FilterAdministratorToken = $($pol.FilterAdministratorToken)" $(if ($pol.EnableLUA -eq 1) { "Green" } else { "Red" })
if (-not $SadeceRapor -and $pol.EnableLUA -ne 1) {
    Log "    UAC kapali! Valorant (Vanguard) ve Microsoft Store/UWP uygulamalari UAC kapaliyken sorun cikarir." Yellow
    $c = Read-Host "    UAC (EnableLUA=1) acilsin mi? Yeniden baslatma gerekir (E/H)"
    if ($c -ieq "E") {
        Set-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" -Name EnableLUA -Value 1 -Type DWord
        Log "    [OK] EnableLUA=1 yapildi. Yeniden baslatinca aktif olur." Green
    }
}
if ($ghostVar) {
    Log "    Not: Yerlesik Administrator hesabiyla Store/Xbox acmada sorun yasarsan Ghost Toolbox'ta 'Admin Filter'" Gray
    Log "    (OP1 > 6 veya OP42 > 16) secenegini ENABLE yapman gerekebilir." Gray
}

# 2) TPM + Secure Boot (Valorant / Faceit / Win11)
Log "`n[2] TPM 2.0 + Secure Boot (Valorant / Vanguard / Windows 11)" Cyan
try {
    $tpm = Get-Tpm -ErrorAction Stop
    $spec = (Get-CimInstance -Namespace root\cimv2\security\microsofttpm -ClassName Win32_Tpm -ErrorAction SilentlyContinue).SpecVersion
    Log "    TPM Hazir: $($tpm.TpmReady) | Surum: $spec" $(if ($tpm.TpmReady -and "$spec" -match "^2") { "Green" } else { "Yellow" })
} catch { Log "    TPM okunamadi. MSI BIOS > Settings > Security > Trusted Computing > AMD fTPM = Enabled" Yellow }
try {
    $sb = Confirm-SecureBootUEFI -ErrorAction Stop
    Log "    Secure Boot: $sb" $(if ($sb) { "Green" } else { "Yellow" })
    if (-not $sb) {
        Log "    Kurulum sirasinda kapattiysan, Valorant/Win11 icin simdi BIOS'tan tekrar ACABILIRSIN." Yellow
        Log "    (MSI B550: Settings > Advanced > Windows OS Configuration > Secure Boot = Enabled; BIOS UEFI/CSM = UEFI)" Gray
    }
} catch { Log "    Secure Boot: Legacy/CSM kipinde veya okunamadi." Yellow }

# 3) SVM (LDPlayer 9/14 icin)
Log "`n[3] Sanallastirma / SVM (LDPlayer 9 ve 14 icin)" Cyan
$virt = (Get-CimInstance Win32_Processor).VirtualizationFirmwareEnabled
Log "    BIOS Sanallastirma (SVM): $virt" $(if ($virt) { "Green" } else { "Yellow" })
if (-not $virt) { Log "    LDPlayer icin MSI BIOS > OC > CPU Features > SVM Mode = Enabled yap." Yellow }

# 4) WebView2 Runtime
Log "`n[4] Microsoft Edge WebView2 Runtime (Xbox, Insights/Overwolf, Antigravity Tools, Widgets)" Cyan
$wvPaths = @(
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}",
    "HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}",
    "HKCU:\Software\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"
)
$wvVer = $null
foreach ($p in $wvPaths) {
    $v = (Get-ItemProperty -Path $p -Name pv -ErrorAction SilentlyContinue).pv
    if ($v -and $v -ne "0.0.0.0") { $wvVer = $v; break }
}
if ($wvVer) {
    Log "    WebView2 kurulu: $wvVer" Green
} else {
    Log "    WebView2 YOK!" Yellow
    if (-not $SadeceRapor) {
        $c = Read-Host "    Resmi Microsoft WebView2 Runtime indirilip imzasi dogrulanarak kurulsun mu? (E/H)"
        if ($c -ieq "E") {
            $tmp = Join-Path $env:TEMP "MicrosoftEdgeWebView2Setup.exe"
            & curl.exe -fL --retry 2 -o "$tmp" "https://go.microsoft.com/fwlink/p/?LinkId=2124703"
            if ($LASTEXITCODE -eq 0 -and (Test-Path $tmp)) {
                $sig = Get-AuthenticodeSignature -LiteralPath $tmp
                if ($sig.Status -eq "Valid" -and $sig.SignerCertificate.Subject -match "Microsoft") {
                    Start-Process -FilePath $tmp -ArgumentList "/silent", "/install" -Wait
                    Log "    [OK] WebView2 Runtime kuruldu (Microsoft imzasi dogrulandi)." Green
                } else {
                    Log "    [RED] WebView2 imzasi gecersiz, kurulmadi!" Red
                }
                Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
            }
        }
    }
}

# 5) Print Spooler
Log "`n[5] Yazici Hizmeti (Print Spooler)" Cyan
$sp = Get-Service -Name Spooler -ErrorAction SilentlyContinue
if ($sp) {
    Log "    Spooler: $($sp.Status) / Baslangic: $($sp.StartType)" Gray
    if (-not $SadeceRapor -and ($sp.Status -ne "Running" -or $sp.StartType -eq "Disabled")) {
        $c = Read-Host "    Yazici kullaniyor musun? Spooler Otomatik + Baslat yapilsin mi? (E/H)"
        if ($c -ieq "E") {
            Set-Service -Name Spooler -StartupType Automatic
            Start-Service -Name Spooler
            Log "    [OK] Yazdirma Biriktiricisi acildi." Green
        }
    }
}

# 6) Xbox / Store servisleri
Log "`n[6] Microsoft Store / Xbox Servisleri" Cyan
$xboxSrv = @("AppXSvc", "ClipSVC", "InstallService", "LicenseManager", "XblAuthManager", "XblGameSave", "XboxGipSvc", "XboxNetApiSvc")
$kapali = @()
foreach ($sn in $xboxSrv) {
    $s = Get-Service -Name $sn -ErrorAction SilentlyContinue
    if ($s -and $s.StartType -eq "Disabled") { $kapali += $sn }
}
if ($kapali.Count -gt 0) {
    Log "    Devre disi servisler: $($kapali -join ', ')" Yellow
    if (-not $SadeceRapor) {
        $c = Read-Host "    Xbox / Store icin bu servisler 'Manuel' baslangica alinsin mi? (E/H)"
        if ($c -ieq "E") {
            foreach ($sn in $kapali) {
                try { Set-Service -Name $sn -StartupType Manual -ErrorAction Stop } catch {
                    & sc.exe config $sn start= demand | Out-Null
                }
            }
            Log "    [OK] Xbox/Store servisleri Manuel yapildi (gerektiginde otomatik calisir)." Green
        }
    }
} else {
    Log "    Kritik Store/Xbox servislerinde devre disi olan yok." Green
}

Log "`n[7] Son oneriler" Cyan
Log "  * VC++ x64 + x86: Format_Sonrasi\1_Surucu_ve_Temel_Kurulum_YONETICI.bat zaten kurar." Gray
Log "  * Windows 11 Turkce dil paketi: Ayarlar > Time & language > Language > Add Turkish." Gray
Log "    (Superlite'ta dil paketi inmezse Windows Update servisini gecici acip kur; sonra Toolbox ile kapatabilirsin.)" Gray
Log "  * Windows 10 notu: Standart destek 14 Ekim 2025'te bitti; Win10 kullanacaksan ESU kaydini kontrol et." Yellow

$r = Join-Path $yedekKok "Ghost_Win11_Uyumluluk_$damga.txt"
[System.IO.File]::WriteAllLines($r, $satirlar, (New-Object System.Text.UTF8Encoding($true)))
Log "`nRapor: $r" Green
