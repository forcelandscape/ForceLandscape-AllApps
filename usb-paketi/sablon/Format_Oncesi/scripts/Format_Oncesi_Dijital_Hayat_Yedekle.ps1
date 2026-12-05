[CmdletBinding()]
param(
    [string]$HedefKlasor = "",
    [switch]$Etkilesimsiz
)
$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$usbKok = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$damga = Get-Date -Format "yyyyMMdd_HHmmss"

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function HtmlEnc([string]$s) { if ($null -eq $s) { return "" }; return [System.Net.WebUtility]::HtmlEncode($s) }
function Write-Utf8Bom([string]$Path, [string]$Text) {
    [System.IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.UTF8Encoding($true)))
}

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " FORMAT ONCESI DIJITAL HAYAT YEDEKLEME (v5)" -ForegroundColor Cyan
Write-Host " Wi-Fi, Lisans, BitLocker, Yer Imi/Eklenti, Oyun & Uygulama Ayarlari" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

if (-not (Test-Admin)) {
    Write-Host "[UYARI] Yonetici degilsin! BitLocker kurtarma anahtari ve bazi sistem yedekleri okunamayabilir." -ForegroundColor Yellow
}

if (-not $HedefKlasor) {
    $def = Join-Path $usbKok "Yedekler\Dijital_Hayat_${env:COMPUTERNAME}_$damga"
    if ($Etkilesimsiz) { $HedefKlasor = $def }
    else {
        $gir = Read-Host "Yedek nereye alinsin? (Enter = $def)"
        $HedefKlasor = if ([string]::IsNullOrWhiteSpace($gir)) { $def } else { $gir.Trim().Trim('"') }
    }
}
New-Item -ItemType Directory -Path $HedefKlasor -Force | Out-Null
if (([System.IO.Path]::GetFullPath($HedefKlasor)).StartsWith("C:\", [StringComparison]::OrdinalIgnoreCase)) {
    Write-Host "[KRITIK UYARI] Hedef C: surucusunde! C:'yi formatlarsan bu yedek SILINIR. USB veya D: surucusu sec!" -ForegroundColor Red
}
Write-Host "Hedef: $HedefKlasor`n" -ForegroundColor Green

$ozet = New-Object System.Collections.Generic.List[string]
function Not-Ekle([string]$Adim, [string]$Durum) {
    $line = "{0,-38} : {1}" -f $Adim, $Durum
    $ozet.Add($line)
    Write-Host "  $line" -ForegroundColor Gray
}

# -------------------------------------------------------------------
# 1) KRITIK: BitLocker (TUM sabit diskler — D:/E: C: silinince kilitlenebilir!)
# -------------------------------------------------------------------
Write-Host "[1/10] BitLocker durumu ve 48 haneli kurtarma parololari..." -ForegroundColor Yellow
$blRapor = New-Object System.Collections.Generic.List[string]
$veriDisiSifreli = New-Object System.Collections.Generic.List[string]
try {
    foreach ($vol in (Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq "Fixed" })) {
        $dl = "$($vol.DriveLetter):"
        $bdeOut = (& manage-bde.exe -protectors $dl -get 2>&1) -join "`r`n"
        $stOut = (& manage-bde.exe -status $dl 2>&1) -join " "
        $blRapor.Add("=== $dl ($($vol.FileSystemLabel)) ===")
        $blRapor.Add($bdeOut)
        $blRapor.Add("")
        $encOn = ($stOut -match "(?i)Fully Encrypted|Encryption in Progress|Used Space Only Encrypted|Protection On|Tamamen Şifrelendi|Şifreleme Devam Ediyor|Kullanılan Disk Alanı Şifrelendi|Koruma Açık") -and ($stOut -notmatch "(?i)Percentage Encrypted:\s*0[.,]0|Şifreleme Yüzdesi:\s*%?\s*0[.,]0")
        if ($encOn) {
            if ($dl -ne "C:") {
                $hasRec = ($bdeOut -match "[0-9]{6}-[0-9]{6}-[0-9]{6}-[0-9]{6}-[0-9]{6}-[0-9]{6}-[0-9]{6}-[0-9]{6}")
                if (-not $hasRec) { $veriDisiSifreli.Add($dl) }
            }
        }
    }
    Write-Utf8Bom -Path (Join-Path $HedefKlasor "01_KRITIK_BitLocker_Kurtarma_Anahtarlari.txt") -Text ($blRapor -join "`r`n")
    if ($veriDisiSifreli.Count -gt 0) {
        Write-Host "  [DIKKAT!] $($veriDisiSifreli -join ', ') surucusunde sifreleme var ama 48 haneli parola okunamadi!" -ForegroundColor Red
        Write-Host "            C: formatlanirsa otomatik kilit acma kaybolur! Once: manage-bde -protectors -adbackup veya BitLocker'i kapat." -ForegroundColor Red
        Not-Ekle "BitLocker" "DIKKAT: $($veriDisiSifreli -join ', ') kurtarma parolasi eksik!"
    } else {
        Not-Ekle "BitLocker tum diskler" "01_KRITIK_BitLocker_Kurtarma_Anahtarlari.txt"
    }
} catch { Not-Ekle "BitLocker" "Hata: $($_.Exception.Message)" }

# -------------------------------------------------------------------
# 2) Wi-Fi profilleri + sifreler
# -------------------------------------------------------------------
Write-Host "[2/10] Wi-Fi profilleri ve sifreleri..." -ForegroundColor Yellow
try {
    $wifiDir = Join-Path $HedefKlasor "02_WiFi_Profilleri_XML"
    New-Item -ItemType Directory -Path $wifiDir -Force | Out-Null
    & netsh.exe wlan export profile key=clear folder="$wifiDir" 2>&1 | Out-Null
    $wifiTxt = New-Object System.Collections.Generic.List[string]
    $wifiTxt.Add("KAYITLI WI-FI AGLARI VE SIFRELERI ($env:COMPUTERNAME)")
    $wifiTxt.Add("Kurulum sonrasi toplu geri yukleme: netsh wlan add profile filename=`"dosya.xml`" user=all")
    $wifiTxt.Add("")
    $wfCount = 0
    foreach ($xf in (Get-ChildItem -LiteralPath $wifiDir -Filter "*.xml" -ErrorAction SilentlyContinue)) {
        [xml]$wx = Get-Content -LiteralPath $xf.FullName -Raw -Encoding UTF8
        $ssid = [string]$wx.WLANProfile.name
        $auth = [string]$wx.WLANProfile.MSM.security.authEncryption.authentication
        $key = [string]$wx.WLANProfile.MSM.security.sharedKey.keyMaterial
        if (-not $key) { $key = "(Acik ag veya kurumsal 802.1X — sifre yok)" }
        $wifiTxt.Add(("  Ag (SSID) : {0}`r`n  Guvenlik  : {1}`r`n  Sifre     : {2}`r`n" -f $ssid, $auth, $key))
        $wfCount++
    }
    Write-Utf8Bom -Path (Join-Path $HedefKlasor "02_WiFi_Sifreleri_OKU.txt") -Text ($wifiTxt -join "`r`n")
    Not-Ekle "Wi-Fi profilleri" "$wfCount ag (XML + okunur sifre listesi)"
} catch { Not-Ekle "Wi-Fi" "Hata: $($_.Exception.Message)" }

# -------------------------------------------------------------------
# 3) Windows / Office lisanslari + dijital lisans durumu
# -------------------------------------------------------------------
Write-Host "[3/10] OEM / dijital lisans bilgileri..." -ForegroundColor Yellow
try {
    $lic = New-Object System.Collections.Generic.List[string]
    $oa3 = (Get-CimInstance -ClassName SoftwareLicensingService -ErrorAction SilentlyContinue).OA3xOriginalProductKey
    $lic.Add("BIOS/UEFI Gomulu OEM Anahtari (OA3xOriginalProductKey): $(if ($oa3) { $oa3 } else { '(Yok — dijital lisans veya KMS olabilir)' })")
    $lic.Add("Bilgisayar adi: $env:COMPUTERNAME | Kullanici: $env:USERNAME")
    $lic.Add("OS: $((Get-CimInstance Win32_OperatingSystem).Caption) ($((Get-CimInstance Win32_OperatingSystem).BuildNumber))")
    $lic.Add("Anakart: $((Get-CimInstance Win32_BaseBoard).Manufacturer) $((Get-CimInstance Win32_BaseBoard).Product) | Seri: $((Get-CimInstance Win32_BIOS).SerialNumber)")
    $lic.Add("")
    $lic.Add("--- slmgr /dli ---")
    $lic.Add((& cscript.exe //nologo "$env:SystemRoot\System32\slmgr.vbs" /dli 2>&1) -join "`r`n")
    $lic.Add("--- slmgr /xpr ---")
    $lic.Add((& cscript.exe //nologo "$env:SystemRoot\System32\slmgr.vbs" /xpr 2>&1) -join "`r`n")
    $lic.Add("")
    $lic.Add("NOT: Dijital lisans (Digital Entitlement) donanima baglidir. Format sonrasi AYNI surumu (Home/Pro) kurup internete baglaninca otomatik etkinlesir.")
    $lic.Add("Etkinlesmezse: Ayarlar > Etkinlestirme > Sorun Giderici > 'Bu cihazin donanimini yakin zamanda degistirdim' (Microsoft hesabin bagliysa).")
    Write-Utf8Bom -Path (Join-Path $HedefKlasor "03_Lisans_ve_Donanim_Kimligi.txt") -Text ($lic -join "`r`n")
    Not-Ekle "Windows OEM / Dijital lisans" "03_Lisans_ve_Donanim_Kimligi.txt"
} catch { Not-Ekle "Lisans" "Hata: $($_.Exception.Message)" }

# -------------------------------------------------------------------
# 4) Kurulu programlar + winget export + Store + Scoop/Choco
# -------------------------------------------------------------------
Write-Host "[4/10] Kurulu program envanteri ve winget export..." -ForegroundColor Yellow
try {
    $prgDir = Join-Path $HedefKlasor "04_Kurulu_Programlar"
    New-Item -ItemType Directory -Path $prgDir -Force | Out-Null
    $regPaths = @(
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    $apps = Get-ItemProperty $regPaths -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -and -not $_.SystemComponent } |
        Select-Object DisplayName, DisplayVersion, Publisher, InstallLocation |
        Sort-Object DisplayName -Unique
    $apps | Format-Table -AutoSize | Out-String -Width 220 | ForEach-Object { Write-Utf8Bom -Path (Join-Path $prgDir "Kurulu_Programlar_Listesi.txt") -Text $_ }
    $apps | Export-Csv -LiteralPath (Join-Path $prgDir "Kurulu_Programlar.csv") -NoTypeInformation -Encoding UTF8
    $wg = Get-Command winget.exe -ErrorAction SilentlyContinue
    if ($wg) {
        & winget.exe export -o (Join-Path $prgDir "winget_yeniden_kurulum.json") --include-versions --accept-source-agreements --disable-interactivity 2>&1 | Out-Null
    }
    Get-AppxPackage -ErrorAction SilentlyContinue | Where-Object { -not $_.IsFramework -and $_.SignatureKind -eq "Store" } |
        Select-Object Name, Version | Sort-Object Name | Format-Table -AutoSize | Out-String -Width 200 |
        ForEach-Object { Write-Utf8Bom -Path (Join-Path $prgDir "Microsoft_Store_Uygulamalari.txt") -Text $_ }
    $scoop = Join-Path $env:USERPROFILE "scoop\apps"
    if (Test-Path $scoop) { (Get-ChildItem $scoop -Directory).Name | Out-File (Join-Path $prgDir "Scoop_Uygulamalari.txt") -Encoding utf8 }
    Not-Ekle "Kurulu program envanteri" "$($apps.Count) program + winget_yeniden_kurulum.json"
} catch { Not-Ekle "Program envanteri" "Hata: $($_.Exception.Message)" }

# -------------------------------------------------------------------
# 5) Tarayicilar: Yer imleri -> HTML, Eklentiler -> Magaza linkli HTML, Firefox profil yedegi
# -------------------------------------------------------------------
Write-Host "[5/10] Tarayici yer imleri ve eklenti magaza baglantilari..." -ForegroundColor Yellow
try {
    $brDir = Join-Path $HedefKlasor "05_Tarayicilar"
    New-Item -ItemType Directory -Path $brDir -Force | Out-Null
    $chromiums = @(
        @{ id = "Brave"; root = "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data"; store = "https://chromewebstore.google.com/detail/{0}" },
        @{ id = "Chrome"; root = "$env:LOCALAPPDATA\Google\Chrome\User Data"; store = "https://chromewebstore.google.com/detail/{0}" },
        @{ id = "Edge"; root = "$env:LOCALAPPDATA\Microsoft\Edge\User Data"; store = "https://microsoftedge.microsoft.com/addons/detail/{0}" },
        @{ id = "OperaGX"; root = "$env:APPDATA\Opera Software\Opera GX Stable"; store = "https://chromewebstore.google.com/detail/{0}" },
        @{ id = "Vivaldi"; root = "$env:LOCALAPPDATA\Vivaldi\User Data"; store = "https://chromewebstore.google.com/detail/{0}" }
    )
    function Add-BmNode($node, $sb, [int]$depth) {
        if ($null -eq $node) { return }
        if ($node.type -eq "url") {
            [void]$sb.AppendLine(('{0}<DT><A HREF="{1}">{2}</A>' -f (' ' * ($depth * 4)), (HtmlEnc ([string]$node.url)), (HtmlEnc ([string]$node.name))))
        } elseif ($node.children) {
            [void]$sb.AppendLine(('{0}<DT><H3>{1}</H3>' -f (' ' * ($depth * 4)), (HtmlEnc ([string]$node.name))))
            [void]$sb.AppendLine(('{0}<DL><p>' -f (' ' * ($depth * 4))))
            foreach ($ch in $node.children) { Add-BmNode -node $ch -sb $sb -depth ($depth + 1) }
            [void]$sb.AppendLine(('{0}</DL><p>' -f (' ' * ($depth * 4))))
        }
    }
    $brCount = 0
    foreach ($b in $chromiums) {
        if (-not (Test-Path -LiteralPath $b.root)) { continue }
        $profDirs = @()
        if ($b.id -eq "OperaGX") { $profDirs = @(Get-Item -LiteralPath $b.root -ErrorAction SilentlyContinue) }
        else { $profDirs = @(Get-ChildItem -LiteralPath $b.root -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq "Default" -or $_.Name -match "^Profile \d+$" }) }
        foreach ($pd in $profDirs) {
            $bmFile = Join-Path $pd.FullName "Bookmarks"
            if (Test-Path -LiteralPath $bmFile) {
                try {
                    Copy-Item -LiteralPath $bmFile -Destination (Join-Path $brDir "$($b.id)_$($pd.Name)_Bookmarks.json") -Force
                    $bj = Get-Content -LiteralPath $bmFile -Raw -Encoding UTF8 | ConvertFrom-Json
                    $sb = New-Object System.Text.StringBuilder
                    [void]$sb.AppendLine('<!DOCTYPE NETSCAPE-Bookmark-file-1>')
                    [void]$sb.AppendLine('<META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">')
                    [void]$sb.AppendLine("<TITLE>$($b.id) $($pd.Name) Yer Imleri</TITLE>")
                    [void]$sb.AppendLine('<H1>Yer Imleri</H1><DL><p>')
                    foreach ($prop in $bj.roots.PSObject.Properties) {
                        if ($prop.Name -ne "sync_metadata") { Add-BmNode -node $prop.Value -sb $sb -depth 1 }
                    }
                    [void]$sb.AppendLine('</DL><p>')
                    Write-Utf8Bom -Path (Join-Path $brDir "$($b.id)_$($pd.Name)_Yer_Imleri_ICE_AKTAR.html") -Text $sb.ToString()
                    $brCount++
                } catch {}
            }
            # Eklentiler -> dogrudan magaza linkleri
            $extRoot = Join-Path $pd.FullName "Extensions"
            if (Test-Path -LiteralPath $extRoot) {
                $extItems = New-Object System.Collections.Generic.List[string]
                foreach ($eid in (Get-ChildItem -LiteralPath $extRoot -Directory -ErrorAction SilentlyContinue)) {
                    $ver = Get-ChildItem -LiteralPath $eid.FullName -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
                    if (-not $ver) { continue }
                    $mfP = Join-Path $ver.FullName "manifest.json"
                    if (-not (Test-Path -LiteralPath $mfP)) { continue }
                    try {
                        $mf = (Get-Content -LiteralPath $mfP -Raw -Encoding UTF8) -replace '^\uFEFF', '' | ConvertFrom-Json
                        $nm = [string]$mf.name
                        if ($nm -match "^__(MSG|APP|EXT)_(.+?)__$") {
                            $msgKey = $Matches[2]
                            foreach ($loc in @("tr", "en", "en_US", "en_GB")) {
                                $lp = Join-Path $ver.FullName "_locales\$loc\messages.json"
                                if (Test-Path -LiteralPath $lp) {
                                    $lm = ((Get-Content -LiteralPath $lp -Raw -Encoding UTF8) -replace '^\uFEFF', '' | ConvertFrom-Json)
                                    $entry = $lm.PSObject.Properties[$msgKey]
                                    if (-not $entry) { $entry = $lm.PSObject.Properties | Where-Object { $_.Name -ieq $msgKey } | Select-Object -First 1 }
                                    if ($entry -and $entry.Value.message) { $nm = ($entry.Value.message -split "\n")[0]; break }
                                }
                            }
                        }
                        $url = ($b.store -f $eid.Name)
                        if ($b.id -eq "Edge") { $url = "https://chromewebstore.google.com/detail/$($eid.Name)" }
                        if ($b.id -eq "OperaGX" -and $mf.homepage_url) { $url = [string]$mf.homepage_url }
                        $extItems.Add(('  <li><a href="{0}">{1}</a> <small>(v{2} — {3})</small></li>' -f (HtmlEnc $url), (HtmlEnc $nm), (HtmlEnc ([string]$mf.version)), $eid.Name))
                    } catch {}
                }
                if ($extItems.Count -gt 0) {
                    $eh = "<!DOCTYPE html><html lang='tr'><head><meta charset='utf-8'><title>$($b.id) $($pd.Name) Eklentileri</title>"
                    $eh += "<style>body{font-family:Segoe UI,sans-serif;max-width:860px;margin:32px auto;line-height:1.9;background:#111827;color:#e5e7eb}a{color:#60a5fa}small{color:#9ca3af}</style></head><body>"
                    $eh += "<h1>$($b.id) — $($pd.Name) Eklentileri ($($extItems.Count))</h1><p>Format sonrasi kurmak icin sirayla tiklayip 'Ekle' de:</p><ul>`r`n"
                    $eh += ($extItems -join "`r`n") + "`r`n</ul></body></html>"
                    Write-Utf8Bom -Path (Join-Path $brDir "$($b.id)_$($pd.Name)_Eklentiler_Magaza_Linkleri.html") -Text $eh
                }
            }
        }
    }
    # Firefox: bookmarkbackups (.jsonlz4) + sifre veritabani (DPAPI'ye bagli DEGILDIR; key4.db+logins.json birlikte tasinir)
    $ffRoot = Join-Path $env:APPDATA "Mozilla\Firefox\Profiles"
    if (Test-Path -LiteralPath $ffRoot) {
        foreach ($fp in (Get-ChildItem -LiteralPath $ffRoot -Directory -ErrorAction SilentlyContinue)) {
            $fd = Join-Path $brDir ("Firefox_" + $fp.Name)
            New-Item -ItemType Directory -Path $fd -Force | Out-Null
            $bb = Join-Path $fp.FullName "bookmarkbackups"
            if (Test-Path $bb) {
                New-Item -ItemType Directory -Path (Join-Path $fd "bookmarkbackups") -Force | Out-Null
                Copy-Item -Path (Join-Path $bb "*.jsonlz4") -Destination (Join-Path $fd "bookmarkbackups") -Force -ErrorAction SilentlyContinue
            }
            foreach ($fn in @("places.sqlite", "key4.db", "logins.json", "cert9.db", "cookies.sqlite", "extensions.json", "prefs.js")) {
                $srcF = Join-Path $fp.FullName $fn
                if (Test-Path -LiteralPath $srcF) { Copy-Item -LiteralPath $srcF -Destination $fd -Force -ErrorAction SilentlyContinue }
            }
        }
    }
    Not-Ekle "Tarayici yer imi & eklentileri" "$brCount profil HTML + Firefox jsonlz4/key4"
} catch { Not-Ekle "Tarayicilar" "Hata: $($_.Exception.Message)" }

# -------------------------------------------------------------------
# 6) Oyun platformlari: Steam kutuphaneleri, Epic manifestleri, Riot, GOG, Battle.net
# -------------------------------------------------------------------
Write-Host "[6/10] Oyun platformu yollari ve kutuphane haritalari..." -ForegroundColor Yellow
try {
    $gmDir = Join-Path $HedefKlasor "06_Oyun_Platformlari"
    New-Item -ItemType Directory -Path $gmDir -Force | Out-Null
    $gmInfo = New-Object System.Collections.Generic.List[string]
    $steamPath = (Get-ItemProperty "HKCU:\Software\Valve\Steam" -ErrorAction SilentlyContinue).SteamPath
    if (-not $steamPath -and (Test-Path "C:\Program Files (x86)\Steam\steamapps\libraryfolders.vdf")) { $steamPath = "C:\Program Files (x86)\Steam" }
    if ($steamPath -and (Test-Path (Join-Path $steamPath "steamapps\libraryfolders.vdf"))) {
        $sd = Join-Path $gmDir "Steam"
        New-Item -ItemType Directory -Path $sd -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $steamPath "steamapps\libraryfolders.vdf") -Destination $sd -Force
        $lfTxt = Get-Content -LiteralPath (Join-Path $steamPath "steamapps\libraryfolders.vdf") -Raw
        $paths = [regex]::Matches($lfTxt, '"path"\s+"([^"]+)"') | ForEach-Object { $_.Groups[1].Value -replace "\\\\", "\" }
        $gmInfo.Add("STEAM KUTUPHANE KLASORLERI (format sonrasi Steam > Ayarlar > Depolama > Surucu Ekle ile AYNI klasoru goster, oyunlari yeniden indirme!):")
        foreach ($p in $paths) { $gmInfo.Add("  - $p\steamapps") }
        $ud = Join-Path $steamPath "userdata"
        if (Test-Path $ud) {
            foreach ($u in (Get-ChildItem $ud -Directory -ErrorAction SilentlyContinue)) {
                foreach ($rel in @("7\remote\sharedconfig.vdf", "config\localconfig.vdf", "241100\remote\controller_config")) {
                    $sf = Join-Path $u.FullName $rel
                    if (Test-Path -LiteralPath $sf -PathType Leaf) {
                        $dd = Join-Path $sd "userdata\$($u.Name)\$(Split-Path -Parent $rel)"
                        New-Item -ItemType Directory -Path $dd -Force | Out-Null
                        Copy-Item -LiteralPath $sf -Destination $dd -Force -ErrorAction SilentlyContinue
                    }
                }
            }
        }
        if (Test-Path (Join-Path $steamPath "config\loginusers.vdf")) { Copy-Item (Join-Path $steamPath "config\loginusers.vdf") $sd -Force -ErrorAction SilentlyContinue }
    }
    $epicM = "C:\ProgramData\Epic\EpicGamesLauncher\Data\Manifests"
    if (Test-Path $epicM) {
        New-Item -ItemType Directory -Path (Join-Path $gmDir "Epic_Manifests") -Force | Out-Null
        Copy-Item -Path (Join-Path $epicM "*.item") -Destination (Join-Path $gmDir "Epic_Manifests") -Force -ErrorAction SilentlyContinue
        foreach ($it in (Get-ChildItem (Join-Path $gmDir "Epic_Manifests") -Filter "*.item")) {
            try { $j = Get-Content $it.FullName -Raw | ConvertFrom-Json; $gmInfo.Add("EPIC: $($j.DisplayName) -> $($j.InstallLocation)") } catch {}
        }
    }
    if (Test-Path "C:\ProgramData\Epic\UnrealEngineLauncher\LauncherInstalled.dat") {
        Copy-Item "C:\ProgramData\Epic\UnrealEngineLauncher\LauncherInstalled.dat" $gmDir -Force -ErrorAction SilentlyContinue
    }
    foreach ($rf in @("C:\ProgramData\Riot Games\RiotClientInstalls.json", "C:\ProgramData\Riot Games\Metadata\Riot Client\RiotClientSettings.yaml")) {
        if (Test-Path $rf) { Copy-Item $rf $gmDir -Force -ErrorAction SilentlyContinue; $gmInfo.Add("RIOT: $rf kopyalandi.") }
    }
    $gog = Get-ItemProperty "HKLM:\SOFTWARE\WOW6432Node\GOG.com\Games\*" -ErrorAction SilentlyContinue | Select-Object gameName, path
    if ($gog) { $gmInfo.Add("GOG OYUNLARI:"); foreach ($g in $gog) { $gmInfo.Add("  - $($g.gameName): $($g.path)") } }
    $xboxRoots = Get-ChildItem "HKLM:\SOFTWARE\Microsoft\GamingServices\PackageRepository\Root" -ErrorAction SilentlyContinue
    foreach ($drv in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
        foreach ($xr in @("XboxGames", "XboxGames\.GamingRoot")) {
            if (Test-Path (Join-Path "$($drv.Name):\" $xr)) { $gmInfo.Add("XBOX/GAME PASS kok klasoru: $($drv.Name):\XboxGames") }
        }
    }
    Write-Utf8Bom -Path (Join-Path $gmDir "OYUN_KUTUPHANELERI_VE_YOLLARI.txt") -Text ($gmInfo -join "`r`n")
    Not-Ekle "Oyun platformu haritalari" "Steam/Epic/Riot/GOG/Xbox yollari kaydedildi"
} catch { Not-Ekle "Oyun platformlari" "Hata: $($_.Exception.Message)" }

# -------------------------------------------------------------------
# 7) Uygulama ayarlari (OBS, Playnite, mpv, Afterburner, FanControl, DS4Windows, OpenRGB, qBittorrent vb.)
# -------------------------------------------------------------------
Write-Host "[7/10] Uygulama yapilandirmalari ve profiller..." -ForegroundColor Yellow
try {
    $cfgRoot = Join-Path $HedefKlasor "07_Uygulama_Ayarlari"
    New-Item -ItemType Directory -Path $cfgRoot -Force | Out-Null
    $harita = @(
        @{ ad = "OBS_Studio_Sahneler_Profiller"; src = @("$env:APPDATA\obs-studio"); not = "UYARI: service.json icinde yayin anahtarin (stream key) olabilir. Yeni PC'de OBS'yi KAPATIP bu klasoru %APPDATA%\\obs-studio icine kopyala." },
        @{ ad = "Playnite"; src = @("$env:APPDATA\Playnite", "$env:LOCALAPPDATA\Playnite"); not = "Playnite tasinabilir kullaniyorsan kurulum klasorundeki 'library' klasorunu ayrica yedekle." },
        @{ ad = "mpv_ve_mpvnet"; src = @("$env:APPDATA\mpv", "$env:APPDATA\mpv.net", "$env:LOCALAPPDATA\mpv.net", "$env:LOCALAPPDATA\mpv", "C:\Tools\mpv\portable_config"); not = "mpv.conf / input.conf / shaders / script-opts." },
        @{ ad = "MSI_Afterburner_Profiller_Undervolt"; src = @("C:\Program Files (x86)\MSI Afterburner\Profiles", "C:\Program Files\MSI Afterburner\Profiles"); not = "Undervolt egrileri (Profiles klasoru) ve MSIAfterburner.cfg." },
        @{ ad = "FanControl_Egriler"; src = @("C:\Program Files (x86)\FanControl", "C:\Tools\FanControl"); filtre = "*.json"; not = "userConfig.json ve fan egri profilleri." },
        @{ ad = "DS4Windows_Profiller"; src = @("$env:APPDATA\DS4Windows", "C:\Tools\DS4Windows\Profiles"); not = "Profiles.xml, Actions.xml, Macros." },
        @{ ad = "OpenRGB_Profiller"; src = @("$env:APPDATA\OpenRGB", "C:\Tools\OpenRGB"); filtre = "*.orp"; not = ".orp aydinlatma profilleri." },
        @{ ad = "qBittorrent_Config_ve_Fastresume"; src = @("$env:APPDATA\qBittorrent", "$env:LOCALAPPDATA\qBittorrent\BT_backup"); not = "D:/E: diskinde torrent verileri duruyorsa BT_backup icindeki .fastresume + .torrent dosyalari sayesinde sifirdan kontrol/indirme yapmaz!" },
        @{ ad = "ShareX"; src = @("$env:USERPROFILE\Documents\ShareX"); filtre = "*.json"; not = "UYARI: UploadersConfig.json icinde API anahtarlari olabilir." },
        @{ ad = "PowerToys"; src = @("$env:LOCALAPPDATA\Microsoft\PowerToys"); not = "FancyZones duzenleri ve Keyboard Manager eslemeleri." },
        @{ ad = "Windows_Terminal"; src = @("$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState", "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState"); filtre = "settings.json"; not = "Terminal profilleri ve kisayollar." },
        @{ ad = "NotepadPP_Oturum_Kisayol"; src = @("$env:APPDATA\Notepad++"); filtre = "*.xml"; not = "Acik sekmeler (session.xml) ve kisayollar." },
        @{ ad = "Everything_Arama"; src = @("$env:APPDATA\Everything", "C:\Program Files\Everything"); filtre = "*.ini,*.csv"; not = "Everything.ini, Bookmarks.csv, Filters.csv." },
        @{ ad = "TwinkleTray"; src = @("$env:APPDATA\twinkle-tray"); not = "Monitor parlaklik ayarlari." },
        @{ ad = "VSCode_Cursor_Antigravity_Ayarlar"; src = @("$env:APPDATA\Code\User", "$env:APPDATA\Cursor\User", "$env:APPDATA\Antigravity\User", "$env:APPDATA\VSCodium\User"); filtre = "settings.json,keybindings.json,argv.json,*.code-snippets"; not = "Sadece ayar/kisayol/snippet alinir; globalStorage tokenlari DPAPI'ye baglidir, yeni PC'de tekrar giris yap." },
        @{ ad = "WinUtil_ve_Guvenli_Baslat"; src = @("C:\Tools\WinUtil\Yedekler"); not = "Onceki WinUtil geri alma noktalari." }
    )
    $cfgNotlari = New-Object System.Collections.Generic.List[string]
    $kopyaSay = 0
    foreach ($h in $harita) {
        $hedefH = Join-Path $cfgRoot $h.ad
        $bulundu = $false
        foreach ($s in $h.src) {
            if (-not (Test-Path -LiteralPath $s)) { continue }
            $bulundu = $true
            $altAd = (Split-Path -Leaf $s.TrimEnd("\"))
            if (-not $altAd) { $altAd = "kok" }
            $dst = Join-Path $hedefH $altAd
            if ($h.filtre) {
                New-Item -ItemType Directory -Path $dst -Force | Out-Null
                foreach ($pat in ($h.filtre -split ",")) {
                    Get-ChildItem -LiteralPath $s -Filter $pat.Trim() -File -Recurse -Depth 2 -ErrorAction SilentlyContinue | ForEach-Object {
                        $relD = $_.DirectoryName.Substring($s.TrimEnd("\").Length).TrimStart("\")
                        $od = Join-Path $dst $relD
                        New-Item -ItemType Directory -Path $od -Force | Out-Null
                        Copy-Item -LiteralPath $_.FullName -Destination $od -Force -ErrorAction SilentlyContinue
                    }
                }
            } else {
                New-Item -ItemType Directory -Path $hedefH -Force | Out-Null
                & robocopy.exe "$s" "$dst" /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP /XF "*.log" "*.dmp" "Cache" "GPUCache" "Code Cache" /XD "Cache" "GPUCache" "Code Cache" "blob_storage" | Out-Null
            }
        }
        if ($bulundu) {
            $kopyaSay++
            $cfgNotlari.Add("[$($h.ad)] Kaynak: $($h.src -join ' | ')`r`n  NOT: $($h.not)")
            if ($h.ad -eq "MSI_Afterburner_Profiller_Undervolt") {
                foreach ($cf in @("C:\Program Files (x86)\MSI Afterburner\MSIAfterburner.cfg", "C:\Program Files\MSI Afterburner\MSIAfterburner.cfg")) {
                    if (Test-Path $cf) { New-Item -ItemType Directory -Path $hedefH -Force | Out-Null; Copy-Item $cf $hedefH -Force -ErrorAction SilentlyContinue }
                }
            }
        }
    }
    Write-Utf8Bom -Path (Join-Path $cfgRoot "_AYARLARI_GERI_YUKLEME_NOTLARI.txt") -Text ($cfgNotlari -join "`r`n`r`n")
    Not-Ekle "Uygulama ayarlari" "$kopyaSay uygulama ayar seti kopyalandi"
} catch { Not-Ekle "Uygulama ayarlari" "Hata: $($_.Exception.Message)" }

# -------------------------------------------------------------------
# 8) Gelistirici / SSH / Yapiskan Notlar / PowerShell profili
# -------------------------------------------------------------------
Write-Host "[8/10] SSH anahtarlari, Git, PowerShell profili, Sticky Notes..." -ForegroundColor Yellow
try {
    $devDir = Join-Path $HedefKlasor "08_Gelistirici_ve_Notlar"
    New-Item -ItemType Directory -Path $devDir -Force | Out-Null
    $ssh = Join-Path $env:USERPROFILE ".ssh"
    if (Test-Path $ssh) {
        Copy-Item -LiteralPath $ssh -Destination (Join-Path $devDir ".ssh_GIZLI_TUT") -Recurse -Force -ErrorAction SilentlyContinue
    }
    foreach ($gf in @(".gitconfig", ".wslconfig")) {
        $gp = Join-Path $env:USERPROFILE $gf
        if (Test-Path $gp) { Copy-Item $gp $devDir -Force -ErrorAction SilentlyContinue }
    }
    foreach ($psp in @("$env:USERPROFILE\Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1", "$env:USERPROFILE\Documents\PowerShell\Microsoft.PowerShell_profile.ps1")) {
        if (Test-Path $psp) { Copy-Item $psp $devDir -Force -ErrorAction SilentlyContinue }
    }
    $sn = Get-ChildItem "$env:LOCALAPPDATA\Packages\Microsoft.MicrosoftStickyNotes_*\LocalState\plum.sqlite" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($sn) { Copy-Item $sn.FullName (Join-Path $devDir "StickyNotes_plum.sqlite") -Force -ErrorAction SilentlyContinue }
    $fonts = Get-ItemProperty "HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts" -ErrorAction SilentlyContinue
    if ($fonts) { $fonts | Out-File (Join-Path $devDir "Kullanici_Fontlari.txt") -Encoding utf8 }
    Not-Ekle "Gelistirici & Sticky Notes" ".ssh (GIZLI!), .gitconfig, PS profili, plum.sqlite"
} catch { Not-Ekle "Gelistirici" "Hata: $($_.Exception.Message)" }

# -------------------------------------------------------------------
# 9) Ag, statik IP, hosts, yazicilar, eslenen ag suruculeri, uzak masaustu ID'leri
# -------------------------------------------------------------------
Write-Host "[9/10] Ag ayarlari, hosts, yazicilar, AnyDesk/RustDesk ID..." -ForegroundColor Yellow
try {
    $netDir = Join-Path $HedefKlasor "09_Ag_ve_Sistem"
    New-Item -ItemType Directory -Path $netDir -Force | Out-Null
    $netTxt = New-Object System.Collections.Generic.List[string]
    $netTxt.Add("=== IP YAPILANDIRMASI (statik IP kullaniyorsan not al) ===")
    $netTxt.Add((Get-NetIPConfiguration -ErrorAction SilentlyContinue | Format-List | Out-String -Width 200))
    $netTxt.Add("=== DNS SUNUCULARI ===")
    $netTxt.Add((Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Format-Table -AutoSize | Out-String -Width 200))
    $netTxt.Add("=== YAZICILAR ===")
    $netTxt.Add((Get-Printer -ErrorAction SilentlyContinue | Format-Table Name, DriverName, PortName -AutoSize | Out-String -Width 200))
    $netTxt.Add("=== ESLENEN AG SURUCULERI ===")
    $netTxt.Add((& net.exe use 2>&1) -join "`r`n")
    $netTxt.Add((Get-SmbMapping -ErrorAction SilentlyContinue | Format-Table -AutoSize | Out-String -Width 200))
    $any = Get-Content "C:\Program Files (x86)\AnyDesk\service.conf", "$env:APPDATA\AnyDesk\system.conf", "$env:APPDATA\AnyDesk\service.conf" -ErrorAction SilentlyContinue | Select-String "ad.anynet.id"
    if ($any) { $netTxt.Add("=== ANYDESK ID ==="); $netTxt.Add(($any | ForEach-Object { $_.Line }) -join "`r`n") }
    Write-Utf8Bom -Path (Join-Path $netDir "Ag_Yazici_UzakErisim_Raporu.txt") -Text ($netTxt -join "`r`n")
    $hostsF = "$env:SystemRoot\System32\drivers\etc\hosts"
    if ((Get-Item $hostsF -ErrorAction SilentlyContinue).Length -gt 900) {
        Copy-Item $hostsF (Join-Path $netDir "hosts_DUZENLENMIS_OLABILIR.txt") -Force -ErrorAction SilentlyContinue
    }
    $tasks = Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskPath -notlike "\Microsoft*" -and $_.Author -notmatch "Microsoft|NVIDIA|Adobe|Google|Mozilla" }
    if ($tasks) { $tasks | Select-Object TaskName, TaskPath, State, Author | Format-Table -AutoSize | Out-String -Width 200 | ForEach-Object { Write-Utf8Bom -Path (Join-Path $netDir "Ozel_Zamanlanmis_Gorevler.txt") -Text $_ } }
    Not-Ekle "Ag / yazici / uzak erisim" "IP, DNS, yazicilar, net use, AnyDesk ID"
} catch { Not-Ekle "Ag & Sistem" "Hata: $($_.Exception.Message)" }

# -------------------------------------------------------------------
# 10) BCD metin dokumu + Gorev cubugu sabitlenenler + Geri Yukleme Rehberi
# -------------------------------------------------------------------
Write-Host "[10/10] Acilis yapilandirmasi (BCD) dokumu ve geri yukleme rehberi..." -ForegroundColor Yellow
try {
    $bcdTxt = (& bcdedit.exe /enum all 2>&1) -join "`r`n"
    Write-Utf8Bom -Path (Join-Path $HedefKlasor "10_BCD_Acilis_Yapilandirmasi_Dokumu.txt") -Text $bcdTxt
    if (Test-Admin) {
        New-Item -ItemType Directory -Path (Join-Path $HedefKlasor "10_BCD") -Force | Out-Null
        & bcdedit.exe /export (Join-Path $HedefKlasor "10_BCD\BCD_Yedek_$damga") 2>&1 | Out-Null
    }
    $pins = Get-ChildItem "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar" -Filter "*.lnk" -ErrorAction SilentlyContinue | Select-Object -ExpandProperty BaseName
    if ($pins) { Write-Utf8Bom -Path (Join-Path $HedefKlasor "10_Gorev_Cubugu_Sabitlenen_Programlar.txt") -Text ($pins -join "`r`n") }
} catch {}

$rehber = @"
====================================================================
 FORMAT ONCESI DIJITAL HAYAT YEDEGI — GERI YUKLEME REHBERI
 Olusturma: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') | PC: $env:COMPUTERNAME
====================================================================

!!! FORMAT ATMADAN ONCE SON 3 KONTROL (BUNLAR GERI ALINAMAZ) !!!
1. TARAYICI SIFRELERI (Chrome / Brave / Edge / Opera GX):
   Windows DPAPI + Chrome App-Bound Encryption yuzunden eski 'User Data'
   klasorunu yeni Windows'a kopyalamak KAYITLI SIFRELERI VE OTURUMLARI GERI GETIRMEZ!
   Yapman gereken (format atmadan once, simdi!):
   - Tarayicida Senkronizasyon (Sync) acik mi kontrol et VEYA
   - Ayarlar > Sifre Yoneticisi > Sifreleri Disa Aktar (CSV) yap; CSV'yi sifreli
     tut, format sonrasi ice aktarip CSV'yi imha et (veya Bitwarden/KeePass kullan).
   - 2FA / Authenticator (Google Authenticator, Steam Guard kurtarma kodlari Rxxxxx,
     Discord/Valorant yedek kodlari) telefonunda veya kagitta hazir olsun!

2. D: / E: VERI DISKLERINDE BITLOCKER:
   '01_KRITIK_BitLocker_Kurtarma_Anahtarlari.txt' dosyasini telefonuna fotograf/
   bulut olarak da al. C:'yi formatlarsan D:/E:'nin otomatik acma anahtari silinir!
   Yeni Windows'ta D: kilitli gelirse:
     manage-bde -unlock D: -RecoveryPassword 000000-000000-... (48 hane)
   sonra BitLocker'i kapat veya yeni sisteme bagla.

3. OYUN KAYITLARI (SAVE):
   Bu betik platform yollarini kaydetti; oyun ici ilerlemeler icin USB'deki
   Format_Sonrasi\5_Oyun_Kayitlari_Ludusavi_Yedekle_Geri_Yukle.bat -> YEDEKLE calistir!
   (Ludusavi 10.000+ oyunun gercek save konumunu bilir.)

--------------------------------------------------------------------
FORMAT SONRASI HIZLI GERI YUKLEME SIRASI
--------------------------------------------------------------------
[A] Wi-Fi baglantisini tek tikla kur:
    Yonetici CMD:
      netsh wlan add profile filename="G:\Yedekler\Dijital_Hayat_...\02_WiFi_Profilleri_XML\Wi-Fi-AG_ADI.xml" user=all
    Sifreyi telefonundan okumak icin: 02_WiFi_Sifreleri_OKU.txt

[B] Programlari toplu geri kur:
    1) USB > Format_Sonrasi > 4_Kisisel_55_Program_Tek_Tik_Kurulum_YONETICI.bat (62+ resmi/dogrulanmis adim)
    2) Ekstra winget programlarin icin (istege bagli):
       winget import -i "...\04_Kurulu_Programlar\winget_yeniden_kurulum.json" --accept-package-agreements --accept-source-agreements
       (Not: Bazilari artik winget'te olmayabilir; hata verenleri listeden elle kur.)

[C] Tarayici yer imleri + eklentiler:
    1) Yeni tarayiciyi ac > Ayarlar > Yer Imleri > Yer imlerini ve ayarlari ice aktar
       > 'Yer Imleri HTML Dosyasi' > 05_Tarayicilar\..._Yer_Imleri_ICE_AKTAR.html sec.
    2) 05_Tarayicilar\..._Eklentiler_Magaza_Linkleri.html dosyasini cift tikla;
       listedeki her eklentinin magaza sayfasini acip 'Ekle' de.
    3) Firefox'ta: Ctrl+Shift+O (Kutuphane) > Ice Aktar ve Yedekle > Geri Yukle > Dosya Sec
       > 05_Tarayicilar\Firefox_...\bookmarkbackups\*.jsonlz4 sec.
       Firefox sifreleri (Primary Password YOKSA): Firefox'u KAPAT, key4.db + logins.json +
       cert9.db dosyalarini yeni %APPDATA%\Mozilla\Firefox\Profiles\<profil> icine kopyala.

[D] Oyunlari bastan INDIRMEDEN tanit:
    - Steam: Steam > Ayarlar > Depolama > Ustteki surucu menusu > Surucu Ekle >
      06_Oyun_Platformlari\OYUN_KUTUPHANELERI_VE_YOLLARI.txt icindeki D:\SteamLibrary
      gibi klasoru sec -> oyunlar aninda 'Yuklu' gorunur!
    - Epic: Oyunu yeni kuruyormus gibi D:'de ayni klasore 'Yukle' de, %1-2 indirirken duraklat,
      Epic'i tamamen kapat, eski oyun dosyalarini o klasore kopyala/birlestir, devam et -> dogrular.
    - Riot: Riot Client > Ayarlar > oyun yolunu eski klasore yonlendir.
    - qBittorrent: qBittorrent KAPALIYKEN 07_Uygulama_Ayarlari\qBittorrent...\ altindaki
      config + BT_backup (.fastresume/.torrent) dosyalarini ayni %APPDATA% / %LOCALAPPDATA%
      konumlarina koy; D:/E:'deki veriler duruyorsa indirilenler hemen geri gelir!

[E] Uygulama ayarlari (OBS, Afterburner undervolt, FanControl, mpv, PowerToys):
    07_Uygulama_Ayarlari\_AYARLARI_GERI_YUKLEME_NOTLARI.txt dosyasindaki notlari oku.
    Her uygulamayi ONCE bir kez acip KAPAT, sonra eski ayar klasorunu ustune kopyala.
    OBS sahneleri: %APPDATA%\obs-studio | Afterburner: Profiles klasoru + .cfg
    FanControl: userConfig.json | DS4Windows: %APPDATA%\DS4Windows

[G] Guvenlik notu:
    08_Gelistirici_ve_Notlar\.ssh_GIZLI_TUT icinde OZEL ANAHTARLARIN var!
    ShareX/OBS ayarlarinda API/yayin anahtarlari olabilir. Bu yedek klasorunu
    herkese acik bulut diskinde veya baskasinin USB'sinde BIRAKMA!
====================================================================
"@
Write-Utf8Bom -Path (Join-Path $HedefKlasor "0_ONCE_OKU_GERI_YUKLEME_REHBERI.txt") -Text $rehber

Write-Host "`n==================== OZET ====================" -ForegroundColor Cyan
foreach ($l in $ozet) { Write-Host "  $l" }
Write-Utf8Bom -Path (Join-Path $HedefKlasor "OZET_RAPOR.txt") -Text (($ozet -join "`r`n") + "`r`n")
Write-Host "`n[TAMAM] Dijital hayat yedegi hazir: $HedefKlasor" -ForegroundColor Green
if ($veriDisiSifreli.Count -gt 0) {
    Write-Host "[ONEMLI] $($veriDisiSifreli -join ', ') icin BitLocker 48 haneli kurtarma parolasini mutlaka dogrula!" -ForegroundColor Red
}
if (-not $Etkilesimsiz) {
    $ac = Read-Host "Yedek klasoru ve Geri Yukleme Rehberi acilsin mi? (E/h)"
    if ($ac -ine "h") {
        Start-Process explorer.exe $HedefKlasor
        Start-Process notepad.exe (Join-Path $HedefKlasor "0_ONCE_OKU_GERI_YUKLEME_REHBERI.txt")
    }
}
