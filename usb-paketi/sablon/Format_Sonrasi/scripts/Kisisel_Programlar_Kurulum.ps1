[CmdletBinding()]
param(
    [switch]$HepsiniKur,
    [string[]]$Kategori = @(),
    [string[]]$Uygulamalar = @(),
    [switch]$SadeceIndir,
    [switch]$IncludeAAF,
    [switch]$IncludeLDPlayer14,
    [switch]$ZorlaGuncelle,
    [switch]$Etkilesimsiz
)
$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$fsKok = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$katYol = Join-Path $fsKok "kisisel_programlar.json"
if (-not (Test-Path -LiteralPath $katYol)) { throw "Katalog bulunamadi: $katYol" }
$kat = Get-Content -LiteralPath $katYol -Raw -Encoding UTF8 | ConvertFrom-Json

# USB uzerinde mi calisiyoruz? USB salt-okunur olabilir diye onbellek once USB\Programlar\Kisisel_Onbellek denenir
$onbellek = Join-Path $fsKok "Programlar\Kisisel_Onbellek"
try { New-Item -ItemType Directory -Path $onbellek -Force | Out-Null }
catch { $onbellek = "C:\AG_Program_Onbellek"; New-Item -ItemType Directory -Path $onbellek -Force | Out-Null }

$raporKok = Join-Path $fsKok "Yedekler"
try { New-Item -ItemType Directory -Path $raporKok -Force | Out-Null } catch { $raporKok = $onbellek }
$damga = Get-Date -Format "yyyyMMdd_HHmmss"
$logYol = Join-Path $raporKok "Kisisel_Program_Kurulum_$damga.txt"
$jsonYol = Join-Path $raporKok "Kisisel_Program_Kurulum_$damga.json"
$sonuclar = New-Object System.Collections.Generic.List[object]
$logSatir = New-Object System.Collections.Generic.List[string]

function Log([string]$m, [string]$c = "Gray") {
    Write-Host $m -ForegroundColor $c
    $logSatir.Add(("[{0}] {1}" -f (Get-Date -Format "HH:mm:ss"), $m))
}
function Add-Sonuc([string]$Id, [string]$Ad, [string]$Durum, [string]$Detay = "") {
    $sonuclar.Add([pscustomobject]@{ id = $Id; name = $Ad; status = $Durum; detail = $Detay })
}
function Expand-P([string]$p) {
    if ([string]::IsNullOrWhiteSpace($p)) { return "" }
    $r = [Environment]::ExpandEnvironmentVariables($p)
    $r = $r.Replace("%ProgramFiles(x86)%", ${env:ProgramFiles(x86)})
    return $r
}
function Test-Kurulu($app) {
    if (-not $app.PSObject.Properties.Name -contains "detect_paths") { return $false }
    foreach ($raw in @($app.detect_paths)) {
        $p = Expand-P ([string]$raw)
        if (-not $p) { continue }
        if ($p -match "\*\*") {
            $base = $p.Split("*")[0].TrimEnd("\")
            $leaf = Split-Path -Leaf $p
            if ((Test-Path -LiteralPath $base) -and (Get-ChildItem -LiteralPath $base -Filter $leaf -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1)) { return $true }
        } elseif ($p -match '[*?]' -and $p -notmatch '[\[\]]') {
            if (Test-Path -Path $p) { return $true }
        } elseif (Test-Path -LiteralPath $p) { return $true }
    }
    return $false
}
function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Get-MasaustuProgramlar {
    # Public Desktop -> hem Administrator hem yeni kullanici masaustunde gorunur
    $pub = [Environment]::GetFolderPath("CommonDesktopDirectory")
    $d = Join-Path $pub "Programlar"
    New-Item -ItemType Directory -Path $d -Force | Out-Null
    return $d
}
function New-Lnk([string]$Hedef, [string]$Arguman, [string]$KisayolYolu, [string]$Ikon = "", [string]$CalismaDizin = "") {
    $ws = New-Object -ComObject WScript.Shell
    $sc = $ws.CreateShortcut($KisayolYolu)
    $sc.TargetPath = $Hedef
    if ($Arguman) { $sc.Arguments = $Arguman }
    if ($CalismaDizin) { $sc.WorkingDirectory = $CalismaDizin }
    if ($Ikon) { $sc.IconLocation = $Ikon }
    $sc.Save()
}
function Get-7zExe {
    foreach ($c in @(
        "C:\Program Files\7-Zip\7z.exe",
        (Join-Path $fsKok "Programlar\7-Zip_Portable\x64\7za.exe"),
        (Join-Path $fsKok "Programlar\7-Zip_Portable\7za.exe")
    )) { if (Test-Path -LiteralPath $c) { return $c } }
    return $null
}
function Test-ZipSaglam([string]$ZipPath) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    try { $z = [System.IO.Compression.ZipFile]::OpenRead($ZipPath); $n = $z.Entries.Count; $z.Dispose(); return ($n -gt 0) }
    catch { return $false }
}

function Test-DosyaGuvenli {
    param([string]$Dosya, $App, [string]$BeklenenSha = "", [int64]$BeklenenBoyut = 0)
    if (-not (Test-Path -LiteralPath $Dosya)) { return $false }
    $len = (Get-Item -LiteralPath $Dosya).Length
    if ($len -lt 100KB -and $App.id -ne "youtube_indirici" -and [System.IO.Path]::GetExtension($Dosya).ToLower() -notin @(".ps1", ".apk")) { Log "    [RED] Dosya cok kucuk ($len bayt) — HTML hata sayfasi olabilir." Red; return $false }
    if ($BeklenenBoyut -gt 0 -and $len -ne $BeklenenBoyut) { Log "    [RED] Boyut uyusmadi: $len != $BeklenenBoyut" Red; return $false }

    $shaOk = $false
    $shaVar = -not [string]::IsNullOrWhiteSpace($BeklenenSha)
    if ($shaVar) {
        $h = (Get-FileHash -LiteralPath $Dosya -Algorithm SHA256).Hash.ToLower()
        if ($h -ne $BeklenenSha.ToLower()) { Log "    [RED] SHA-256 UYUSMADI! ($h)" Red; return $false }
        $shaOk = $true
        Log "    [OK] SHA-256 dogrulandi." Green
    }

    # Canli GitHub API asset eslestirmesi (digest yayinlandiysa onu da zorunlu tut)
    if ($App.PSObject.Properties.Name -contains "github_api_tag_url" -and $App.github_api_tag_url) {
        try {
            $rel = Invoke-RestMethod -Uri $App.github_api_tag_url -Headers @{ "User-Agent" = "GhostRescue-v4" } -TimeoutSec 25
            $fn = Split-Path -Leaf ([uri]$App.urls[0]).AbsolutePath
            $ast = $rel.assets | Where-Object { $_.name -eq $fn } | Select-Object -First 1
            if (-not $ast -or [int64]$ast.size -ne $len) { Log "    [RED] Canli GitHub varlik boyutu eslesmedi!" Red; return $false }
            if ($ast.digest -and "$($ast.digest)" -match "^sha256:([0-9a-f]{64})$") {
                $h2 = (Get-FileHash -LiteralPath $Dosya -Algorithm SHA256).Hash.ToLower()
                if ($h2 -ne $Matches[1]) { Log "    [RED] Canli GitHub digest eslesmedi!" Red; return $false }
                $shaOk = $true
            }
            Log "    [OK] Canli GitHub release varligi (boyut + varsa digest) eslesti." Green
        } catch {
            Log "    [RED] Canli GitHub dogrulamasi yapilamadi: $($_.Exception.Message)" Red
            return $false
        }
    }

    $ext = [System.IO.Path]::GetExtension($Dosya).ToLower()
    if ($ext -in @(".exe", ".msi")) {
        $sig = Get-AuthenticodeSignature -LiteralPath $Dosya
        $signer = if ($sig.SignerCertificate) { [string]$sig.SignerCertificate.Subject } else { "" }
        $expSigner = if ($App.PSObject.Properties.Name -contains "expected_signer_contains") { [string]$App.expected_signer_contains } else { "" }
        $allowUnsigned = ($App.PSObject.Properties.Name -contains "allow_unsigned_if_sha256" -and $App.allow_unsigned_if_sha256 -eq $true)
        if ($sig.Status -eq "Valid") {
            if ($expSigner -and ($signer -notmatch $expSigner)) {
                Log "    [RED] Imza gecerli ama beklenen yayinci degil! Bulunan: $signer | Beklenen: $expSigner" Red
                return $false
            }
            if ($App.PSObject.Properties.Name -contains "expected_thumbprint" -and $App.expected_thumbprint) {
                $tp = if ($sig.SignerCertificate) { ([string]$sig.SignerCertificate.Thumbprint -replace "\s", "").ToUpper() } else { "" }
                if ($tp -ne ([string]$App.expected_thumbprint).ToUpper()) {
                    Log "    [RED] Sertifika parmak izi uyusmadi! Bulunan: $tp | Beklenen: $($App.expected_thumbprint)" Red
                    return $false
                }
                Log "    [OK] Sertifika parmak izi (thumbprint) birebir dogrulandi: $tp" Green
            }
            Log "    [OK] Authenticode imzasi gecerli: $($signer.Split(',')[0])" Green
            return $true
        }
        if ($allowUnsigned -and $shaOk) {
            Log "    [OK] Acik kaynak paket imzasiz; sabitlenmis SHA-256 birebir dogrulandigi icin kabul edildi." Yellow
            return $true
        }
        Log "    [RED] Imza gecersiz/yok ($($sig.Status)) ve zorunlu SHA-256/imza sarti saglanmadi!" Red
        return $false
    }
    if ($ext -eq ".zip") {
        if (-not (Test-ZipSaglam -ZipPath $Dosya)) { Log "    [RED] ZIP arsivi bozuk." Red; return $false }
        if ($shaOk) { return $true }
        if ($App.PSObject.Properties.Name -contains "github_api_tag_url" -and $App.github_api_tag_url) { return $true }
        Log "    [RED] ZIP icin SHA-256 kilidi yok; guvenlik nedeniyle reddedildi." Red
        return $false
    }
    return $shaOk
}

function Get-IndirilenDosya {
    param([string[]]$Urls, [string]$DosyaAdi, $App, [string]$Sha = "", [int64]$Boyut = 0)
    $hedef = Join-Path $onbellek $DosyaAdi
    if (Test-Path -LiteralPath $hedef) {
        if (Test-DosyaGuvenli -Dosya $hedef -App $App -BeklenenSha $Sha -BeklenenBoyut $Boyut) {
            Log "    Onbellekten kullaniliyor: $DosyaAdi" Cyan
            return $hedef
        }
        Move-Item -LiteralPath $hedef -Destination "$hedef.bozuk_$damga" -Force -ErrorAction SilentlyContinue
    }
    foreach ($u in $Urls) {
        Log "    Indiriliyor: $u" DarkGray
        & curl.exe -fL --retry 2 --connect-timeout 20 -o "$hedef" "$u"
        if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $hedef)) {
            if (Test-DosyaGuvenli -Dosya $hedef -App $App -BeklenenSha $Sha -BeklenenBoyut $Boyut) { return $hedef }
        }
    }
    return $null
}

function Invoke-Kurucu([string]$Dosya, [string[]]$Argumanlar) {
    $ext = [System.IO.Path]::GetExtension($Dosya).ToLower()
    if ($ext -eq ".msi") {
        $msiArgs = @("/i", "`"$Dosya`"") + @($Argumanlar)
        $p = Start-Process -FilePath "msiexec.exe" -ArgumentList $msiArgs -Wait -PassThru
    } elseif ($Argumanlar -and $Argumanlar.Count -gt 0) {
        $p = Start-Process -FilePath $Dosya -ArgumentList $Argumanlar -Wait -PassThru
    } else {
        $p = Start-Process -FilePath $Dosya -Wait -PassThru
    }
    # 0 = basarili, 3010 = yeniden baslatma gerekli, 1602/1 bazi Squirrel/Electron kurucularinda normal kapanis
    return ($p.ExitCode -in @(0, 3010, 1641, 1))
}

function Invoke-NativeContinue([scriptblock]$Block) {
    # PS 5.1'de EAP=Stop iken harici komut stderr yonlendirmesi (2>$null / 2>&1) terminating hata uretmesin
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try { . $Block } finally { $ErrorActionPreference = $prevEap }
}
function Test-Winget {
    $cmd = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $cmd) { return $false }
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        & winget.exe --version 2>$null | Out-Null
        return ($LASTEXITCODE -eq 0)
    } finally { $ErrorActionPreference = $prevEap }
}

function Install-WithWinget($App, [bool]$WingetVar) {
    if (-not $WingetVar) { return $false }
    $wid = [string]$App.winget_id
    # Önkoşul (.NET Desktop Runtime) — sadece Subtitle Edit icin 1 tane yeterli
    if ($App.PSObject.Properties.Name -contains "ensure_winget_prereqs") {
        $dotnetOk = $false
        foreach ($rp in @("HKLM:\SOFTWARE\dotnet\Setup\InstalledVersions\x64\sharedfx\Microsoft.WindowsDesktop.App", "HKLM:\SOFTWARE\WOW6432Node\dotnet\Setup\InstalledVersions\x64\sharedfx\Microsoft.WindowsDesktop.App")) {
            if (Test-Path $rp) {
                foreach ($pr in (Get-ItemProperty $rp).PSObject.Properties) {
                    if ($pr.Name -match "^([0-9]+)\." -and [int]$Matches[1] -ge 8 -and [int]$pr.Value -eq 1) { $dotnetOk = $true }
                }
            }
        }
        if (-not $dotnetOk) {
            foreach ($pre in @($App.ensure_winget_prereqs)) {
                Log "    Onkosul kuruluyor: $pre" Cyan
                & winget.exe install --id $pre --exact --source winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
                if ($LASTEXITCODE -eq 0) { break }
            }
        } else {
            Log "    .NET Desktop Runtime (8+) zaten kurulu, onkosul atlandi." DarkGray
        }
    }
    Log "    winget ile kuruluyor: $wid" Cyan
    $argList = @("install", "--id", $wid, "--exact", "--source", "winget", "--accept-package-agreements", "--accept-source-agreements")
    if ($App.id -notin @("riot_client", "ldplayer9", "ldplayer14")) { $argList += "--silent" }
    if ($ZorlaGuncelle) { $argList += "--force" }
    & winget.exe @argList
    $rc = $LASTEXITCODE
    if ($rc -eq 0 -or $rc -eq -1978335189 -or $rc -eq -1978335215) { return $true } # 0x8A15002B / no upgrade / reboot needed
    if ($App.PSObject.Properties.Name -contains "alt_winget_id" -and $App.alt_winget_id) {
        $argList[3] = [string]$App.alt_winget_id
        & winget.exe @argList
        if ($LASTEXITCODE -eq 0) { return $true }
    }
    Log "    winget basarisiz (kod $rc) -> resmi dogrudan indirme denenecek." Yellow
    return $false
}

function Resolve-DinamikUrl($App) {
    Log "    Resmi sayfadan guncel indirme adresi cozuluyor: $($App.page_url)" Cyan
    $html = (Invoke-NativeContinue { & curl.exe -fsSL --retry 2 --connect-timeout 20 -A "Mozilla/5.0" "$($App.page_url)" 2>$null }) -join "`n"
    if ($html) {
        $m = [regex]::Match($html, [string]$App.url_regex, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if ($m.Success) { return ($m.Value -replace "&amp;", "&") }
    }
    return $null
}

# ==================== OZEL KURUCULAR ====================
function Install-PwaBundle($App, $TumUygulamalar) {
    $tarayici = $null
    foreach ($bid in @("brave", "chrome")) {
        $bApp = $TumUygulamalar | Where-Object { $_.id -eq $bid } | Select-Object -First 1
        foreach ($dp in @($bApp.detect_paths)) {
            $p = Expand-P ([string]$dp)
            if (Test-Path -LiteralPath $p) { $tarayici = $p; break }
        }
        if ($tarayici) { break }
    }
    if (-not $tarayici) {
        foreach ($p in @("C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe", "C:\Program Files\Google\Chrome\Application\chrome.exe", "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe")) {
            if (Test-Path -LiteralPath $p) { $tarayici = $p; break }
        }
    }
    if (-not $tarayici) { Log "    [HATA] PWA icin Brave/Chrome/Edge bulunamadi." Red; return $false }
    $masaustuProg = Get-MasaustuProgramlar
    $say = 0
    foreach ($pa in @($App.apps)) {
        $lnk = Join-Path $masaustuProg ("$($pa.name).lnk")
        New-Lnk -Hedef $tarayici -Arguman "--app=$($pa.url)" -KisayolYolu $lnk -Ikon "$tarayici,0" -CalismaDizin (Split-Path -Parent $tarayici)
        $say++
    }
    Log "    [OK] $say PWA uygulama kisayolu olusturuldu: $masaustuProg" Green
    return $true
}

function Install-YouTubeIndirici($App) {
    $kok = "C:\Tools\YouTube_Indirici"
    $bin = Join-Path $kok "bin"
    if (-not $SadeceIndir) { New-Item -ItemType Directory -Path $bin -Force | Out-Null }
    $yt = Join-Path $bin "yt-dlp.exe"
    if ($SadeceIndir) {
        $inYt0 = Get-IndirilenDosya -Urls @($App.yt_dlp_url) -DosyaAdi "yt-dlp.exe" -App ([pscustomobject]@{ id = "yt_dlp_bin"; expected_signer_contains = ""; allow_unsigned_if_sha256 = $true }) -Sha $App.yt_dlp_sha256
        if (-not $inYt0) { return $false }
    } elseif (-not (Test-Path -LiteralPath $yt)) {
        $inYt = Get-IndirilenDosya -Urls @($App.yt_dlp_url) -DosyaAdi "yt-dlp.exe" -App ([pscustomobject]@{ id = "yt_dlp_bin"; expected_signer_contains = ""; allow_unsigned_if_sha256 = $true }) -Sha $App.yt_dlp_sha256
        if (-not $inYt) { return $false }
        Copy-Item -LiteralPath $inYt -Destination $yt -Force
    }
    if ($SadeceIndir) {
        $inFf = Get-IndirilenDosya -Urls @($App.ffmpeg_url) -DosyaAdi "ffmpeg-9.1-essentials_build.7z" -App ([pscustomobject]@{ id = "ffmpeg_7z" }) -Sha $App.ffmpeg_sha256
        if (-not $inFf) { return $false }
        Log "    [OK] yt-dlp + ffmpeg onbellege indirildi ve SHA-256 dogrulandi (kurulum yapilmadi)." Green
        return $true
    }
    $ffExe = Join-Path $bin "ffmpeg.exe"
    if (-not (Test-Path -LiteralPath $ffExe)) {
        $inFf = Get-IndirilenDosya -Urls @($App.ffmpeg_url) -DosyaAdi "ffmpeg-9.1-essentials_build.7z" -App ([pscustomobject]@{ id = "ffmpeg_7z" }) -Sha $App.ffmpeg_sha256
        if (-not $inFf) { Log "    [HATA] ffmpeg indirilemedi." Red; return $false }
        $z7 = Get-7zExe
        if (-not $z7) { Log "    [HATA] 7-Zip bulunamadi (once 1_Surucu_ve_Temel_Kurulum calistir)." Red; return $false }
        $tmpEx = Join-Path $env:TEMP "ffmpeg_ex_v4"
        if (Test-Path $tmpEx) { Remove-Item $tmpEx -Recurse -Force }
        & $z7 x "$inFf" "-o$tmpEx" -y | Out-Null
        foreach ($f in @("ffmpeg.exe", "ffprobe.exe")) {
            $bul = Get-ChildItem -Path $tmpEx -Filter $f -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($bul) { Copy-Item -LiteralPath $bul.FullName -Destination (Join-Path $bin $f) -Force }
        }
        Remove-Item $tmpEx -Recurse -Force -ErrorAction SilentlyContinue
    }

    $ps1Govde = @'
$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$bin = Join-Path $PSScriptRoot "bin"
$yt = Join-Path $bin "yt-dlp.exe"
$indirme = Join-Path ([Environment]::GetFolderPath("UserProfile")) "Downloads\YouTube"
New-Item -ItemType Directory -Path $indirme -Force | Out-Null
Write-Host "======================================================" -ForegroundColor Cyan
Write-Host "  YouTube Indirici (yt-dlp + ffmpeg) — Reklamsiz" -ForegroundColor Cyan
Write-Host "  Kayit klasoru: $indirme" -ForegroundColor Green
Write-Host "======================================================" -ForegroundColor Cyan
Write-Host "  [1] En iyi MP4 Video (1080p / 4K + ses)"
Write-Host "  [2] Sadece Ses — MP3 (en iyi kalite)"
Write-Host "  [3] Oynatma listesi (Playlist) MP4"
Write-Host "  [9] yt-dlp'yi guncelle"
Write-Host "======================================================" -ForegroundColor Cyan
$sec = Read-Host "Secim (Enter = 1)"
if ([string]::IsNullOrWhiteSpace($sec)) { $sec = "1" }
if ($sec -eq "9") { & $yt -U; pause; exit }
$url = Read-Host "YouTube baglantisini yapistir (sag tik / Ctrl+V)"
if ([string]::IsNullOrWhiteSpace($url)) { exit }
$url = $url.Trim().Trim('"')
$ortak = @("--ffmpeg-location", $bin, "--no-mtime", "--windows-filenames", "-P", $indirme)
switch ($sec) {
    "2" { & $yt @ortak -x --audio-format mp3 --audio-quality 0 -o "%(title)s.%(ext)s" $url }
    "3" { & $yt @ortak -f "bv*+ba/b" --merge-output-format mp4 --yes-playlist -o "%(playlist_title)s/%(playlist_index)03d - %(title)s.%(ext)s" $url }
    default { & $yt @ortak -f "bv*+ba/b" --merge-output-format mp4 --no-playlist -o "%(title)s.%(ext)s" $url }
}
if ($LASTEXITCODE -eq 0) {
    Write-Host "`n[TAMAM] Indirme bitti!" -ForegroundColor Green
    Start-Process explorer.exe $indirme
} else {
    Write-Host "`n[HATA] Indirilemedi (kod $LASTEXITCODE). Once [9] ile yt-dlp'yi guncellemeyi dene." -ForegroundColor Red
}
pause
'@
    [System.IO.File]::WriteAllText((Join-Path $kok "YouTube_Indirici.ps1"), $ps1Govde, (New-Object System.Text.UTF8Encoding($true)))
    $vbsGovde = @'
Set sh = CreateObject("WScript.Shell")
ps1 = "C:\Tools\YouTube_Indirici\YouTube_Indirici.ps1"
sh.CurrentDirectory = "C:\Tools\YouTube_Indirici"
sh.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -File """ & ps1 & """", 1, True
'@
    $vbsYol = Join-Path $kok "YouTube_Indirici.vbs"
    [System.IO.File]::WriteAllText($vbsYol, $vbsGovde, [System.Text.Encoding]::ASCII)
    $masaustuProg = Get-MasaustuProgramlar
    New-Lnk -Hedef "wscript.exe" -Arguman "`"$vbsYol`"" -KisayolYolu (Join-Path $masaustuProg "YouTube_Indirici.lnk") -Ikon "shell32.dll,167" -CalismaDizin $kok
    Log "    [OK] YouTube Indirici hazir: $vbsYol + Masaustu\Programlar\YouTube_Indirici" Green
    return $true
}

function Install-Turzx($App) {
    # turzx.com HTTP + sertifikasiz dagitim yaptigi icin dogrulanmamis binary OTOMATIK CALISTIRILMAZ
    $bulunan = $null
    $dl = Join-Path ([Environment]::GetFolderPath("UserProfile")) "Downloads"
    if (Test-Path $dl) {
        $bulunan = Get-ChildItem -LiteralPath $dl -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match "(?i)(3\.5|5)(inch|ENG)|UsbMonitor|turzx" -and $_.Extension -in @(".rar", ".zip", ".7z") } |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
    }
    $hedef = Expand-P $App.install_dir
    if ($bulunan) {
        Log "    Downloads icinde TURZX paketi bulundu: $($bulunan.Name)" Cyan
        $z7 = Get-7zExe
        if ($z7) {
            New-Item -ItemType Directory -Path $hedef -Force | Out-Null
            & $z7 x "$($bulunan.FullName)" "-o$hedef" -y | Out-Null
            $um = Get-ChildItem -LiteralPath $hedef -Filter "*usbmonitor*.exe" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($um) {
                New-Lnk -Hedef $um.FullName -Arguman "" -KisayolYolu (Join-Path (Get-MasaustuProgramlar) "Turzx UsbMonitor.lnk") -CalismaDizin $um.DirectoryName
                Log "    [OK] UsbMonitor cikarildi: $($um.FullName) (Yonetici calistir)." Green
                return $true
            }
        }
    }
    Log "    [BILGI] TURZX resmi sitesi (www.turzx.com > DOWNLOAD) HTTP/sertifikasiz .rar dagittigi icin otomatik calistirilmadi." Yellow
    Log "            Ekranin 3.5 inc ise '3.5inchENG.rar', 5 inc ise '5inchENG.rar' indirip Downloads'a koy; bu adim otomatik kurar." Yellow
    if (-not $Etkilesimsiz) { Start-Process "http://www.turzx.com/" }
    return $false
}

function Install-GhostToolboxBilgi($App) {
    foreach ($p in @("C:\Windows\GhostToolbox", "C:\GhostToolbox", "C:\Windows\System32\GhostToolbox")) {
        if (Test-Path -LiteralPath $p) {
            Log "    [OK] Ghost Toolbox zaten sistemde: $p (internetten 3. parti kopya INDIRME!)" Green
            return $true
        }
    }
    $tb = Get-ChildItem -Path "C:\Windows", "$env:ProgramData" -Filter "*Ghost*Tool*.bat" -Recurse -Depth 3 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($tb) { Log "    [OK] Ghost Toolbox bulundu: $($tb.FullName)" Green; return $true }
    Log "    [ATLANDI] Resmi Windows kullaniyorsun (veya Ghost Toolbox Compact surumde yok) — resmi Windows'ta gerekmez." Gray
    return $true
}

function Install-AAFOptIn($App) {
    Log "    [KONTROL] AAF Optimus Audio 3. parti MODIFIYELI Realtek DCH paketidir (~739 MB)." Yellow
    $ses = Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object {
        $_.Name -match "(?i)Realtek.*(Audio|High Definition)" -or $_.PNPDeviceID -match "HDAUDIO.*VEN_10EC"
    }
    if (-not $ses) {
        Log "    [ATLANDI] Sistemde Realtek HDAudio (VEN_10EC) bulunamadi. NVIDIA/AMD HDMI ses kullaniyor olabilirsin." Yellow
        return $false
    }
    if (-not $IncludeAAF) {
        if ($Etkilesimsiz) { Log "    [ATLANDI] -IncludeAAF verilmedi." Gray; return $false }
        $c = Read-Host "    Resmi Realtek surucusu DEGILDIR. Geri yukleme noktasi + INF yedegi sonrasi kurulsun mu? Onay icin AAFONAY yaz"
        if ($c -cne "AAFONAY") { Log "    [ATLANDI] Kullanici onaylamadi." Gray; return $false }
    }
    $yedekDrv = "C:\AG_Program_Onbellek\Realtek_Onceki_Surucu_Yedegi"
    New-Item -ItemType Directory -Path $yedekDrv -Force | Out-Null
    Invoke-NativeContinue { & pnputil.exe /export-driver "*hdaud*" "$yedekDrv" 2>&1 | Out-Null }
    Invoke-NativeContinue { & pnputil.exe /export-driver "*realtek*" "$yedekDrv" 2>&1 | Out-Null }
    try { Checkpoint-Computer -Description "AAF_Optimus_Audio_Oncesi" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop } catch {}
    $fn = Split-Path -Leaf ([uri]$App.urls[0]).AbsolutePath
    $f = Get-IndirilenDosya -Urls @($App.urls) -DosyaAdi $fn -App $App -Sha $App.sha256
    if (-not $f) { return $false }
    if ($SadeceIndir) { return $true }
    $z7 = Get-7zExe
    if (-not $z7) { Log "    [HATA] 7-Zip gerekli." Red; return $false }
    $ex = Join-Path $env:TEMP "AAF_10066"
    if (Test-Path $ex) { Remove-Item $ex -Recurse -Force }
    & $z7 x "$f" "-o$ex" -y | Out-Null
    $setup = Get-ChildItem -LiteralPath $ex -File -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in @(".bat", ".cmd", ".exe") -and $_.Name -match "(?i)install|setup|aaf" } | Select-Object -First 1
    if ($setup) {
        Log "    AAF kurucusu aciliyor (ekrandaki adimlari izle): $($setup.Name)" Cyan
        Start-Process -FilePath $setup.FullName -WorkingDirectory $setup.DirectoryName -Verb RunAs -Wait
        return $true
    }
    Log "    [UYARI] Arsiv cikarildi ($ex) ama otomatik kurucu bulunamadi; klasoru kontrol et." Yellow
    return $false
}

function Install-WinUtilLocal($App) {
    $sha = [string]$App.sha256
    $fn = "winutil.ps1"
    $f = Get-IndirilenDosya -Urls @($App.urls) -DosyaAdi $fn -App ([pscustomobject]@{ id = "winutil_ps1" }) -Sha $sha -Boyut ([int64]$App.size)
    if (-not $f) { return $false }
    if ($SadeceIndir) { return $true }
    $wuDir = "C:\Tools\WinUtil"
    New-Item -ItemType Directory -Path $wuDir -Force | Out-Null
    Copy-Item -LiteralPath $f -Destination (Join-Path $wuDir "winutil.ps1") -Force
    $launcherSrc = Join-Path $PSScriptRoot "WinUtil_Guvenli_Baslat.ps1"
    $launcherDst = Join-Path $wuDir "WinUtil_Guvenli_Baslat.ps1"
    if (Test-Path -LiteralPath $launcherSrc) { Copy-Item -LiteralPath $launcherSrc -Destination $launcherDst -Force }
    $batBody = "@echo off`r`npowershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File `"$launcherDst`"`r`n"
    [System.IO.File]::WriteAllText((Join-Path $wuDir "WinUtil_Guvenli_Baslat.bat"), $batBody, [System.Text.Encoding]::ASCII)
    $lnk = Join-Path (Get-MasaustuProgramlar) "WinUtil (Guvenli Baslat).lnk"
    New-Lnk -Hedef "powershell.exe" -Arguman "-STA -NoProfile -ExecutionPolicy Bypass -File `"$launcherDst`"" -KisayolYolu $lnk -Ikon "shell32.dll,77" -CalismaDizin $wuDir
    Log "    [OK] WinUtil dogrulanmis yerel kopya + Guvenli Baslatici kuruldu: $wuDir" Green
    return $true
}

function Install-CapFrameXBundle($App) {
    $fn = Split-Path -Leaf ([uri]$App.urls[0]).AbsolutePath
    $zApp = [pscustomobject]@{ id = "capframex_zip" }
    $f = Get-IndirilenDosya -Urls @($App.urls) -DosyaAdi $fn -App $zApp -Sha ([string]$App.sha256) -Boyut ([int64]$App.size)
    if (-not $f) { return $false }
    $pmFn = Split-Path -Leaf ([uri]$App.presentmon_url).AbsolutePath
    $pmApp = [pscustomobject]@{ id = "presentmon_msi"; expected_signer_contains = "Intel"; allow_unsigned_if_sha256 = $true }
    $pmF = Get-IndirilenDosya -Urls @($App.presentmon_url) -DosyaAdi $pmFn -App $pmApp -Sha ([string]$App.presentmon_sha256)
    if (-not $pmF) { Log "    [UYARI] PresentMon MSI indirilemedi/dogrulanamadi." Yellow }
    if ($SadeceIndir) { return $true }
    $dst = "C:\Tools\CapFrameX"
    if (Test-Path $dst) { Remove-Item $dst -Recurse -Force }
    Expand-Archive -LiteralPath $f -DestinationPath $dst -Force
    if ($pmF) {
        $rc = Invoke-Kurucu -Dosya $pmF -Argumanlar @("/qn", "/norestart")
        Log "    PresentMon servis/kurulum sonucu: $rc" DarkGray
    }
    $exe = Get-ChildItem -LiteralPath $dst -Filter "CapFrameX.exe" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $exe) { Log "    [RED] CapFrameX.exe arsivde bulunamadi." Red; return $false }
    New-Lnk -Hedef $exe.FullName -Arguman "" -KisayolYolu (Join-Path (Get-MasaustuProgramlar) "CapFrameX.lnk") -Ikon $exe.FullName -CalismaDizin $exe.DirectoryName
    return $true
}

function Test-UiShellConflict($App) {
    if (-not ($App.PSObject.Properties.Name -contains "ui_shell_conflict_check" -and $App.ui_shell_conflict_check)) { return $false }
    $modlar = @()
    if (Test-Path "C:\Windows\dxgi.dll") { $modlar += "ExplorerPatcher (C:\Windows\dxgi.dll)" }
    if (Test-Path "$env:ProgramFiles\ExplorerPatcher") { $modlar += "ExplorerPatcher" }
    if (Test-Path "$env:ProgramFiles\Open-Shell") { $modlar += "Open-Shell" }
    if (Test-Path "${env:ProgramFiles(x86)}\Open-Shell") { $modlar += "Open-Shell (x86)" }
    if (Test-Path "$env:ProgramFiles\StartAllBack") { $modlar += "StartAllBack" }
    if (Test-Path "${env:ProgramFiles(x86)}\StartIsBack") { $modlar += "StartIsBack" }
    if (Test-Path "HKCU:\Software\StartIsBack") { $modlar += "StartIsBack ayarlari (Ghost SE gomulu olabilir)" }
    if (Test-Path "HKLM:\SOFTWARE\OpenShell") { $modlar += "Open-Shell kayitlari (Ghost SE gomulu olabilir)" }
    if ($App.id -eq "explorer_patcher") { $modlar = @($modlar | Where-Object { $_ -notmatch "ExplorerPatcher" }) }
    if ($App.id -eq "open_shell") { $modlar = @($modlar | Where-Object { $_ -notmatch "Open-Shell" }) }
    if ($modlar.Count -eq 0) { return $false }
    Log "    [CAKISMA RISKI] Sistemde mevcut Baslat/Kabuk modu: $($modlar -join ', ')" Yellow
    Log "    Iki kabuk modu ayni anda kurulursa explorer.exe acilmayabilir (siyah ekran / cokme dongusu)!" Yellow
    if ($Etkilesimsiz -or $HepsiniKur) {
        Log "    [ATLANDI] Otomatik modda kabuk cakismasi riski alinmaz; once mevcut modu kaldir." Yellow
        return $true
    }
    $onay = Read-Host "    Riski anladim, mevcut modu kaldiracagim / yine de kur (onay icin KABUL yaz)"
    return ($onay -cne "KABUL")
}
# ==================== ANA AKIS ====================
try {
    Clear-Host
    Log "============================================================" Cyan
    Log (" KISISEL PROGRAMLAR ({0} katalog adimi) — RESMI & DOGRULANMIS KURULUM (v5)" -f $kat.apps.Count) Cyan
    Log " Onbellek: $onbellek" DarkGray
    Log "============================================================" Cyan

    if (-not (Test-Admin)) { throw "Yonetici olarak calistir: 4_Kisisel_55_Program_Tek_Tik_Kurulum_YONETICI.bat" }

    $gpuAd = @((Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object { $_.Name }))
    $gpuStr = ($gpuAd -join " | ")
    $nvidiaVar = ($gpuStr -match "(?i)NVIDIA")
    $rtxVar = ($gpuStr -match "(?i)RTX\s*\d{4}")
    $cpuStr = [string](Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Name)
    $bbStr = [string](Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Product)
    $amdVar = (($cpuStr + " " + $bbStr) -match "(?i)AMD|Ryzen|B550|X570|B450|X370|B650|X670|A520|A320")
    $isWin11 = ([Environment]::OSVersion.Version.Build -ge 22000)
    Log "Islemci/Anakart: $cpuStr | $bbStr (AMD yonga seti: $amdVar | Win11: $isWin11)" Gray
    Log "Ekran karti: $gpuStr" White
    Log "NVIDIA: $nvidiaVar | RTX (Broadcast uyumu): $rtxVar" Gray

    $wingetVar = Test-Winget
    if ($wingetVar) { Log "winget: VAR (resmi paketler guncel kurulacak)" Green }
    else { Log "winget: YOK (Ghost Superlite'ta normal!) -> resmi dogrudan linkler + imza/SHA-256 ile devam edilecek." Yellow }

    $secilenIdler = New-Object System.Collections.Generic.HashSet[string]
    if ($Uygulamalar.Count -gt 0) {
        foreach ($u in $Uygulamalar) { foreach ($p in ($u -split ",")) { [void]$secilenIdler.Add($p.Trim()) } }
    } elseif ($Kategori.Count -gt 0) {
        $katSet = @($Kategori | ForEach-Object { $_ -split "," } | ForEach-Object { $_.Trim() })
        foreach ($a in $kat.apps) { if ($katSet -contains $a.category) { [void]$secilenIdler.Add($a.id) } }
    } elseif ($HepsiniKur -or $Etkilesimsiz) {
        foreach ($c in $kat.categories) {
            if ($c.default_selected) { foreach ($a in ($kat.apps | Where-Object { $_.category -eq $c.id })) { [void]$secilenIdler.Add($a.id) } }
        }
        foreach ($a in $kat.apps) { if ($a.PSObject.Properties.Name -contains "default_selected" -and -not $a.default_selected) { [void]$secilenIdler.Remove($a.id) } }
    } else {
        # Etkilesimli TURKCE secim ekrani: kategori + TEK TEK uygulama ac/kapat (komut yazmadan)
        $katSecim = @{}
        foreach ($c in $kat.categories) { $katSecim[$c.id] = [bool]$c.default_selected }
        $appSecim = @{}
        foreach ($a in $kat.apps) {
            if ($a.id -in @("hydra_launcher", "ldplayer14", "aaf_optimus_audio")) { $appSecim[$a.id] = $false; continue }
            $appSecim[$a.id] = if ($a.PSObject.Properties.Name -contains "default_selected") { [bool]$a.default_selected } else { [bool]$katSecim[$a.category] }
        }
        $siraliApps = @()
        foreach ($c in ($kat.categories | Sort-Object order)) {
            foreach ($a in ($kat.apps | Where-Object { $_.category -eq $c.id -and $_.id -ne "hydra_launcher" })) {
                $siraliApps += $a
            }
        }
        function Sync-KategoridenUygulamalara([string]$KatId, [bool]$Deger) {
            foreach ($a in ($kat.apps | Where-Object { $_.category -eq $KatId })) {
                if ($a.id -in @("hydra_launcher", "ldplayer14")) { continue }
                $appSecim[$a.id] = $Deger
            }
            if ($KatId -eq "oyun_yayin" -and $Deger) { $appSecim["ldplayer14"] = $false }
        }
        $ekran = "kategori"
        while ($true) {
            if ($ekran -eq "kategori") {
                Clear-Host
                Write-Host "======================================================================" -ForegroundColor Cyan
                Write-Host " 1) KATEGORI SECIMI — numara yazarak ac/kapat" -ForegroundColor Cyan
                Write-Host "    Tek tek istedigin programlari secmek icin: U  yaz + ENTER" -ForegroundColor Yellow
                Write-Host "======================================================================" -ForegroundColor Cyan
                foreach ($c in ($kat.categories | Sort-Object order)) {
                    $cApps = @($kat.apps | Where-Object { $_.category -eq $c.id -and $_.id -ne "hydra_launcher" })
                    $secAdet = @($cApps | Where-Object { $appSecim[$_.id] }).Count
                    $isaret = if ($secAdet -eq $cApps.Count -and $secAdet -gt 0) { "[X]" } elseif ($secAdet -gt 0) { "[~]" } else { "[ ]" }
                    Write-Host ("  {0,-3} {1} {2} ({3}/{4} secili)" -f $c.order, $isaret, $c.title, $secAdet, $cApps.Count) -ForegroundColor White
                }
                $topSec = @($appSecim.Values | Where-Object { $_ }).Count
                Write-Host "`n  Toplam secili adim: $topSec" -ForegroundColor Green
                Write-Host "  [U] Tek tek uygulama sec (ne ise yaradigi + lisansiyla)" -ForegroundColor Yellow
                Write-Host "  [AK] Sadece ACIK KAYNAK uygulamalari birak (kapali kaynaklari kaldir)" -ForegroundColor Cyan
                Write-Host "  [H] Onerilenlere don   [B] Hepsini bosalt   [0] Cikis" -ForegroundColor Gray
                Write-Host "  ENTER = Secilen $($topSec) adimla KURULUMA BASLA" -ForegroundColor Green
                $g = (Read-Host " Secim").Trim()
                if ($g -eq "") { break }
                if ($g -eq "0") { exit 0 }
                if ($g -ieq "U") { $ekran = "uygulama"; continue }
                if ($g -ieq "H") {
                    foreach ($c in $kat.categories) { Sync-KategoridenUygulamalara $c.id ([bool]$c.default_selected) }
                    foreach ($a in $kat.apps) { if ($a.PSObject.Properties.Name -contains "default_selected") { $appSecim[$a.id] = [bool]$a.default_selected } }
                    $appSecim["hydra_launcher"] = $false; $appSecim["ldplayer14"] = $false
                    continue
                }
                if ($g -ieq "B") { foreach ($k in @($appSecim.Keys)) { $appSecim[$k] = $false }; continue }
                if ($g -ieq "AK") {
                    foreach ($a in $siraliApps) { $appSecim[$a.id] = ($a.lisans -eq "ACIK KAYNAK" -and $a.id -ne "ldplayer14") }
                    continue
                }
                $n = 0
                if ([int]::TryParse($g, [ref]$n)) {
                    $kc = $kat.categories | Where-Object { $_.order -eq $n } | Select-Object -First 1
                    if ($kc) {
                        $cApps = @($kat.apps | Where-Object { $_.category -eq $kc.id -and $_.id -ne "hydra_launcher" })
                        $hepsiAcik = (@($cApps | Where-Object { -not $appSecim[$_.id] }).Count -eq 0)
                        Sync-KategoridenUygulamalara $kc.id (-not $hepsiAcik)
                    }
                }
            } else {
                Clear-Host
                Write-Host "======================================================================" -ForegroundColor Cyan
                Write-Host " 2) TEK TEK UYGULAMA SECIMI — numara(lar) yazip ENTER'a bas (ornek: 6 12 47 veya 44-49)" -ForegroundColor Cyan
                Write-Host "    [AK]=Acik Kaynak  [U]=Ucretsiz kapali kaynak  [MOD]=3.parti mod" -ForegroundColor DarkGray
                Write-Host "======================================================================" -ForegroundColor Cyan
                for ($ix = 0; $ix -lt $siraliApps.Count; $ix++) {
                    $a = $siraliApps[$ix]
                    $no = $ix + 1
                    $isaret = if ($appSecim[$a.id]) { "[X]" } else { "[ ]" }
                    $lk = switch ($a.lisans) { "ACIK KAYNAK" { "[AK] " } "UCRETSIZ" { "[U]  " } default { "[MOD]" } }
                    $renk = if ($appSecim[$a.id]) { "White" } else { "DarkGray" }
                    Write-Host ("  [{0,2}] {1} {2} {3}" -f $no, $isaret, $lk, $a.name) -ForegroundColor $renk
                    Write-Host ("        -> " + $a.ne_ise_yarar) -ForegroundColor $(if ($appSecim[$a.id]) { "Gray" } else { "DarkGray" })
                }
                $topSec = @($appSecim.Values | Where-Object { $_ }).Count
                Write-Host "`n  Secili: $topSec  |  [K] Kategorilere don  [AK] Sadece acik kaynak  [B] Bosalt  [0] Cikis" -ForegroundColor Gray
                Write-Host "  ENTER = Secilen $($topSec) adimla KURULUMA BASLA" -ForegroundColor Green
                $g = (Read-Host " Ac/kapat numaralari veya komut").Trim()
                if ($g -eq "") { break }
                if ($g -eq "0") { exit 0 }
                if ($g -ieq "K") { $ekran = "kategori"; continue }
                if ($g -ieq "B") { foreach ($k in @($appSecim.Keys)) { $appSecim[$k] = $false }; continue }
                if ($g -ieq "AK") { foreach ($a in $siraliApps) { $appSecim[$a.id] = ($a.lisans -eq "ACIK KAYNAK" -and $a.id -ne "ldplayer14") }; continue }
                foreach ($parca in ($g -split "[,\s]+" | Where-Object { $_ })) {
                    if ($parca -match "^(\d+)-(\d+)$") {
                        $b1 = [int]$Matches[1]; $b2 = [int]$Matches[2]
                        for ($t = [math]::Min($b1,$b2); $t -le [math]::Max($b1,$b2); $t++) {
                            if ($t -ge 1 -and $t -le $siraliApps.Count) { $aid = $siraliApps[$t-1].id; $appSecim[$aid] = -not $appSecim[$aid] }
                        }
                    } elseif ($parca -match "^\d+$") {
                        $t = [int]$parca
                        if ($t -ge 1 -and $t -le $siraliApps.Count) { $aid = $siraliApps[$t-1].id; $appSecim[$aid] = -not $appSecim[$aid] }
                    }
                }
            }
        }
        [void]$secilenIdler.Clear()
        foreach ($a in $siraliApps) { if ($appSecim[$a.id]) { [void]$secilenIdler.Add($a.id) } }
        if ($secilenIdler.Contains("ldplayer9") -or $secilenIdler.Contains("ldplayer14")) {
            $em = Read-Host "LDPlayer surumu: [1] LDPlayer 9 (Kararli — onerilen) / [2] LDPlayer 14 Beta (Android 14)"
            if ($em -eq "2") { $IncludeLDPlayer14 = $true }
        }
    }

    if ($IncludeAAF) { [void]$secilenIdler.Add("aaf_optimus_audio") }
    if ($IncludeLDPlayer14) { [void]$secilenIdler.Remove("ldplayer9"); [void]$secilenIdler.Add("ldplayer14") }
    else { [void]$secilenIdler.Remove("ldplayer14") }
    [void]$secilenIdler.Remove("hydra_launcher")

    # GPU donanim filtreleri
    if (-not $nvidiaVar) {
        [void]$secilenIdler.Remove("nvidia_app"); [void]$secilenIdler.Remove("nvidia_broadcast")
        foreach ($ng in ($kat.apps | Where-Object { $_.PSObject.Properties.Name -contains "requires_nvidia_gpu" -and $_.requires_nvidia_gpu })) { [void]$secilenIdler.Remove($ng.id) }
    }
    if (-not $amdVar) {
        foreach ($ac in ($kat.apps | Where-Object { $_.PSObject.Properties.Name -contains "requires_amd_chipset" -and $_.requires_amd_chipset })) { [void]$secilenIdler.Remove($ac.id) }
    }
    if (-not $isWin11) {
        foreach ($w11 in ($kat.apps | Where-Object { $_.PSObject.Properties.Name -contains "only_windows11" -and $_.only_windows11 })) { [void]$secilenIdler.Remove($w11.id) }
    }
    if (-not $rtxVar -and $secilenIdler.Contains("nvidia_broadcast")) {
        Log "[BILGI] Ekran karti RTX olmadigi icin NVIDIA Broadcast atlanacak (Broadcast yalnizca RTX destekler)." Yellow
        [void]$secilenIdler.Remove("nvidia_broadcast")
    }

    $siraliUyg = @()
    foreach ($c in ($kat.categories | Sort-Object order)) {
        foreach ($a in ($kat.apps | Where-Object { $_.category -eq $c.id })) {
            if ($secilenIdler.Contains($a.id)) { $siraliUyg += $a }
        }
    }
    if ($siraliUyg.Count -eq 0) { Log "Kurulacak uygun adim secilmedi." Yellow; exit 0 }

    # DS4Windows'tan once HidHide gelsin; PWA'lar tarayicilardan sonra gelsin
    $oncelik = @("amd_chipset_b550", "winutil_local", "nvidia_app", "msi_afterburner", "hidhide", "ds4windows", "cpuz", "crystaldiskinfo", "twinkle_tray", "turzx_usbmonitor", "ghost_toolbox", "nvidia_broadcast", "brave", "chrome", "opera_gx", "pwa_shortcuts")
    $siraliUyg = $siraliUyg | Sort-Object @{ Expression = { $ix = [Array]::IndexOf($oncelik, $_.id); if ($ix -lt 0) { 100 } else { $ix } } }

    Log "`nToplam $($siraliUyg.Count) adim calisacak $(if ($SadeceIndir) { '(SADECE INDIRME MODU)' })." Cyan
    if (-not $Etkilesimsiz -and -not $HepsiniKur -and $Uygulamalar.Count -eq 0 -and $Kategori.Count -eq 0) {
        Write-Host "---------------- KURULACAK LISTE ----------------" -ForegroundColor Cyan
        foreach ($ua in $siraliUyg) { Write-Host ("  + [{0}] {1}" -f $ua.lisans, $ua.name) -ForegroundColor White }
        Write-Host "-------------------------------------------------" -ForegroundColor Cyan
    }
    if (-not $Etkilesimsiz -and -not $HepsiniKur -and $Uygulamalar.Count -eq 0 -and $Kategori.Count -eq 0) {
        $b = Read-Host "Baslamak icin Enter (iptal: N)"
        if ($b -ieq "N") { exit 0 }
    }

    if (-not $SadeceIndir) {
        try {
            Enable-ComputerRestore -Drive "C:\" -ErrorAction SilentlyContinue
            New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" -Name "SystemRestorePointCreationFrequency" -Value 0 -PropertyType DWORD -Force -ErrorAction SilentlyContinue | Out-Null
            Checkpoint-Computer -Description "Kisisel_Programlar_Oncesi" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
            Log "[OK] Sistem geri yukleme noktasi alindi: Kisisel_Programlar_Oncesi" Green
        } catch { Log "[BILGI] Geri yukleme noktasi alinamadi (Ghost Superlite'ta kapali olabilir): $($_.Exception.Message)" DarkYellow }
    }

    $adim = 0
    foreach ($app in $siraliUyg) {
        $adim++
        Log "`n[$adim/$($siraliUyg.Count)] $($app.name)" Cyan
        if ($app.note) { Log "    Not: $($app.note)" DarkGray }

        try {
            if (-not $SadeceIndir -and (Test-UiShellConflict $app)) {
                Add-Sonuc -Id $app.id -Ad $app.name -Durum "atlandi" -Detay "Kabuk/Baslat menusu cakismasi riski (kullanici onaylamadi)"
                continue
            }
            if (-not $ZorlaGuncelle -and -not $SadeceIndir -and (Test-Kurulu $app)) {
                Log "    [ATLANDI] Zaten kurulu." Green
                Add-Sonuc -Id $app.id -Ad $app.name -Durum "zaten_kurulu"
                continue
            }

            $ok = $false
            $metod = [string]$app.method
            switch ($metod) {
                "winget" {
                    if (-not $SadeceIndir) { $ok = Install-WithWinget -App $app -WingetVar $wingetVar }
                    if (-not $ok -and $app.PSObject.Properties.Name -contains "fallback_urls" -and $app.fallback_urls) {
                        $u0 = [string]$app.fallback_urls[0]
                        if ($u0 -match "\.html?$" -or $u0 -match "cpuid\.com|crystalmark\.info|foobar2000\.org") {
                            Log "    [BILGI] winget yok/basarisiz; resmi sayfa aciliyor: $u0" Yellow
                            if (-not $SadeceIndir -and -not $Etkilesimsiz) { Start-Process $u0 }
                            $ok = $false
                        } else {
                            $fn = if ($app.PSObject.Properties.Name -contains "fallback_file_name" -and $app.fallback_file_name) { [string]$app.fallback_file_name } else {
                                $leaf = [uri]::UnescapeDataString((Split-Path -Leaf ([uri]$u0).AbsolutePath))
                                if ([string]::IsNullOrWhiteSpace($leaf) -or $leaf -notmatch "\.(exe|msi)$") { "$($app.id)_setup.bin" } else { $leaf }
                            }
                            $sha = if ($app.PSObject.Properties.Name -contains "fallback_sha256") { [string]$app.fallback_sha256 } else { "" }
                            $boy = if ($app.PSObject.Properties.Name -contains "fallback_size") { [int64]$app.fallback_size } else { 0 }
                            $f = Get-IndirilenDosya -Urls @($app.fallback_urls) -DosyaAdi $fn -App $app -Sha $sha -Boyut $boy
                            if ($f) {
                                if ($SadeceIndir) { $ok = $true }
                                else {
                                    $fa = @()
                                    if ($app.PSObject.Properties.Name -contains "fallback_silent_args") { $fa = @($app.fallback_silent_args) }
                                    $ok = Invoke-Kurucu -Dosya $f -Argumanlar $fa
                                }
                            }
                        }
                    }
                }
                { $_ -in @("github_pinned", "official_direct") } {
                    $u0 = [string]$app.urls[0]
                    $fn = Split-Path -Leaf ([uri]::UnescapeDataString(([uri]$u0).AbsolutePath))
                    if ($app.PSObject.Properties.Name -contains "file_name" -and $app.file_name) { $fn = [string]$app.file_name }
                    $sha = if ($app.PSObject.Properties.Name -contains "sha256" -and $app.sha256) { [string]$app.sha256 } else { "" }
                    $boy = if ($app.PSObject.Properties.Name -contains "size" -and $app.size) { [int64]$app.size } else { 0 }
                    $f = Get-IndirilenDosya -Urls @($app.urls) -DosyaAdi $fn -App $app -Sha $sha -Boyut $boy
                    if ($f) {
                        if ($SadeceIndir) { $ok = $true }
                        else {
                            if ($app.PSObject.Properties.Name -contains "portable_to" -and $app.portable_to) {
                                $pt = Expand-P ([string]$app.portable_to)
                                New-Item -ItemType Directory -Path (Split-Path -Parent $pt) -Force | Out-Null
                                Copy-Item -LiteralPath $f -Destination $pt -Force
                                Unblock-File -LiteralPath $pt -ErrorAction SilentlyContinue
                                $kAd = [string]$app.desktop_label
                                New-Lnk -Hedef $pt -Arguman "" -KisayolYolu (Join-Path (Get-MasaustuProgramlar) "$kAd.lnk") -Ikon $pt -CalismaDizin (Split-Path -Parent $pt)
                                if ($app.id -eq "reshade") {
                                    Log "    [ANTI-CHEAT UYARISI] ReShade'i Valorant / LoL / Faceit / EAC-BattlEye oyunlarina KURMA! Sadece tek oyunculu oyunlarda kullan." Yellow
                                }
                                $ok = (Test-Path -LiteralPath $pt)
                            } else {
                                $sa = @()
                                if ($app.PSObject.Properties.Name -contains "silent_args") { $sa = @($app.silent_args) }
                                $ok = Invoke-Kurucu -Dosya $f -Argumanlar $sa
                            }
                            if (-not $ok) {
                                # Bazi kurucular (Electron/NSIS) cikis kodu 1 dondurse de kurmustur — tekrar kontrol et
                                Start-Sleep -Seconds 2
                                if (Test-Kurulu $app) { $ok = $true }
                            }
                        }
                    }
                }
                "official_dynamic" {
                    $u = Resolve-DinamikUrl -App $app
                    if (-not $u) { Log "    [HATA] Resmi sayfadan guncel link cozulemedi: $($app.page_url)" Red; break }
                    $fn = Split-Path -Leaf ([uri]$u).AbsolutePath
                    $f = Get-IndirilenDosya -Urls @($u) -DosyaAdi $fn -App $app
                    if ($f) { if ($SadeceIndir) { $ok = $true } else { $ok = Invoke-Kurucu -Dosya $f -Argumanlar @($app.silent_args) } }
                }
                "official_dynamic_zip" {
                    $u = Resolve-DinamikUrl -App $app
                    if (-not $u) { $u = [string]$app.fallback_urls[0] }
                    $fn = ([uri]$u).AbsolutePath | Split-Path -Leaf
                    $zipApp = [pscustomobject]@{ id = $app.id; expected_signer_contains = "" }
                    # ZIP dis paketi imzasizdir; icindeki Setup.exe MSI imzasiyla dogrulanir
                    $hedefZip = Join-Path $onbellek $fn
                    if (-not (Test-Path $hedefZip) -or -not (Test-ZipSaglam $hedefZip)) {
                        & curl.exe -fL --retry 2 -o "$hedefZip" "$u"
                    }
                    if ((Test-Path $hedefZip) -and (Test-ZipSaglam $hedefZip)) {
                        if ($SadeceIndir) { $ok = $true }
                        else {
                            $ex = Join-Path $env:TEMP ("ex_" + $app.id)
                            if (Test-Path $ex) { Remove-Item $ex -Recurse -Force }
                            Expand-Archive -LiteralPath $hedefZip -DestinationPath $ex -Force
                            $setup = Get-ChildItem -LiteralPath $ex -Filter "*Setup*.exe" -Recurse | Where-Object { $_.Name -notmatch "RTSS|RivaTuner" } | Select-Object -First 1
                            if ($setup -and (Test-DosyaGuvenli -Dosya $setup.FullName -App $app)) {
                                $ok = Invoke-Kurucu -Dosya $setup.FullName -Argumanlar @($app.silent_args)
                            } else { Log "    [RED] Arsiv icindeki Afterburner kurucusu imza dogrulamasini gecemedi!" Red }
                            Remove-Item $ex -Recurse -Force -ErrorAction SilentlyContinue
                        }
                    }
                }
                "github_portable_zip" {
                    $fn = Split-Path -Leaf ([uri]$app.urls[0]).AbsolutePath
                    $sha = if ($app.PSObject.Properties.Name -contains "sha256" -and $app.sha256) { [string]$app.sha256 } else { "" }
                    $boy = if ($app.PSObject.Properties.Name -contains "size" -and $app.size) { [int64]$app.size } else { 0 }
                    $f = Get-IndirilenDosya -Urls @($app.urls) -DosyaAdi $fn -App $app -Sha $sha -Boyut $boy
                    if ($f) {
                        if ($SadeceIndir) { $ok = $true }
                        else {
                            $dstDir = Expand-P ([string]$app.install_dir)
                            if (Test-Path $dstDir) { Remove-Item $dstDir -Recurse -Force }
                            Expand-Archive -LiteralPath $f -DestinationPath $dstDir -Force
                            $exeBul = Get-ChildItem -LiteralPath $dstDir -Filter ([string]$app.main_exe) -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
                            if (-not $exeBul -and $app.PSObject.Properties.Name -contains "alt_main_exe") {
                                $exeBul = Get-ChildItem -LiteralPath $dstDir -Filter ([string]$app.alt_main_exe) -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
                            }
                            if ($exeBul) {
                                $kAd = [string]$app.desktop_label
                                New-Lnk -Hedef $exeBul.FullName -Arguman "" -KisayolYolu (Join-Path (Get-MasaustuProgramlar) "$kAd.lnk") -Ikon $exeBul.FullName -CalismaDizin $exeBul.DirectoryName
                                $sm = Join-Path ([Environment]::GetFolderPath("CommonPrograms")) "$kAd.lnk"
                                New-Lnk -Hedef $exeBul.FullName -Arguman "" -KisayolYolu $sm -Ikon $exeBul.FullName -CalismaDizin $exeBul.DirectoryName
                                Log "    [OK] Portable kurulum + kisayollar olusturuldu: $($exeBul.FullName)" Green
                                $ok = $true
                            }
                        }
                    }
                }
                "github_zip_installer" {
                    $fn = Split-Path -Leaf ([uri]$app.urls[0]).AbsolutePath
                    $f = Get-IndirilenDosya -Urls @($app.urls) -DosyaAdi $fn -App $app -Sha ([string]$app.sha256)
                    if ($f) {
                        if ($SadeceIndir) { $ok = $true }
                        else {
                            $ex = Join-Path $env:TEMP ("ex_" + $app.id)
                            if (Test-Path $ex) { Remove-Item $ex -Recurse -Force }
                            Expand-Archive -LiteralPath $f -DestinationPath $ex -Force
                            $setup = Get-ChildItem -LiteralPath $ex -Filter "*.exe" -Recurse | Select-Object -First 1
                            if ($setup) {
                                $sa = @($app.silent_args)
                                # NSIS /S sonrasi 1 donebilir; once sessiz dene, olmazsa normal ac
                                Invoke-NativeContinue { & $setup.FullName @sa 2>$null | Out-Null }
                                Start-Sleep -Seconds 4
                                if (Test-Kurulu $app) { $ok = $true }
                                else { $ok = Invoke-Kurucu -Dosya $setup.FullName -Argumanlar @() }
                            }
                            Remove-Item $ex -Recurse -Force -ErrorAction SilentlyContinue
                        }
                    }
                }
                "winutil_local" {
                    $ok = Install-WinUtilLocal -App $app
                }
                "capframex_bundle" {
                    $ok = Install-CapFrameXBundle -App $app
                }
                "pwa_bundle" {
                    if ($SadeceIndir) { $ok = $true } else { $ok = Install-PwaBundle -App $app -TumUygulamalar $kat.apps }
                }
                "yt_dlp_bundle" {
                    $ok = Install-YouTubeIndirici -App $app
                }
                "turzx_official" {
                    if ($SadeceIndir) { $ok = $true } else { $ok = Install-Turzx -App $app; if (-not $ok) { Add-Sonuc -Id $app.id -Ad $app.name -Durum "manuel_gerekli" -Detay "3.5 veya 5 inc paketini turzx.com'dan Downloads'a indir"; continue } }
                }
                "builtin_ghost_toolbox" {
                    if ($SadeceIndir) { $ok = $true } else { $ok = Install-GhostToolboxBilgi -App $app }
                }
                "aaf_opt_in" {
                    $ok = Install-AAFOptIn -App $app
                    if (-not $ok) { Add-Sonuc -Id $app.id -Ad $app.name -Durum "onay_yok_veya_uygunsuz"; continue }
                }
                default {
                    Log "    [ATLANDI] Desteklenmeyen/haric tutulan yontem: $metod" DarkYellow
                    Add-Sonuc -Id $app.id -Ad $app.name -Durum "atlandi" -Detay $metod
                    continue
                }
            }

            if ($ok) {
                Log "    [TAMAM] $($app.name)" Green
                Add-Sonuc -Id $app.id -Ad $app.name -Durum $(if ($SadeceIndir) { "indirildi_dogrulandi" } else { "kuruldu" })
            } else {
                Log "    [BASARISIZ] $($app.name) — sonra '-Uygulamalar $($app.id)' ile tek basina tekrar deneyebilirsin." Red
                Add-Sonuc -Id $app.id -Ad $app.name -Durum "basarisiz"
            }
        } catch {
            Log "    [HATA] $($app.name): $($_.Exception.Message)" Red
            Add-Sonuc -Id $app.id -Ad $app.name -Durum "hata" -Detay $_.Exception.Message
        }
    }

    Add-Sonuc -Id "hydra_launcher" -Ad "Hydra Launcher" -Durum "haric_tutuldu" -Detay "Korsan oyun araci; paket guvenlik/yasallik kurali geregi hicbir zaman kurulmaz."

    $ozet = [ordered]@{
        date = (Get-Date).ToString("o")
        only_download = [bool]$SadeceIndir
        winget_available = $wingetVar
        gpu = $gpuStr
        results = $sonuclar.ToArray()
    }
    [System.IO.File]::WriteAllText($jsonYol, ($ozet | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding($false)))

    Log "`n================ OZET ================" Cyan
    foreach ($g in ($sonuclar | Group-Object status)) {
        Log ("  {0,-22} : {1}" -f $g.Name, $g.Count) $(if ($g.Name -in @("basarisiz", "hata")) { "Red" } elseif ($g.Name -eq "manuel_gerekli") { "Yellow" } else { "Green" })
    }
    $kotu = @($sonuclar | Where-Object { $_.status -in @("basarisiz", "hata") })
    if ($kotu.Count -gt 0) {
        $tekrar = ($kotu | ForEach-Object { $_.id }) -join ","
        Log "`nBasarisiz olan adimlar: $tekrar" Yellow
        if (-not $Etkilesimsiz) {
            $yt = Read-Host "Sadece basarisiz olan bu adimlari SIMDI tekrar denemek ister misin? [E/H]"
            if ($yt -imatch "^(E|Y)$") {
                Log "`n>>> Basarisiz adimlar yeniden deneniyor: $tekrar" Cyan
                $ekArgs = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $PSCommandPath, "-Uygulamalar", $tekrar)
                if ($SadeceIndir) { $ekArgs += "-SadeceIndir" }
                if ($IncludeAAF) { $ekArgs += "-IncludeAAF" }
                & powershell.exe @ekArgs
                exit $LASTEXITCODE
            }
        }
        Log "Istersen daha sonra USB ana menusunden [6] ADIM 2'yi tekrar acip sadece kalan adimi secebilirsin." Gray
    }
    Log "`nRaporlar:`n  $logYol`n  $jsonYol" Gray
    [System.IO.File]::WriteAllLines($logYol, $logSatir, (New-Object System.Text.UTF8Encoding($true)))
    if ($kotu.Count -gt 0) { exit 1 } else { exit 0 }
} catch {
    Log "`n[FATAL] $($_.Exception.Message)" Red
    [System.IO.File]::WriteAllLines($logYol, $logSatir, (New-Object System.Text.UTF8Encoding($true)))
    exit 1
}
