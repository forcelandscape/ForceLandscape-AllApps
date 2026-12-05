$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$fsKok = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$isWin11 = ([Environment]::OSVersion.Version.Build -ge 22000)

function Find-ToolFile([string]$RelUsb, [string]$LocalPath) {
    if ($LocalPath -and (Test-Path -LiteralPath $LocalPath)) { return $LocalPath }
    foreach ($root in @($fsKok, "C:\")) {
        $p = Join-Path $root $RelUsb
        if (Test-Path -LiteralPath $p) { return $p }
    }
    foreach ($d in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
        $p = Join-Path "$($d.Name):\" $RelUsb
        if (Test-Path -LiteralPath $p) { return $p }
    }
    return $null
}
function Get-ShaOkFile([string]$Url, [string]$Sha, [string]$OutFile) {
    New-Item -ItemType Directory -Path (Split-Path -Parent $OutFile) -Force | Out-Null
    if (Test-Path -LiteralPath $OutFile) {
        if ((Get-FileHash -LiteralPath $OutFile -Algorithm SHA256).Hash -ieq $Sha) { return $OutFile }
    }
    $tmp = "$OutFile.indiriliyor"
    & curl.exe -fL --retry 2 --connect-timeout 20 -o "$tmp" "$Url"
    if ($LASTEXITCODE -eq 0 -and (Test-Path $tmp) -and ((Get-FileHash $tmp -Algorithm SHA256).Hash -ieq $Sha)) {
        Move-Item -LiteralPath $tmp -Destination $OutFile -Force
        return $OutFile
    }
    Write-Host "[RED] Indirme veya SHA-256 dogrulamasi basarisiz: $Url" -ForegroundColor Red
    return $null
}

$rehberYol = "C:\Tools\WinUtil\OKU_Ghost_ve_Resmi_Windows_Ince_Ayar_Rehberi.txt"
while ($true) {
    Clear-Host
    Write-Host "==================================================================" -ForegroundColor Cyan
    Write-Host "  WINUTIL & INCE AYAR MERKEZI (v5 — Geri Alinabilir / Dogrulanmis)" -ForegroundColor Cyan
    Write-Host "==================================================================" -ForegroundColor Cyan
    Write-Host "  [1] WinUtil Guvenli Baslat (Sabit 26.11.13 — geri yukleme + .reg yedek + fark raporu)"
    Write-Host "  [2] WinUtil En Guncel Surumu Indir & Baslat (GitHub sha256 digest ZORUNLU)"
    Write-Host "  [3] Son WinUtil Servis Degisikliklerini GERI AL (.reg) / rstrui ac"
    Write-Host "  [4] O&O ShutUp10++ Ac (en guvenli telemetri/gizlilik araci; her ayar geri alinir)"
    Write-Host "  [5] privacy.sexy Kur / Ac (acik kaynak; her ayarin 'Revert' betigi var)"
    Write-Host "  [6] Sophia Script Ac (Win10/Win11 — once Sophia.ps1 onay kutularini duzenle!)"
    Write-Host "  [7] WinUtil Yedek Klasorunu Ac (C:\Tools\WinUtil\Yedekler)"
    Write-Host "  [8] Ince Ayar & Ghost Spectre 'NELERE BASMAMALIYIM' Rehberi"
    Write-Host "  [0] Cikis"
    Write-Host ""
    $s = (Read-Host "Secimin").Trim()
    switch ($s) {
        "1" { & powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "WinUtil_Guvenli_Baslat.ps1") }
        "2" { & powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "WinUtil_Guvenli_Baslat.ps1") -EnGuncelSurumuIndir }
        "3" { & powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "WinUtil_Guvenli_Baslat.ps1") -SadeceGeriAl; pause }
        "4" {
            $oo = Find-ToolFile -RelUsb "Programlar\Tasinabilir\OOSU10\OOSU10.exe" -LocalPath "C:\Tools\OOSU10\OOSU10.exe"
            if ($oo -and ((Get-FileHash $oo -Algorithm SHA256).Hash -ieq "ea2790422aa81d62f22ae93e995c205d4d7a6ac9825877cf34ad4e65a8253ece")) {
                Write-Host "[OK] O&O ShutUp10++ SHA-256 dogrulandi. Acinca: Actions > Create restore point > Apply only recommended settings." -ForegroundColor Green
                Start-Process -FilePath $oo
            } else {
                $f = Get-ShaOkFile -Url "https://package.oo-software.com/winget/shutup10/3.7.1143/ooshutup10_3.7.1143_x64.exe" -Sha "ea2790422aa81d62f22ae93e995c205d4d7a6ac9825877cf34ad4e65a8253ece" -OutFile "C:\Tools\OOSU10\OOSU10.exe"
                if ($f) { Start-Process -FilePath $f }
            }
            Start-Sleep -Seconds 2
        }
        "5" {
            $psExe = @("$env:LOCALAPPDATA\Programs\privacy.sexy\privacy.sexy.exe", "$env:ProgramFiles\privacy.sexy\privacy.sexy.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
            if ($psExe) { Start-Process $psExe }
            else {
                $f = Get-ShaOkFile -Url "https://github.com/undergroundwires/privacy.sexy/releases/download/0.13.8/privacy.sexy-Setup-0.13.8.exe" -Sha "0bb77a78565591ca475cf5f70880895653253266bc153034402b33f6be1d601b" -OutFile "$env:TEMP\privacy.sexy-Setup-0.13.8.exe"
                if ($f) {
                    Start-Process -FilePath $f -ArgumentList "/S" -Wait
                    Start-Sleep -Seconds 2
                    $psExe2 = @("$env:LOCALAPPDATA\Programs\privacy.sexy\privacy.sexy.exe", "$env:ProgramFiles\privacy.sexy\privacy.sexy.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
                    if ($psExe2) { Start-Process $psExe2 } else { Start-Process "https://privacy.sexy/" }
                }
            }
            Start-Sleep -Seconds 2
        }
        "6" {
            $rel = if ($isWin11) { "Programlar\Tasinabilir\Sophia_Script_Win11" } else { "Programlar\Tasinabilir\Sophia_Script_Win10" }
            $zipUrl = if ($isWin11) { "https://github.com/farag2/Sophia-Script-for-Windows/releases/download/8.1.0/Sophia.Script.for.Windows.11.v8.1.0.zip" } else { "https://github.com/farag2/Sophia-Script-for-Windows/releases/download/8.1.0/Sophia.Script.for.Windows.10.v7.1.0.zip" }
            $zipSha = if ($isWin11) { "13ff055baca088d394202de48a12c4448ca56b49ce496b78ddc6299462e24040" } else { "ecc11da7632033a8481bf11079b51bbc4f04e028b8ddb617f319d0e7634a2b0b" }
            $dstD = if ($isWin11) { "C:\Tools\Sophia_Script_Win11" } else { "C:\Tools\Sophia_Script_Win10" }
            $sophiaPs1 = Get-ChildItem -Path $dstD -Filter "Sophia.ps1" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
            if (-not $sophiaPs1) {
                $usbS = Find-ToolFile -RelUsb "$rel\Sophia.ps1" -LocalPath ""
                if (-not $usbS) {
                    $usbD = Find-ToolFile -RelUsb $rel -LocalPath ""
                    if ($usbD) { $usbS = Get-ChildItem -Path $usbD -Filter "Sophia.ps1" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1 }
                }
                if ($usbS -and (Test-Path -LiteralPath $usbS)) {
                    New-Item -ItemType Directory -Path $dstD -Force | Out-Null
                    $usbSDir = if ($usbS -is [System.IO.FileInfo]) { $usbS.DirectoryName } else { Split-Path -Parent ([string]$usbS) }
                    if ($usbSDir) { Copy-Item -Path (Join-Path $usbSDir "*") -Destination $dstD -Recurse -Force }
                } else {
                    $zf = Get-ShaOkFile -Url $zipUrl -Sha $zipSha -OutFile "$env:TEMP\sophia_pinned.zip"
                    if ($zf) { Expand-Archive -LiteralPath $zf -DestinationPath $dstD -Force }
                }
                Get-ChildItem -Path $dstD -Recurse -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue
                $sophiaPs1 = Get-ChildItem -Path $dstD -Filter "Sophia.ps1" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
            }
            if ($sophiaPs1) {
                Write-Host "`nSophia Script klasoru: $($sophiaPs1.DirectoryName)" -ForegroundColor Cyan
                Write-Host "ONEMLI: Sophia.ps1 icinde fonksiyonlarin yanindaki kutucuklarda neyin calisacagini secersin." -ForegroundColor Yellow
                Write-Host "Xbox/Store/OneDrive/Yazici ile ilgili satirlari oyun/yazici kullaniyorsan YORUMDA ('#') birak!" -ForegroundColor Yellow
                Start-Process notepad.exe $sophiaPs1.FullName
                Start-Process explorer.exe $sophiaPs1.DirectoryName
                $runS = Read-Host "Duzenlemeyi bitirdiysen simdi calistirilsin mi? (E/h)"
                if ($runS -ieq "E") {
                    $wrapper = Join-Path $sophiaPs1.DirectoryName "Wrapper.ps1"
                    if (Test-Path $wrapper) { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $wrapper }
                    else { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $sophiaPs1.FullName }
                    pause
                }
            } else { Write-Host "Sophia Script hazirlanamadi." -ForegroundColor Red; pause }
        }
        "7" { New-Item -ItemType Directory -Path "C:\Tools\WinUtil\Yedekler" -Force | Out-Null; Start-Process explorer.exe "C:\Tools\WinUtil\Yedekler" }
        "8" {
            $metin = @"
WINUTIL & INCE AYAR MERKEZI — PRATIK KARAR REHBERI (v5)
======================================================
1) GHOST SPECTRE WIN11 (ozellikle Superlite / Compact):
   Sistemin bilesenleri (Edge, Store, Xbox, bazen Defender/Update/Spooler) zaten kirpilmistir.
   - WinUtil > Tweaks > 'Standard / Minimal Debloat' preset'ine KORLEMESINE UYGULA DEME!
   - Sadece su bireysel kutulari isaretle:
       * Disable Telemetry, Disable Activity History, Disable Consumer Features
       * Disable Bing Search in Start, Disable Lockscreen Ads/Tips
       * Show File Extensions, Show Hidden Files, Disable Sticky Keys, NumLock on Boot
       * Classic Right-Click Menu (Win11)
       * Updates > Security Settings (buyuk surum yukseltmelerini erteler, SE menusunu korur)
   - Xbox PC Game Pass / EA App / Riot Valorant-LoL kullaniyorsan Xbox/Store/Edge(WebView2) KALDIRMA!
   - Once Format_Sonrasi\3_Ghost_Saglik_Kontrol... calistir: Admin Filter + WebView2 + Spooler notuna bak.

2) RESMI WINDOWS 10 / 11 (temiz Microsoft kurulumu):
   - En dengeli sira:
     a) O&O ShutUp10++ -> Actions > Create restore point > 'Apply only recommended settings'
        ('Recommended + somewhat recommended' bazen Defender/SmartScreen veya bildirimleri fazla kisitlar.)
     b) WinUtil > Desktop preset (Xbox/Store/OneDrive/Yazici kullandigin bilesenleri CIKAR) > Run Tweaks.
     c) Microsoft Store uygulamalarini 'Remove bloatware' ile temizle (Store'un kendisini SILME).

3) ARAC KARSILASTIRMASI (hangisini ne zaman kullanmalisin?):
   - O&O ShutUp10++      : En guvenli ilk adim. Tek EXE, her anahtarin aciklamasi + fabrika donusu var.
   - WinUtil             : Guncel, gorsel, Winget kurulum + tweak + update politikasi + servis onarimi tek yerde.
   - privacy.sexy        : En seffaf acik kaynak; her kuralin ne yaptigini ve 'Revert' betigini gosterir.
   - Sophia Script       : En detayli PowerShell betigi; mutlaka once Sophia.ps1 icindeki secimleri oku/duzenle.
   - Ghost Toolbox       : SADECE Ghost'un kendi icindeki kopyayi kullan (C:\Windows\GhostToolbox); internetten indirme!

4) Arayuz (Baslat / Gorev cubugu):
   - Win11 klasik sag tik icin once WinUtil 'Classic Right-Click Menu' yeterli (0 uyumsuzluk).
   - Kucuk gorev cubugu / saat-saniye / orta tik kapatma: Windhawk (moduler, guncellemelerde daha az kirilir).
   - ExplorerPatcher: Gercek Win10 gorev cubugu verir ama Windows surum yukseltmelerinde explorer cokme
     riski tasir; Open-Shell / StartAllBack / Ghost SE Start menu ile AYNI ANDA KURMA!
     Cokerse: Ctrl+Shift+Esc > Run new task > cmd > "C:\Program Files\ExplorerPatcher\ep_setup.exe" /uninstall

5) Bir sey bozulursa GERI DONUS SIRASI:
   1) 6_WinUtil_ve_Ince_Ayar_Merkezi -> [3] (Servis Start .reg geri yukle) -> Yeniden baslat.
   2) rstrui.exe -> 'WinUtil_Oncesi_...' geri yukleme noktasi.
   3) Cift_Boot_Sihirbazi -> [4] Ghost Win11 Oyun ve Uyumluluk Onarimi (WebView2 / Admin Filter / fTPM).
"@
            New-Item -ItemType Directory -Path (Split-Path -Parent $rehberYol) -Force | Out-Null
            [System.IO.File]::WriteAllText($rehberYol, $metin, (New-Object System.Text.UTF8Encoding($true)))
            Start-Process notepad.exe $rehberYol
        }
        "0" { exit 0 }
        "" { exit 0 }
        default { Start-Sleep -Milliseconds 500 }
    }
}
