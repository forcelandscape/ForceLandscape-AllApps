[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$AracId,
    [switch]$SadeceIndir,
    [switch]$EtkilesimsizIndir
)
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Invoke-NativeContinue([scriptblock]$Block) {
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try { . $Block } finally { $ErrorActionPreference = $prevEap }
}
function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Write-Utf8FileNoBom([string]$Path, [string]$Text) {
    New-Item -ItemType Directory -Path (Split-Path -Parent $Path) -Force | Out-Null
    [System.IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.UTF8Encoding($false)))
}

# Konum cozumleme: hem USB uzerinden (G:\Programlar\scripts) hem paket sablonundan calisir
$progDir = Split-Path -Parent $PSScriptRoot
$usbRoot = Split-Path -Parent $progDir
$paketKok = $null
if ((Split-Path -Leaf $usbRoot) -ieq "sablon") {
    $paketKok = Split-Path -Parent $usbRoot
    foreach ($v in (Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.FileSystemLabel -eq "Ventoy" -and $_.DriveLetter })) {
        $aday = "$($v.DriveLetter):"
        if (Test-Path -LiteralPath (Join-Path $aday "ventoy")) { $usbRoot = $aday; break }
    }
}

$katYolu = Join-Path $progDir "tasinabilir_araclar.json"
if (-not (Test-Path -LiteralPath $katYolu)) { throw "Katalog bulunamadi: $katYolu" }
$katalog = Get-Content -LiteralPath $katYolu -Raw -Encoding UTF8 | ConvertFrom-Json
$arac = $katalog.windows | Where-Object { $_.id -eq $AracId } | Select-Object -First 1
if (-not $arac) { throw "Bilinmeyen arac kimligi: $AracId" }

$lisansEtiket = if ($arac.lisans -eq "ACIK KAYNAK") { "[ACIK KAYNAK]" } else { "[UCRETSIZ - kapali kaynak]" }
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host (" {0}  {1}" -f $arac.tr_ad, $lisansEtiket) -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host (" NE ISE YARAR: " + $arac.ne_ise_yarar) -ForegroundColor White
Write-Host ""

# WinUtil HICBIR ZAMAN ham calistirilmaz -> her zaman yedekli guvenli merkezden gecer
if ($arac.kaynak -eq "special_winutil") {
    $merkez = Join-Path $usbRoot "Format_Sonrasi\6_WinUtil_ve_Ince_Ayar_Merkezi_YONETICI.bat"
    if (-not (Test-Path -LiteralPath $merkez)) { throw "Ince Ayar Merkezi bulunamadi: $merkez" }
    Start-Process -FilePath $merkez -WorkingDirectory (Split-Path -Parent $merkez)
    exit 0
}

function Find-PortableExe {
    if ($arac.dest_file) {
        $df = Join-Path $usbRoot ([string]$arac.dest_file -replace "/", "\")
        if (Test-Path -LiteralPath $df) { return Get-Item -LiteralPath $df }
        return $null
    }
    $dd = Join-Path $usbRoot ([string]$arac.dest_dir -replace "/", "\")
    if (-not (Test-Path -LiteralPath $dd)) { return $null }
    $adlar = @($arac.exe_glob) | Where-Object { $_ }
    $bulunan = @(Get-ChildItem -LiteralPath $dd -Recurse -File -ErrorAction SilentlyContinue | Where-Object {
        $ad = $_.Name
        $eslesti = $false
        foreach ($g in $adlar) { if ($ad -like $g) { $eslesti = $true; break } }
        if (-not $eslesti) { return $false }
        if ($arac.exclude_regex -and $ad -match [string]$arac.exclude_regex) { return $false }
        if ($ad -match "(?i)unins|crashpad|updater|elevate") { return $false }
        return $true
    } | Sort-Object { $_.FullName.Length })
    if ($bulunan.Count -gt 0) { return $bulunan[0] }
    return $null
}

function Get-ManifestItem([string]$Kaynak, [string]$Id) {
    $mfYol = $null
    if ($paketKok -and (Test-Path -LiteralPath (Join-Path $paketKok ($Kaynak + "_manifest.json")))) {
        $mfYol = Join-Path $paketKok ($Kaynak + "_manifest.json")
    } elseif ($Kaynak -eq "ek") {
        $aday = Join-Path $usbRoot "_Linkler\ek_manifest.json"
        if (Test-Path -LiteralPath $aday) { $mfYol = $aday }
    } else {
        $aday = Join-Path $usbRoot ("_Linkler\" + $Kaynak + "_manifest.json")
        if (Test-Path -LiteralPath $aday) { $mfYol = $aday }
    }
    if (-not $mfYol) {
        $ust = Join-Path $usbRoot "_Linkler"
        if ($paketKok) { $ust = $paketKok }
        if ($Kaynak -eq "ek") { $mfYol = Join-Path $ust "ek_manifest.json" } else { $mfYol = Join-Path $ust ($Kaynak + "_manifest.json") }
    }
    if (-not (Test-Path -LiteralPath $mfYol)) { throw "Manifest bulunamadi ($Kaynak): $mfYol" }
    $mf = Get-Content -LiteralPath $mfYol -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($Kaynak -eq "v5") {
        $it = @($mf.usb_portable_tools | Where-Object { $_.id -eq $Id })[0]
        if (-not $it) { throw "v5_manifest icinde $Id yok" }
        return [pscustomobject]@{
            urls = @($it.urls); sha256 = [string]$it.sha256
            dest_file = [string]$it.dest_file; dest_dir = [string]$it.dest_dir
            main_exe = [string]$it.main_exe_glob; kind = [string]$it.kind
            signer = [string]$it.expected_signer_contains; verify_exe = ""
        }
    } elseif ($Kaynak -eq "ek") {
        $it = $mf.portable_apps.$Id
        if (-not $it) { throw "ek_manifest icinde $Id yok" }
        $kind = if ($it.dest_file) { "file" } else { "zip_dir" }
        return [pscustomobject]@{
            urls = @($it.urls); sha256 = [string]$it.sha256
            dest_file = [string]$it.dest_file; dest_dir = [string]$it.dest_dir
            main_exe = [string]$it.main_exe; kind = $kind
            signer = ""; verify_exe = [string]$it.verify_zip_and_authenticode_exe
        }
    } else {
        $it = @($mf.usb_precache_apps | Where-Object { $_.id -eq $Id })[0]
        if (-not $it) { throw "v4_manifest icinde $Id yok" }
        return [pscustomobject]@{
            urls = @($it.urls); sha256 = [string]$it.sha256
            dest_file = [string]$it.dest_file; dest_dir = [string]$it.dest_dir
            main_exe = [string]$it.main_exe; kind = "zip_dir"
            signer = ""; verify_exe = ""
        }
    }
}

function Get-DownloadVerified([string[]]$Urls, [string]$OutFile, [string]$Sha256) {
    if ((Test-Path -LiteralPath $OutFile) -and $Sha256) {
        $h = (Get-FileHash -LiteralPath $OutFile -Algorithm SHA256).Hash
        if ($h -ieq $Sha256) { Write-Host "  [ONBELLEK] Indirilen dosyanin SHA-256'si dogrulandi." -ForegroundColor DarkGray; return $true }
        Remove-Item -LiteralPath $OutFile -Force -ErrorAction SilentlyContinue
    }
    foreach ($u in $Urls) {
        try {
            Write-Host "  Indiriliyor: $u" -ForegroundColor Gray
            Invoke-NativeContinue { & curl.exe -fL --retry 2 --connect-timeout 25 -A "Mozilla/5.0 (Windows NT 10.0; Win64; x64)" -o "$OutFile" "$u" }
            if (-not (Test-Path -LiteralPath $OutFile) -or (Get-Item -LiteralPath $OutFile).Length -lt 1024) { continue }
            if ($Sha256) {
                $h = (Get-FileHash -LiteralPath $OutFile -Algorithm SHA256).Hash
                if ($h -ieq $Sha256) { Write-Host "  [OK] SHA-256 dogrulandi." -ForegroundColor Green; return $true }
                Write-Host "  [RED] SHA-256 uyusmadi! Dosya calistirilmayacak." -ForegroundColor Red
                Remove-Item -LiteralPath $OutFile -Force -ErrorAction SilentlyContinue
            } else {
                return $true
            }
        } catch { Write-Host "  [UYARI] $($_.Exception.Message)" -ForegroundColor DarkYellow }
    }
    return $false
}

function Install-ThisPortable {
    $mi = Get-ManifestItem -Kaynak ([string]$arac.kaynak) -Id ([string]$arac.indirme_id)
    $onbellek = Join-Path $env:TEMP "GhostRescue_USB_Onbellek"
    New-Item -ItemType Directory -Path $onbellek -Force | Out-Null
    $leaf = Split-Path -Leaf ([uri]$mi.urls[0]).AbsolutePath
    $indirilen = Join-Path $onbellek $leaf
    $sha = if ($mi.sha256 -and $mi.sha256 -ne "") { $mi.sha256 } else { "" }
    if (-not (Get-DownloadVerified -Urls $mi.urls -OutFile $indirilen -Sha256 $sha)) { return $false }

    if ($mi.kind -eq "zip_dir") {
        $hedefDir = Join-Path $usbRoot ($mi.dest_dir -replace "/", "\")
        $gecici = Join-Path $onbellek ("ex_" + $arac.id)
        if (Test-Path -LiteralPath $gecici) { Remove-Item -LiteralPath $gecici -Recurse -Force }
        Expand-Archive -LiteralPath $indirilen -DestinationPath $gecici -Force
        $ust = @(Get-ChildItem -LiteralPath $gecici -Force)
        $kaynakDir = $gecici
        if ($ust.Count -eq 1 -and $ust[0].PSIsContainer) { $kaynakDir = $ust[0].FullName }
        if ($mi.verify_exe) {
            $imzaExe = Get-ChildItem -LiteralPath $gecici -Filter $mi.verify_exe -Recurse -File | Select-Object -First 1
            if (-not $imzaExe) { Write-Host "  [RED] Arsivde dogrulanacak EXE bulunamadi: $($mi.verify_exe)" -ForegroundColor Red; return $false }
            $sg = Get-AuthenticodeSignature -LiteralPath $imzaExe.FullName
            if ($sg.Status -ne "Valid") { Write-Host "  [RED] $($mi.verify_exe) dijital imzasi GECERSIZ! Kurulmadi." -ForegroundColor Red; return $false }
            Write-Host "  [OK] Authenticode imzasi gecerli: $($sg.SignerCertificate.Subject)" -ForegroundColor Green
        }
        New-Item -ItemType Directory -Path $hedefDir -Force | Out-Null
        Invoke-NativeContinue { & robocopy.exe "$kaynakDir" "$hedefDir" /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null }
        Remove-Item -LiteralPath $gecici -Recurse -Force -ErrorAction SilentlyContinue
    } else {
        $hedefDosya = Join-Path $usbRoot ($mi.dest_file -replace "/", "\")
        New-Item -ItemType Directory -Path (Split-Path -Parent $hedefDosya) -Force | Out-Null
        if ($mi.signer) {
            $sg = Get-AuthenticodeSignature -LiteralPath $indirilen
            if ($sg.Status -ne "Valid" -or [string]$sg.SignerCertificate.Subject -notmatch [regex]::Escape($mi.signer)) {
                Write-Host "  [RED] Imza dogrulanamadi ($($mi.signer) bekleniyordu)!" -ForegroundColor Red; return $false
            }
        }
        Copy-Item -LiteralPath $indirilen -Destination $hedefDosya -Force
        if ($sha -and ((Get-FileHash -LiteralPath $hedefDosya -Algorithm SHA256).Hash -ine $sha)) {
            Remove-Item -LiteralPath $hedefDosya -Force -ErrorAction SilentlyContinue
            return $false
        }
    }
    return ($null -ne (Find-PortableExe))
}

try {
    $exe = Find-PortableExe
    if (-not $exe) {
        Write-Host " [DURUM] Bu arac henuz USB'de yok." -ForegroundColor Yellow
        $onay = "E"
        if (-not $EtkilesimsizIndir) {
            $onay = Read-Host " Simdi resmi kaynagindan indirip SHA-256/imza dogrulayip USB'ye ekleyeyim mi? [E/H]"
        }
        if ($onay -inotmatch "^(E|Y)$") { Write-Host " Iptal edildi." -ForegroundColor DarkGray; exit 2 }
        if (-not (Install-ThisPortable)) { Write-Host " [HATA] Indirme veya dogrulama basarisiz oldu. Internet baglantisini kontrol et." -ForegroundColor Red; exit 1 }
        $exe = Find-PortableExe
        Write-Host " [OK] USB'ye eklendi ve dogrulandi: $($exe.FullName)" -ForegroundColor Green
    }
    if ($SadeceIndir) { exit 0 }

    Unblock-File -LiteralPath $exe.FullName -ErrorAction SilentlyContinue
    if ($arac.dest_dir) {
        $dd = Join-Path $usbRoot ([string]$arac.dest_dir -replace "/", "\")
        if (Test-Path -LiteralPath $dd) { Get-ChildItem -LiteralPath $dd -Recurse -File -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue }
    }
    $calisma = $exe.DirectoryName
    Write-Host " Aciliyor: $($exe.Name) $(if ($arac.yonetici_gerekli) { '(Yonetici izni istenecek — sensor/donanim erisimi icin)' })" -ForegroundColor Green
    try {
        if ($arac.yonetici_gerekli -and -not (Test-Admin)) {
            Start-Process -FilePath $exe.FullName -WorkingDirectory $calisma -Verb RunAs
        } else {
            Start-Process -FilePath $exe.FullName -WorkingDirectory $calisma
        }
    } catch {
        Write-Host " [IPTAL] Yonetici onayi verilmedigi icin acilmadi: $($_.Exception.Message)" -ForegroundColor Yellow
        exit 1
    }
    exit 0
} catch {
    Write-Host " [HATA] $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
