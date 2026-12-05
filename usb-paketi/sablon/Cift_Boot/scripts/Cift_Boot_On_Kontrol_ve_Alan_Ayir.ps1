[CmdletBinding()]
param(
    [string]$DriveLetter = "",
    [ValidateSet("Linux", "Windows10", "Windows11", "Genel")]
    [string]$HedefSistem = "Linux",
    [int]$BosAlanGB = 0,
    [switch]$SadeceRapor,
    [switch]$HazirbekletmeyiKapat,
    [switch]$Onayliyorum
)
$ErrorActionPreference = "Stop"
function Invoke-NativeContinue([scriptblock]$Block) {
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try { . $Block } finally { $ErrorActionPreference = $prevEap }
}

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$ciftBootKok = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$yedekKok = Join-Path $ciftBootKok "Yedekler"
if (-not (Test-Path -LiteralPath $yedekKok)) { New-Item -ItemType Directory -Path $yedekKok -Force | Out-Null }
$damga = Get-Date -Format "yyyyMMdd_HHmmss"
$satirlar = New-Object System.Collections.Generic.List[string]
$blAskiyaSurucu = $null
$kucultmeYapildi = $false

function Log([string]$m, [string]$renk = "Gray") {
    Write-Host $m -ForegroundColor $renk
    $satirlar.Add(($m -replace "`e\[[0-9;]*m", ""))
}

function Get-FirmwareMode {
    try {
        $bci = (Get-CimInstance -Namespace root\wmi -ClassName MS_SystemInformation -ErrorAction Stop)
        # bcdedit winload yolu en guvenilir gosterge
    } catch {}
    $bcd = (Invoke-NativeContinue { & bcdedit.exe /enum "{current}" 2>$null }) -join "`n"
    if ($bcd -match "winload\.efi") { return "UEFI" }
    if ($bcd -match "winload\.exe") { return "Legacy (BIOS/MBR)" }
    if ($env:firmware_type -eq "UEFI") { return "UEFI" }
    return "Bilinmiyor"
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

try {
    Clear-Host
    Log "============================================================" Cyan
    Log " CIFT BOOT ON KONTROL VE GUVENLI ALAN AYIRMA (v4)" Cyan
    Log " KURAL: Hicbir bolum SILINMEZ veya FORMATLANMAZ. Sadece secilen" Cyan
    Log " NTFS bolumu kucultulur ve sonunda AYRILMAMIS alan birakilir." Cyan
    Log "============================================================" Cyan

    if (-not (Test-IsAdmin)) { throw "Yonetici yetkisi gerekli. Cift_Boot_Sihirbazi_YONETICI.bat uzerinden ac." }

    $fw = Get-FirmwareMode
    Log "`n[1/7] Acilis kipi: $fw" $(if ($fw -eq "UEFI") { "Green" } else { "Red" })

    $secureBoot = "Desteklenmiyor / Legacy"
    try { $secureBoot = [string](Confirm-SecureBootUEFI -ErrorAction Stop) } catch {}
    $tpmTxt = "Yok / Okunamadi"
    try {
        $tpm = Get-Tpm -ErrorAction Stop
        $spec = (Get-CimInstance -Namespace root\cimv2\security\microsofttpm -ClassName Win32_Tpm -ErrorAction SilentlyContinue).SpecVersion
        $tpmTxt = "Hazir=$($tpm.TpmReady) | Spec=$spec"
    } catch {}
    $hb = (Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power" -Name HiberbootEnabled -ErrorAction SilentlyContinue).HiberbootEnabled
    Log "      Secure Boot : $secureBoot" Gray
    Log "      TPM (fTPM)  : $tpmTxt" Gray
    Log "      Hizli Baslat (HiberbootEnabled): $hb  $(if ($hb -eq 1) { '(Cift boot oncesi kapatilacak)' })" Gray

    Log "`n[2/7] Dahili diskler ve bolumler:" Cyan
    $diskler = Get-Disk | Where-Object { $_.BusType -ne "USB" -and $_.OperationalStatus -eq "Online" } | Sort-Object Number
    foreach ($d in $diskler) {
        $tipUyar = if ($d.PartitionStyle -eq "MBR") { "  <-- MBR! Win11/Linux UEFI cift boot icin GPT gerekir" } else { "" }
        Log ("  Disk {0}: {1} | {2:N0} GB | {3}{4}" -f $d.Number, $d.FriendlyName, ($d.Size / 1GB), $d.PartitionStyle, $tipUyar) $(if ($d.PartitionStyle -eq "MBR") { "Yellow" } else { "Gray" })
        foreach ($p in (Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue | Sort-Object Offset)) {
            $v = $null
            if ($p.DriveLetter) { $v = Get-Volume -DriveLetter $p.DriveLetter -ErrorAction SilentlyContinue }
            $harf = if ($p.DriveLetter) { "$($p.DriveLetter):" } else { "   " }
            $bos = if ($v -and $v.SizeRemaining -ne $null) { "{0:N1} GB bos" -f ($v.SizeRemaining / 1GB) } else { "" }
            $etiket = if ($v) { $v.FileSystemLabel } else { $p.Type }
            $fs = if ($v) { $v.FileSystem } else { "" }
            Log ("     [{0}] Bolum {1} | {2,7:N1} GB | {3,-5} | {4,-18} | {5}" -f $harf, $p.PartitionNumber, ($p.Size / 1GB), $fs, $etiket, $bos) Gray
        }
    }

    # BitLocker durumu (tum NTFS bolumler)
    Log "`n[3/7] BitLocker durumu:" Cyan
    $blDurum = @{}
    foreach ($v in (Get-Volume | Where-Object { $_.DriveLetter -and $_.FileSystem -eq "NTFS" })) {
        $h = "$($v.DriveLetter):"
        $st = "Kapali / Okunamadi"
        $koruma = "Bilinmiyor"
        try {
            $bl = Get-BitLockerVolume -MountPoint $h -ErrorAction Stop
            $st = [string]$bl.VolumeStatus
            $koruma = [string]$bl.ProtectionStatus
            if ($bl.ProtectionStatus -eq "On") {
                $rp = $bl.KeyProtector | Where-Object { $_.KeyProtectorType -eq "RecoveryPassword" } | Select-Object -First 1
                if ($rp) {
                    $blYedek = Join-Path $yedekKok "BitLocker_Kurtarma_$($v.DriveLetter)_$damga.txt"
                    $icerik = "Surucu: $h`r`nTarih: $(Get-Date -Format 'yyyy-MM-dd HH:mm')`r`nKurtarma Kimligi: $($rp.KeyProtectorId)`r`nKurtarma Anahtari: $($rp.RecoveryPassword)`r`n`r`nBU DOSYAYI TELEFONUNA/BULUTA DA YEDEKLE! Disk degisikliginde sorulabilir.`r`n"
                    [System.IO.File]::WriteAllText($blYedek, $icerik, (New-Object System.Text.UTF8Encoding($true)))
                    Log "      $h BitLocker ACIK -> Kurtarma anahtari yedeklendi: $blYedek" Green
                }
            }
        } catch {
            $mb = (Invoke-NativeContinue { & manage-bde.exe -status $h 2>$null }) -join " "
            if ($mb -match "Protection On|Koruma Acik") { $koruma = "On"; $st = "Encrypted" }
        }
        $blDurum[$v.DriveLetter.ToString()] = @{ status = $st; protection = $koruma }
        Log ("      {0}  Durum={1}  Koruma={2}" -f $h, $st, $koruma) $(if ($koruma -eq "On") { "Yellow" } else { "Gray" })
    }

    # Kucultme kapasitesi tablosu
    Log "`n[4/7] Guvenli kucultme sinirlari (tasinamaz dosyalar dahil hesaplanir):" Cyan
    $adaylar = @()
    foreach ($v in (Get-Volume | Where-Object { $_.DriveLetter -and $_.FileSystem -eq "NTFS" -and $_.DriveType -eq "Fixed" })) {
        $h = [string]$v.DriveLetter
        try {
            $sz = Get-PartitionSupportedSize -DriveLetter $h -ErrorAction Stop
            $p = Get-Partition -DriveLetter $h
            $maxShrink = $sz.SizeMax - $sz.SizeMin
            $etiket = if ([string]::IsNullOrWhiteSpace($v.FileSystemLabel)) { "(Etiketsiz)" } else { $v.FileSystemLabel }
            Log ("      {0}: [{1}] Disk {2} | Toplam {3:N1} GB | Bos {4:N1} GB | Kucultulebilir MAKS {5:N1} GB" -f `
                "${h}:", $etiket, $p.DiskNumber, ($v.Size / 1GB), ($v.SizeRemaining / 1GB), ($maxShrink / 1GB)) Green
            $adaylar += [pscustomobject]@{
                Harf = $h; Vol = $v; Part = $p; SizeMax = $sz.SizeMax; SizeMin = $sz.SizeMin; MaxShrink = $maxShrink
            }
        } catch {
            Log ("      {0}: Kucultme siniri okunamadi ({1})" -f "${h}:", $_.Exception.Message) DarkYellow
        }
    }

    if ($SadeceRapor) {
        $raporYol = Join-Path $yedekKok "Cift_Boot_Sadece_Rapor_$damga.txt"
        [System.IO.File]::WriteAllLines($raporYol, $satirlar, (New-Object System.Text.UTF8Encoding($true)))
        Log "`n[OK] Sadece rapor modu: hicbir degisiklik yapilmadi. Rapor: $raporYol" Green
        exit 0
    }

    # Hedef sistemi sor
    if (-not $Onayliyorum -and -not $DriveLetter) {
        Log "`n[5/7] Ne icin alan aciyoruz?" Cyan
        Log "      [1] Linux (Linux Mint / Ubuntu yanina) — onerilen: 100 GB (en az 60 GB)" Gray
        Log "      [2] Ikinci Windows — Win10 + Win11 cift boot — onerilen: 150 GB (en az 100 GB)" Gray
        $hs = Read-Host "Secim (1/2)"
        if ($hs -eq "2") { $HedefSistem = "Windows11" } else { $HedefSistem = "Linux" }
    }

    if ($BosAlanGB -le 0) {
        $varsayilan = if ($HedefSistem -eq "Linux") { 100 } else { 150 }
        $girisGB = Read-Host "Ayrilacak AYRILMAMIS alan kac GB olsun? (Enter = $varsayilan GB)"
        if ([string]::IsNullOrWhiteSpace($girisGB)) { $BosAlanGB = $varsayilan }
        elseif (-not [int]::TryParse($girisGB, [ref]$BosAlanGB)) { throw "Gecersiz GB degeri: $girisGB" }
    }
    if ($BosAlanGB -lt 32) { throw "En az 32 GB ayrilmalidir ($BosAlanGB GB cok kucuk)." }
    if ($HedefSistem -ne "Linux" -and $BosAlanGB -lt 100) {
        Log "  [UYARI] 2. Windows + NVIDIA surucusu + programlar icin $BosAlanGB GB dar gelebilir; 150 GB onerilir." Yellow
    }

    if (-not $DriveLetter) {
        $secHarf = Read-Host "Hangi bolumden alan kesilsin? (ornek: C veya D — yalnizca harf)"
        if ([string]::IsNullOrWhiteSpace($secHarf)) { throw "Bolum secilmedi." }
        $DriveLetter = $secHarf
    }
    $h = $DriveLetter.Trim().TrimEnd(":", "\").ToUpper()
    if ($h -notmatch "^[A-Z]$") { throw "Gecersiz surucu harfi: $DriveLetter" }
    $sec = $adaylar | Where-Object { $_.Harf -eq $h } | Select-Object -First 1
    if (-not $sec) { throw "${h}: kucultulebilir NTFS bolumler arasinda yok." }

    $disk = Get-Disk -Number $sec.Part.DiskNumber
    if ($disk.PartitionStyle -ne "GPT") {
        Log "`n[DURDU] Disk $($disk.Number) MBR! Windows 11 ve modern Linux cift boot'u UEFI + GPT ister." Red
        Log "        Once BitLocker'i tamamen kapatip coz, sonra yonetici CMD'de dogrula:" Yellow
        Log "        mbr2gpt /validate /disk:$($disk.Number) /allowFullOS" Cyan
        Log "        Dogrulama basariliysa: mbr2gpt /convert /disk:$($disk.Number) /allowFullOS ve BIOS'u UEFI yap." Yellow
        throw "MBR diskte otomatik kucultme durduruldu (veri guvenligi)."
    }

    $shrinkBytes = [int64]$BosAlanGB * 1GB
    $minKalanBos = [int64]40GB
    if ($shrinkBytes -gt $sec.MaxShrink -and -not $HazirbekletmeyiKapat) {
        Log "`n[UYARI] ${h}: su an en fazla $([math]::Round($sec.MaxShrink/1GB,1)) GB kucultulebilir; sen $BosAlanGB GB istedin." Yellow
        Log "        En sik neden: hiberfil.sys (Hazirbekletme/Hizli Baslat dosyasi) diskin ortasinda tasinamaz durumdadir." Yellow
        $hbOnay = Read-Host "Hazirbekletmeyi (powercfg /h off) kapatip kucultme sinirini yeniden hesaplayayim mi? (Hizli Baslat da kapanir) [E/H]"
        if ($hbOnay -imatch "^(E|Y)$") {
            Invoke-NativeContinue { & powercfg.exe /h off | Out-Null }
            Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power" -Name HiberbootEnabled -Value 0 -Type DWord -ErrorAction SilentlyContinue
            $HazirbekletmeyiKapat = $true
            $hb = 0
            Start-Sleep -Seconds 2
            $szYeni = Get-PartitionSupportedSize -DriveLetter $h
            $sec.SizeMax = $szYeni.SizeMax; $sec.SizeMin = $szYeni.SizeMin; $sec.MaxShrink = $szYeni.SizeMax - $szYeni.SizeMin
            Log "      Yeni kucultme siniri: $([math]::Round($sec.MaxShrink/1GB,1)) GB" Green
        }
    }
    if ($shrinkBytes -gt $sec.MaxShrink) {
        Log "`n[DURDU] ${h}: en fazla $([math]::Round($sec.MaxShrink/1GB,1)) GB kucultulebilir; sen $BosAlanGB GB istedin." Red
        Log "        Neden: pagefile.sys / WinRE bolumu gibi diger tasinamaz dosyalar." Yellow
        Log "        Cozum: Daha kucuk bir GB gir VEYA Ventoy menusunden GParted Live ile kucult." Yellow
        throw "Istenen GB kucultme sinirini asiyor (veri guvenligi icin durduruldu)."
    }
    if (($sec.Vol.SizeRemaining - $shrinkBytes) -lt $minKalanBos) {
        throw "${h}: uzerinde kucultme sonrasi 40 GB'tan az bos alan kalacak. Mevcut Windows bogulmamali!"
    }

    # Online NTFS hata taramasi
    Log "`n[6/7] ${h}: NTFS cevrimici hata taramasi (chkdsk /scan)..." Cyan
    $chk = (Invoke-NativeContinue { & chkdsk.exe "${h}:" /scan 2>&1 }) -join "`n"
    if ($LASTEXITCODE -ne 0 -or $chk -match "corrupt|has detected problems|hata buldu|onarmani") {
        Log $chk Red
        throw "NTFS dosya sisteminde sorun var! Once 'chkdsk ${h}: /spotfix' calistirip yeniden baslat."
    }
    Log "      NTFS saglam." Green

    # Hizli Baslat kapat
    if ($hb -eq 1) {
        Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power" -Name HiberbootEnabled -Value 0 -Type DWord
        Log "      Hizli Baslat kapatildi (HiberbootEnabled=0) -> acilis menusu atlanmaz, NTFS kilitlenmez." Green
    }
    if ($HazirbekletmeyiKapat) {
        & powercfg.exe /h off | Out-Null
        Log "      Hazirbekletme kapatildi (hiberfil.sys kaldirildi -> kucultme siniri genisleyebilir)." Green
        $sz2 = Get-PartitionSupportedSize -DriveLetter $h
        $sec.SizeMax = $sz2.SizeMax; $sec.SizeMin = $sz2.SizeMin; $sec.MaxShrink = $sz2.SizeMax - $sz2.SizeMin
    }

    # BitLocker askiya alma
    $blBilgi = $blDurum[$h]
    if ($blBilgi -and ($blBilgi.protection -eq "On")) {
        if ($blBilgi.status -match "InProgress|Sifreleniyor|EncryptionInProgress") {
            throw "${h}: BitLocker sifrelemesi hala suruyor. Once %100 bitmesini bekle!"
        }
        Log "      BitLocker korumasi 2 yeniden baslatma icin askiya aliniyor (cozulme YAPILMAZ)..." Yellow
        try {
            Suspend-BitLocker -MountPoint "${h}:" -RebootCount 2 -ErrorAction Stop | Out-Null
        } catch {
            & manage-bde.exe -protectors -disable "${h}:" -RebootCount 2 | Out-Null
        }
        $blAskiyaSurucu = "${h}:"
    }

    # BCD yedek
    $bcdYedek = Join-Path $yedekKok "BCD_Kucultme_Oncesi_$damga.bcd"
    & bcdedit.exe /export "$bcdYedek" | Out-Null
    Log "      BCD yedeklendi: $bcdYedek" Green

    $yeniBoyut = $sec.SizeMax - $shrinkBytes
    Log "`n================ ISLEM PLANI ================" Cyan
    Log ("  Disk {0} ({1}, GPT) -> Bolum {2} ({3}:)" -f $disk.Number, $disk.FriendlyName, $sec.Part.PartitionNumber, $h) White
    Log ("  Mevcut boyut : {0:N1} GB" -f ($sec.SizeMax / 1GB)) White
    Log ("  Yeni boyut   : {0:N1} GB" -f ($yeniBoyut / 1GB)) White
    Log ("  AYRILMAMIS   : {0:N1} GB  ({1} icin — FORMATLANMAYACAK)" -f $BosAlanGB, $HedefSistem) Green
    Log "=============================================" Cyan

    if (-not $Onayliyorum) {
        $onay = Read-Host "Bu plani uygulamak icin buyuk harfle KUCULT yaz (iptal icin Enter)"
        if ($onay -cne "KUCULT") {
            if ($blAskiyaSurucu) {
                try { Resume-BitLocker -MountPoint $blAskiyaSurucu -ErrorAction SilentlyContinue | Out-Null; & manage-bde.exe -protectors -enable $blAskiyaSurucu 2>$null | Out-Null } catch {}
                Log "Iptal edildi; askiya alinan BitLocker korumasi geri acildi. Hicbir bolume dokunulmadi." Yellow
            } else { Log "Iptal edildi; hicbir bolume dokunulmadi." Yellow }
            exit 0
        }
    }

    Resize-Partition -DriveLetter $h -Size $yeniBoyut -ErrorAction Stop
    $kucultmeYapildi = $true
    Start-Sleep -Seconds 2
    $sonPart = Get-Partition -DriveLetter $h
    $gercekAlan = ($sec.SizeMax - $sonPart.Size) / 1GB
    Log ("`n[7/7] TAMAMLANDI! {0}: yeni boyut {1:N1} GB | Acilan ayrilmamis alan ~{2:N1} GB" -f "${h}:", ($sonPart.Size / 1GB), $gercekAlan) Green

    Log "`n--- KURULUM SIRASINDA NE YAPACAKSIN? ---" Yellow
    if ($HedefSistem -eq "Linux") {
        Log "  1. Ventoy menusunden [6] Linux Mint 22.3 sec." White
        Log "  2. Kurulumda 'Alongside / Yan yana kur' cikarsa secebilirsin; en temizi 'Something else / Baska bir sey (Manuel)':" White
        Log "     - Sadece 'Bos alan / Free space' satirina cift tikla -> '+' -> Ext4 -> Baglama noktasi: / (tum bos alan)." White
        Log "     - EFI System Partition'ina (FAT32, ~100-260 MB) FORMAT ATMA! Boot yukleyici bu diske kurulur." White
        Log "  3. NVIDIA ekran karti icin kurulumda 'ucuncu taraf yazilimlari kur' secenegini isaretleyebilirsin." White
        Log "  4. Linux acilinca Windows GRUB'da gorunmezse terminalde:" White
        Log "       echo 'GRUB_DISABLE_OS_PROBER=false' | sudo tee -a /etc/default/grub && sudo update-grub" Cyan
    } else {
        Log "  1. SIRA ONEMLI: Henuz hicbiri kurulu degilse ONCE Windows 10'u, SONRA Windows 11'i kur." White
        Log "     (Win11 zaten kuruluysa sorun yok; bu betik kurulum sonrasi Win10 girisini bcdboot ile ekleyebilir.)" White
        Log "  2. Ventoy'dan kuracagin Windows ISO'sunu ac -> Ozel (Gelismis) Kurulum." White
        Log "  3. Disk listesinde SADECE 'Ayrilmamis Alan' ($BosAlanGB GB) satirini sec -> Yeni/Format'a gerek yok, dogrudan Ileri!" White
        Log "  4. Mevcut Windows bolumune, EFI (Sistem) veya Kurtarma bolumune SİL / BICIMLENDIR YAPMA!" Red
        Log "  5. Kurulum bitince tekrar bu USB'deki Cift_Boot sihirbazindan [3] secenegini calistir." White
    }

    $raporYol = Join-Path $yedekKok "Cift_Boot_Alan_Ayirma_$damga.txt"
    [System.IO.File]::WriteAllLines($raporYol, $satirlar, (New-Object System.Text.UTF8Encoding($true)))
    Log "`nRapor kaydedildi: $raporYol" Green
    exit 0
} catch {
    Log "`n[HATA] $($_.Exception.Message)" Red
    if ($blAskiyaSurucu -and -not $kucultmeYapildi) {
        try { Resume-BitLocker -MountPoint $blAskiyaSurucu -ErrorAction SilentlyContinue | Out-Null; & manage-bde.exe -protectors -enable $blAskiyaSurucu 2>$null | Out-Null } catch {}
        Log "Islem tamamlanmadigi icin askiya alinan BitLocker korumasi geri acildi ($blAskiyaSurucu)." Yellow
    }
    try {
        $errYol = Join-Path $yedekKok "Cift_Boot_Hata_$damga.txt"
        [System.IO.File]::WriteAllLines($errYol, $satirlar, (New-Object System.Text.UTF8Encoding($true)))
    } catch {}
    exit 1
}
