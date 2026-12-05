[CmdletBinding()]
param(
    [switch]$EnGuncelSurumuIndir,
    [switch]$YedekAlmadanGec,
    [switch]$SadeceGeriAl
)
$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$SabitSurum = "26.11.13"
$SabitSha = "e9d05a59d564b4fbb61fcfa1a594504a0f81e8d27c787119e72a99b57ddbe66d"
$SabitUrl = "https://github.com/ChrisTitusTech/winutil/releases/download/26.11.13/winutil.ps1"

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Log([string]$m, [string]$c = "Gray") { Write-Host $m -ForegroundColor $c }
function Get-SurucuKok([string]$p) { try { return [System.IO.Path]::GetPathRoot([System.IO.Path]::GetFullPath($p)) } catch { return "" } }

$wuDir = "C:\Tools\WinUtil"
New-Item -ItemType Directory -Path $wuDir -Force | Out-Null
$wuFile = Join-Path $wuDir "winutil.ps1"
$yedekKok = Join-Path $wuDir "Yedekler"
New-Item -ItemType Directory -Path $yedekKok -Force | Out-Null

function Get-SonYedek {
    return (Get-ChildItem -LiteralPath $yedekKok -Directory -Filter "WinUtil_Oncesi_*" -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1)
}

if ($SadeceGeriAl) {
    if (-not (Test-Admin)) { Log "[HATA] Yonetici olarak calistir!" Red; exit 1 }
    $son = Get-SonYedek
    if (-not $son) { Log "Geri alinacak WinUtil yedegi bulunamadi: $yedekKok" Yellow; exit 1 }
    $regF = Join-Path $son.FullName "Servisler_Start_Once.reg"
    Log "Son yedek: $($son.FullName)" Cyan
    if (Test-Path $regF) {
        & reg.exe import "$regF" | Out-Null
        Log "[OK] Servis baslangic (Start) degerleri eski haline donduruldu. Degisikligin etkili olmasi icin PC'yi yeniden baslat!" Green
    }
    $c = Read-Host "Ayrica Sistem Geri Yukleme (rstrui.exe) penceresi acilsin mi? (E/h)"
    if ($c -ine "h") { Start-Process rstrui.exe }
    exit 0
}

Clear-Host
Log "==================================================================" Cyan
Log "  WINUTIL GUVENLI BASLATICI (Chris Titus Tech — v5)" Cyan
Log "  'irm ... | iex' YOK! Once SHA-256, sonra geri yukleme + .reg yedegi." Cyan
Log "==================================================================" Cyan

if (-not (Test-Admin)) {
    Log "[BILGI] Yonetici hakkiyla yeniden baslatiliyor..." Yellow
    $argStr = "-STA -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    if ($EnGuncelSurumuIndir) { $argStr += " -EnGuncelSurumuIndir" }
    if ($YedekAlmadanGec) { $argStr += " -YedekAlmadanGec" }
    Start-Process powershell.exe -ArgumentList $argStr -Verb RunAs
    exit 0
}

# --- Sistem profili: Ghost Spectre mi, Resmi Windows mu? ---
$build = [Environment]::OSVersion.Version.Build
$isWin11 = ($build -ge 22000)
$ghostVar = (Test-Path "C:\Windows\GhostToolbox") -or (Test-Path "C:\GhostToolbox") -or (Test-Path "C:\Windows\System32\GhostToolbox")
$storeVar = [bool](Get-AppxPackage -Name "Microsoft.WindowsStore" -ErrorAction SilentlyContinue)
$spoolerVar = [bool](Get-Service -Name "Spooler" -ErrorAction SilentlyContinue)
$vanguardVar = [bool](Get-Service -Name "vgc" -ErrorAction SilentlyContinue)
$superliteSuphe = (-not $spoolerVar) -or ($ghostVar -and -not $storeVar)

Log ("Sistem: Windows {0} (Build {1}) | Ghost Toolbox: {2} | Store: {3} | Spooler: {4} | Vanguard(vgc): {5}" -f $(if ($isWin11) { "11" } else { "10" }), $build, $ghostVar, $storeVar, $spoolerVar, $vanguardVar) White
Log ""

if ($ghostVar -or $superliteSuphe) {
    Log "!!! GHOST SPECTRE / SUPERLITE MODU TESPIT EDILDI — DIKKATLILIK UYARISI !!!" Red
    Log "  YAPMA: 'Standard Debloat' veya 'Minimal Debloat' hazir preset'ine topluca UYGULA deme!" Yellow
    Log "  YAPMA: Xbox / Microsoft Store / Edge (WebView2) / Spooler / Windows Update servislerini kaldirmayi secme." Yellow
    Log "         (Zaten kirpilmis bilesenleri ikinci kez sokmeye calismak Store, Game Pass, EA App ve Vanguard'i bozar.)" DarkYellow
    Log "  GUVENLI SECEBILECEKLERIN (Tweaks sekmesinde TEK TEK isaretle):" Green
    Log "    - Disable Telemetry / Disable Activity History / Disable Consumer Features (Onerilen uygulama reklamlari)" Green
    Log "    - Disable Sticky Keys / NumLock on Startup / Show File Extensions / Hidden Files" Green
    if ($isWin11) { Log "    - Classic Right-Click Menu (Klasik sag tik menusu — Windhawk/EP'siz en temiz yol)" Green }
    Log "    - Disable Lockscreen Ads & Tips / Disable Bing Search in Start Menu" Green
    Log "    - Updates sekmesi: 'Security Settings (Delay Feature Updates)' buyuk surum guncellemelerinin SE temasini bozmasini onler." Green
    Log ""
} else {
    Log "[RESMI WINDOWS MODU] WinUtil 'Desktop' preset'i genel olarak uygundur; yine de:" Cyan
    Log "  - Oyun oynuyorsan (Xbox PC Game Pass / EA App / Riot) 'Remove Xbox' ve Store/Edge kaldirma SECME." Yellow
    Log "  - Yazici kullaniyorsan 'Print Spooler' servisini kapatma." Yellow
    Log ""
}

# --- 1) WinUtil betigini bul / indir ve SHA-256 dogrula ---
$beklenenSha = $SabitSha
if ($EnGuncelSurumuIndir) {
    Log "[1/4] GitHub releases/latest uzerinden en guncel WinUtil surumu sorgulaniyor..." Cyan
    try {
        $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/ChrisTitusTech/winutil/releases/latest" -Headers @{ "User-Agent" = "GhostRescue-v5" } -TimeoutSec 25
        $ast = $rel.assets | Where-Object { $_.name -eq "winutil.ps1" } | Select-Object -First 1
        if (-not $ast) { throw "winutil.ps1 varligi bulunamadi." }
        if ("$($ast.digest)" -notmatch "^sha256:([0-9a-fA-F]{64})$") {
            throw "GitHub bu surum icin sha256 digest yayinlamamis; dogrulanamayan guncel betik CALISTIRILMAZ (sabit 26.11.13 kullanilacak)."
        }
        $beklenenSha = $Matches[1].ToLower()
        $tmpNew = Join-Path $wuDir "winutil_yeni.ps1"
        & curl.exe -fL --retry 2 --connect-timeout 20 -o "$tmpNew" "$($ast.browser_download_url)"
        if ($LASTEXITCODE -ne 0) { throw "Indirme basarisiz." }
        if ((Get-Item $tmpNew).Length -ne [int64]$ast.size) { throw "Boyut uyusmadi." }
        if ((Get-FileHash $tmpNew -Algorithm SHA256).Hash.ToLower() -ne $beklenenSha) { throw "SHA-256 uyusmadi!" }
        Move-Item -LiteralPath $tmpNew -Destination $wuFile -Force
        Log "  [OK] Guncel surum ($($rel.tag_name)) GitHub digest + boyut ile dogrulandi." Green
    } catch {
        Log "  [UYARI] $($_.Exception.Message)" Yellow
        Log "  Guvenli sabit surume ($SabitSurum) donuluyor." Yellow
        $beklenenSha = $SabitSha
    }
}

if (-not (Test-Path -LiteralPath $wuFile) -or ((Get-FileHash -LiteralPath $wuFile -Algorithm SHA256).Hash.ToLower() -ne $SabitSha -and -not $EnGuncelSurumuIndir)) {
    # Once USB'deki dogrulanmis kopyayi ara
    $adaylar = New-Object System.Collections.Generic.List[string]
    $burasi = Get-SurucuKok $PSScriptRoot
    if ($burasi) {
        $adaylar.Add((Join-Path $burasi "Programlar\Tasinabilir\WinUtil\winutil.ps1"))
        $adaylar.Add((Join-Path $burasi "Programlar\Kisisel_Onbellek\winutil.ps1"))
    }
    foreach ($d in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
        if ($d.Name -eq "C") { continue }
        $adaylar.Add((Join-Path "$($d.Name):\" "Programlar\Tasinabilir\WinUtil\winutil.ps1"))
        $adaylar.Add((Join-Path "$($d.Name):\" "Programlar\Kisisel_Onbellek\winutil.ps1"))
    }
    $kopyalandi = $false
    foreach ($a in ($adaylar | Select-Object -Unique)) {
        if (Test-Path -LiteralPath $a) {
            $h = (Get-FileHash -LiteralPath $a -Algorithm SHA256).Hash.ToLower()
            if ($h -eq $SabitSha) {
                Copy-Item -LiteralPath $a -Destination $wuFile -Force
                Log "[1/4] USB'deki dogrulanmis WinUtil kopyasi alindi: $a" Green
                $kopyalandi = $true; break
            } else {
                Log "[RED] USB'deki winutil.ps1 hash'i tutmuyor ($h) — reddedildi!" Red
            }
        }
    }
    if (-not $kopyalandi -and ((Get-FileHash -LiteralPath $wuFile -Algorithm SHA256 -ErrorAction SilentlyContinue).Hash.ToLower() -ne $SabitSha)) {
        Log "[1/4] Resmi GitHub'dan sabit WinUtil $SabitSurum indiriliyor..." Cyan
        $tmpWu = Join-Path $wuDir "winutil_indirilen.ps1"
        & curl.exe -fL --retry 2 --connect-timeout 20 -o "$tmpWu" "$SabitUrl"
        if ($LASTEXITCODE -eq 0 -and (Test-Path $tmpWu) -and ((Get-FileHash $tmpWu -Algorithm SHA256).Hash.ToLower() -eq $SabitSha)) {
            Move-Item -LiteralPath $tmpWu -Destination $wuFile -Force
            Log "  [OK] Indirilen WinUtil SHA-256 dogrulandi." Green
        } else {
            Log "[HATA] WinUtil indirilemedi veya SHA-256 dogrulanamadi! Hicbir sey calistirilmadi." Red
            Read-Host "Kapatmak icin Enter"
            exit 1
        }
    }
} else {
    Log "[1/4] Yerel winutil.ps1 SHA-256 dogrulandi ($SabitSurum)." Green
}

# --- 2) Geri Yukleme Noktasi + Servis .reg / Politika .reg / Gorev CSV yedegi ---
$ts = Get-Date -Format "yyyyMMdd_HHmmss"
$snapDir = Join-Path $yedekKok "WinUtil_Oncesi_$ts"
if (-not $YedekAlmadanGec) {
    Log "[2/4] Geri yukleme noktasi ve servis/politika yedegi aliniyor..." Cyan
    New-Item -ItemType Directory -Path $snapDir -Force | Out-Null
    try {
        Enable-ComputerRestore -Drive "C:\" -ErrorAction SilentlyContinue
        New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" -Name "SystemRestorePointCreationFrequency" -Value 0 -PropertyType DWORD -Force -ErrorAction SilentlyContinue | Out-Null
        Checkpoint-Computer -Description "WinUtil_Oncesi_$ts" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
        Log "  [OK] Sistem geri yukleme noktasi: WinUtil_Oncesi_$ts" Green
    } catch {
        Log "  [BILGI] Geri yukleme noktasi alinamadi ($($_.Exception.Message)); .reg/CSV yedek devam ediyor." DarkYellow
    }
    # Servis Start degerlerini kompakt .reg olarak yaz (cift tiklayinca geri yuklenebilir!)
    $regSb = New-Object System.Text.StringBuilder
    [void]$regSb.AppendLine("Windows Registry Editor Version 5.00")
    $oncekiServis = Get-CimInstance Win32_Service -ErrorAction SilentlyContinue | Select-Object Name, DisplayName, StartMode, State
    foreach ($sv in $oncekiServis) {
        try {
            $stVal = (Get-ItemProperty -LiteralPath ("HKLM:\SYSTEM\CurrentControlSet\Services\" + $sv.Name) -Name Start -ErrorAction Stop).Start
            $hex = "{0:x8}" -f ([int]$stVal)
            [void]$regSb.AppendLine("")
            [void]$regSb.AppendLine("[HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\$($sv.Name)]")
            [void]$regSb.AppendLine('"Start"=dword:' + $hex)
        } catch {}
    }
    [System.IO.File]::WriteAllText((Join-Path $snapDir "Servisler_Start_Once.reg"), $regSb.ToString(), [System.Text.Encoding]::Unicode)
    $oncekiServis | Export-Csv -LiteralPath (Join-Path $snapDir "Servisler_Once.csv") -NoTypeInformation -Encoding UTF8
    Get-ScheduledTask -ErrorAction SilentlyContinue | Select-Object TaskName, TaskPath, State | Export-Csv -LiteralPath (Join-Path $snapDir "Gorevler_Once.csv") -NoTypeInformation -Encoding UTF8
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        foreach ($pol in @("HKLM\SOFTWARE\Policies", "HKCU\Software\Policies", "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies")) {
            if (Test-Path ("Registry::" + $pol)) {
                $kisa = ($pol -replace "\\", "_")
                & reg.exe export "$pol" (Join-Path $snapDir "$kisa`_Once.reg") /y 2>$null | Out-Null
            }
        }
    } finally { $ErrorActionPreference = $prevEap }
    $geriAlBat = @"
@echo off
net session >nul 2>&1
if %errorLevel% neq 0 (
    powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
reg.exe import "%~dp0Servisler_Start_Once.reg"
echo.
echo [OK] Servis baslangic degerleri geri yuklendi. PC'yi yeniden baslat!
echo Daha derin geri alma icin: rstrui.exe -> WinUtil_Oncesi_$ts
pause
"@
    [System.IO.File]::WriteAllText((Join-Path $snapDir "1_TIKLA_Servisleri_Geri_Al_YONETICI.bat"), $geriAlBat, [System.Text.Encoding]::ASCII)
    Log "  [OK] Anlik goruntu yedegi: $snapDir" Green
} else {
    Log "[2/4] -YedekAlmadanGec secildi (onerilmez!)." Yellow
}

# --- 3) WinUtil'i alt surecte calistir ---
Log "[3/4] WinUtil aciliyor (ayri PowerShell penceresi). Isin bitince WinUtil'i kapat..." Cyan
Log "      Bu pencere kapaninca once/sonra servis FARK RAPORU cikarilacak." DarkCyan
$onay = Read-Host "Devam edip WinUtil'i acmak icin Enter (iptal: N)"
if ($onay -ieq "N") { exit 0 }

$proc = Start-Process powershell.exe -ArgumentList "-NoProfile", "-STA", "-ExecutionPolicy", "Bypass", "-File", "`"$wuFile`"" -PassThru -Wait
Log "WinUtil kapandi (cikis kodu: $($proc.ExitCode))." Cyan

# --- 4) Sonra fark raporu ---
if (-not $YedekAlmadanGec -and (Test-Path (Join-Path $snapDir "Servisler_Once.csv"))) {
    Log "[4/4] Degisen servisler karsilastiriliyor..." Cyan
    $onceMap = @{}
    foreach ($r in (Import-Csv -LiteralPath (Join-Path $snapDir "Servisler_Once.csv"))) { $onceMap[$r.Name] = $r }
    $farklar = New-Object System.Collections.Generic.List[string]
    $farklar.Add("WINUTIL ONCE / SONRA SERVIS DEGISIKLIKLERI ($ts)")
    $farklar.Add("Geri almak icin: 1_TIKLA_Servisleri_Geri_Al_YONETICI.bat veya rstrui.exe")
    $farklar.Add("")
    foreach ($sv in (Get-CimInstance Win32_Service -ErrorAction SilentlyContinue)) {
        if ($onceMap.ContainsKey($sv.Name)) {
            $o = $onceMap[$sv.Name]
            if ($o.StartMode -ne [string]$sv.StartMode) {
                $farklar.Add(("  {0,-32} {1,-10} -> {2,-10} | {3}" -f $sv.Name, $o.StartMode, $sv.StartMode, $sv.DisplayName))
            }
        } else {
            $farklar.Add(("  [YENI SERVIS] {0} ({1})" -f $sv.Name, $sv.StartMode))
        }
    }
    $farkYol = Join-Path $snapDir "Degisen_Servisler_Raporu.txt"
    [System.IO.File]::WriteAllText($farkYol, ($farklar -join "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
    if ($farklar.Count -gt 3) {
        Log "  Degisen servis sayisi: $($farklar.Count - 3) -> $farkYol" Yellow
        Start-Process notepad.exe $farkYol
    } else {
        Log "  Servis baslangic turu degisikligi tespit edilmedi (sadece kayit/gorev ayari yapmis olabilirsin)." Green
    }
    Log "`nSorun cikarsa geri alma:" Green
    Log "  1) $snapDir\1_TIKLA_Servisleri_Geri_Al_YONETICI.bat" Cyan
    Log "  2) rstrui.exe -> WinUtil_Oncesi_$ts" Cyan
}
Read-Host "Cikmak icin Enter"
