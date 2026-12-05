[CmdletBinding()]
param(
    [ValidateSet("Linux", "SadeceWindows", "SadeceBcd", "Sor")]
    [string]$Senaryo = "Sor",
    [int]$MenuSaniye = 15,
    [switch]$SadeceRapor
)
$ErrorActionPreference = "Stop"
function Invoke-NativeContinue([scriptblock]$Block) {
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try { . $Block } finally { $ErrorActionPreference = $prevEap }
}

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$ciftBootKok = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$yedekKok = Join-Path $ciftBootKok "Yedekler"
New-Item -ItemType Directory -Path $yedekKok -Force | Out-Null
$damga = Get-Date -Format "yyyyMMdd_HHmmss"
$satirlar = New-Object System.Collections.Generic.List[string]
function Log([string]$m, [string]$c = "Gray") { Write-Host $m -ForegroundColor $c; $satirlar.Add($m) }

function Get-EfiPartition {
    Get-Partition -ErrorAction SilentlyContinue | Where-Object {
        $_.GptType -eq "{c12a7328-f81f-11d2-ba4b-00a0c93ec93b}" -or ($_.Type -eq "System" -and -not $_.DriveLetter)
    } | Select-Object -First 1
}

try {
    Clear-Host
    Log "============================================================" Cyan
    Log " CIFT BOOT — KURULUM SONRASI ONARIM VE RAHATLIK (v4)" Cyan
    Log "============================================================" Cyan

    $osAd = (Get-CimInstance Win32_OperatingSystem).Caption
    $sysDrv = $env:SystemDrive.TrimEnd(":")
    Log "Su anki sistem : $osAd ($sysDrv`:)" White

    # 1) Diger Windows kurulumlarini tara
    $digerWin = @()
    foreach ($v in (Get-Volume | Where-Object { $_.DriveLetter -and $_.FileSystem -eq "NTFS" -and $_.DriveType -eq "Fixed" })) {
        $h = [string]$v.DriveLetter
        if ($h -eq $sysDrv) { continue }
        $ntos = "${h}:\Windows\System32\ntoskrnl.exe"
        if (Test-Path -LiteralPath $ntos) {
            $ad = "Windows (surum okunamadi)"
            try { $ad = (Get-Item -LiteralPath $ntos).VersionInfo.FileDescription + " " + (Get-Item -LiteralPath $ntos).VersionInfo.ProductVersion } catch {}
            $digerWin += [pscustomobject]@{ Harf = $h; Bilgi = $ad }
            Log "Diger Windows bulundu: ${h}:  ($ad)" Green
        }
    }
    if ($digerWin.Count -eq 0) { Log "Bu PC'de baska bir Windows bolumu su an gorunmuyor." Gray }

    # 2) Mevcut BCD girisleri
    $bcdTam = (Invoke-NativeContinue { & bcdedit.exe /enum all 2>$null }) -join "`n"
    $osLoaderSayi = ([regex]::Matches($bcdTam, "osdevice\s+partition=")).Count
    $fwEnum = (Invoke-NativeContinue { & bcdedit.exe /enum "{fwbootmgr}" 2>$null }) -join "`n"
    if (-not $fwEnum -or $fwEnum -match "error|hata") { $fwEnum = (Invoke-NativeContinue { & bcdedit.exe /enum firmware 2>$null }) -join "`n" }
    $linuxVar = ($fwEnum -match "(?i)ubuntu|linux|grub|shim|fedora|debian|mint")
    Log "Windows Boot Manager OS girisi sayisi: $osLoaderSayi" Gray
    Log "UEFI NVRAM'de Linux/GRUB girisi: $linuxVar" Gray

    $efi = Get-EfiPartition
    $geciciHarf = $null
    $efiHarf = $null
    if ($efi) {
        if ($efi.DriveLetter) { $efiHarf = [string]$efi.DriveLetter }
        else {
            foreach ($t in @("S", "T", "U", "V", "W", "Z")) {
                if (-not (Get-Volume -DriveLetter $t -ErrorAction SilentlyContinue)) { $geciciHarf = $t; break }
            }
            if ($geciciHarf) {
                $efi | Add-PartitionAccessPath -AccessPath "${geciciHarf}:\" -ErrorAction Stop
                $efiHarf = $geciciHarf
            }
        }
        if ($efiHarf) {
            $efiKlasor = Get-ChildItem -LiteralPath "${efiHarf}:\EFI" -Directory -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name
            Log "EFI bolumu (${efiHarf}:) altindaki acilis klasorleri: $($efiKlasor -join ', ')" Gray
            if (-not $linuxVar -and ($efiKlasor -match "(?i)ubuntu|mint|grub|fedora|debian")) {
                Log "  [BULGU] EFI'de Linux dosyalari var ama UEFI menusunde gorunmuyor olabilir." Yellow
            }
        }
    }

    if ($SadeceRapor) {
        $r = Join-Path $yedekKok "Cift_Boot_Sonrasi_Rapor_$damga.txt"
        [System.IO.File]::WriteAllLines($r, $satirlar, (New-Object System.Text.UTF8Encoding($true)))
        Log "Rapor yazildi: $r" Green
        exit 0
    }

    if ($Senaryo -eq "Sor") {
        Log "`nHangi duzenlemeler uygulansin?" Cyan
        Log "  [1] Linux + Windows ikilisi (Saat UTC + Hizli Baslat kapali + 15 sn acilis menusu + eksik Windows girisi)" Gray
        Log "  [2] Win10 + Win11 ikilisi (15 sn acilis menusu + Hizli Baslat kapali + eksik Windows girisi; saat dokunulmaz)" Gray
        Log "  [3] Sadece eksik Windows acilis girisini ekle (bcdboot /addlast)" Gray
        Log "  [0] Vazgec" Gray
        $s = Read-Host "Secim"
        if ($s -eq "0" -or [string]::IsNullOrWhiteSpace($s)) { exit 0 }
        if ($s -eq "1") { $Senaryo = "Linux" }
        elseif ($s -eq "2") { $Senaryo = "SadeceWindows" }
        elseif ($s -eq "3") { $Senaryo = "SadeceBcd" }
    }

    # BCD yedek — degisiklik oncesi
    $bcdYedek = Join-Path $yedekKok "BCD_Onarim_Oncesi_$damga.bcd"
    & bcdedit.exe /export "$bcdYedek" | Out-Null
    Log "`nBCD yedeklendi: $bcdYedek" Green

    if ($Senaryo -in @("Linux", "SadeceWindows")) {
        # Hizli Baslat kapat
        Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power" -Name HiberbootEnabled -Value 0 -Type DWord
        Log "[OK] Hizli Baslat kapatildi (HiberbootEnabled=0)." Green

        # Acilis menusu her zaman gorunsun
        & bcdedit.exe /set "{bootmgr}" displaybootmenu yes | Out-Null
        & bcdedit.exe /timeout $MenuSaniye | Out-Null
        Log "[OK] Windows acilis menusu her baslangicta $MenuSaniye saniye gosterilecek." Green
    }

    if ($Senaryo -eq "Linux") {
        $tzPath = "HKLM:\SYSTEM\CurrentControlSet\Control\TimeZoneInformation"
        New-ItemProperty -Path $tzPath -Name "RealTimeIsUniversal" -Value 1 -PropertyType DWord -Force | Out-Null
        try {
            Set-Service -Name W32Time -StartupType Automatic -ErrorAction SilentlyContinue
            Start-Service -Name W32Time -ErrorAction SilentlyContinue
            & w32tm.exe /config /update | Out-Null
            & w32tm.exe /resync | Out-Null
        } catch {}
        Log "[OK] RealTimeIsUniversal=1 ayarlandi -> Linux <-> Windows arasinda saat artik 3 saat kaymayacak." Green
        Log "     NOT: Diger Windows kurulumuna da bir kez girip ayni secenegi uygula ki iki Windows da UTC okusun." Yellow
    }

    # Eksik Windows bolumunu BCD'ye ekle
    if ($digerWin.Count -gt 0) {
        foreach ($w in $digerWin) {
            if ($bcdTam -match ("partition=" + $w.Harf + ":")) {
                Log "[OK] $($w.Harf): zaten acilis menusunde kayitli." Green
                continue
            }
            if (-not $efiHarf) {
                Log "[UYARI] EFI bolumune harf atanamadi; $($w.Harf): otomatik eklenemedi." Yellow
                continue
            }
            $onay = "EVET"
            if ($Senaryo -ne "SadeceBcd") { $onay = Read-Host "$($w.Harf): acilis menusunde yok. 'Windows 10/11' olarak eklensin mi? (EVET/hayir)" }
            if ($onay -ceq "EVET" -or $onay -ieq "e") {
                & bcdboot.exe "$($w.Harf):\Windows" /s "${efiHarf}:" /f UEFI /addlast
                if ($LASTEXITCODE -eq 0) { Log "[OK] $($w.Harf): acilis menusune eklendi (mevcut girisler korunarak)." Green }
                else { Log "[HATA] bcdboot basarisiz oldu. BCD yedegi: $bcdYedek" Red }
            }
        }
    } elseif ($Senaryo -eq "SadeceBcd") {
        $elHarf = Read-Host "Acilis menusune eklenecek diger Windows'un harfi (ornek D). Su an gorunmuyorsa Once Disk Yonetimi'nden harf ver"
        if ($elHarf -match "^[A-Za-z]$" -and (Test-Path "$($elHarf.ToUpper()):\Windows\System32\ntoskrnl.exe") -and $efiHarf) {
            & bcdboot.exe "$($elHarf.ToUpper()):\Windows" /s "${efiHarf}:" /f UEFI /addlast
            Log "[OK] bcdboot calistirildi." Green
        }
    }

    if ($Senaryo -eq "Linux") {
        Log "`n--- LINUX ACILMAMASI / GRUB'DA WINDOWS GORUNMEMESI DURUMUNDA ---" Yellow
        if ($linuxVar) {
            Log "  * UEFI'de Linux girisi VAR. MSI BIOS'ta F11 veya Settings > Boot > 'UEFI Hard Disk Drive BBS Priorities'" White
            Log "    altindan 1. siraya 'ubuntu' secersen GRUB menusuyle acilir (oradan Windows da secilebilir)." White
        } else {
            Log "  * UEFI NVRAM'de Linux girisi gorunmuyor. Ventoy -> [10] Super Grub2 Disk ile Linux'u baslatip:" White
            Log "      sudo grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=ubuntu" Cyan
            Log "      echo 'GRUB_DISABLE_OS_PROBER=false' | sudo tee -a /etc/default/grub && sudo update-grub" Cyan
        }
    }

    $r = Join-Path $yedekKok "Cift_Boot_Sonrasi_Onarim_$damga.txt"
    [System.IO.File]::WriteAllLines($r, $satirlar, (New-Object System.Text.UTF8Encoding($true)))
    Log "`nTamamlandi. Rapor: $r" Green
    exit 0
} catch {
    Log "`n[HATA] $($_.Exception.Message)" Red
    exit 1
} finally {
    if ($geciciHarf) {
        try {
            Get-Partition -DriveLetter $geciciHarf -ErrorAction SilentlyContinue | Remove-PartitionAccessPath -AccessPath "${geciciHarf}:\" -ErrorAction SilentlyContinue
        } catch {}
    }
}
