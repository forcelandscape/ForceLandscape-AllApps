$ErrorActionPreference = "Continue"
Write-Host "=== GHOST SPECTRE SISTEM SAGLIK KONTROLU ===" -ForegroundColor Cyan

$spool = Get-Service -Name Spooler -ErrorAction SilentlyContinue
Write-Host ("Yazdirma Biriktiricisi (Yazici): {0} / Baslangic: {1}" -f $spool.Status, $spool.StartType) -ForegroundColor $(if ($spool.Status -eq 'Running') {'Green'} else {'Yellow'})

$wua = Get-Service -Name wuauserv -ErrorAction SilentlyContinue
Write-Host ("Windows Update (wuauserv): {0} / Baslangic: {1}" -f $wua.Status, $wua.StartType) -ForegroundColor Cyan

$def = Get-MpComputerStatus -ErrorAction SilentlyContinue
if ($def) {
    Write-Host ("Defender Gercek Zamanli Koruma: {0} | Tam Koruma: {1}" -f $def.RealTimeProtectionEnabled, $def.AntivirusEnabled) -ForegroundColor Cyan
} else {
    Write-Host "Defender kaldirilmis/devre disi (bazi Ghost Superlite surumlerinde kaldirilir)." -ForegroundColor Yellow
}

$uac = (Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" -Name EnableLUA -ErrorAction SilentlyContinue).EnableLUA
Write-Host "UAC (EnableLUA): $uac  (0 = kapali; Ghost Toolbox'tan 1 yapilip yeniden baslatilabilir)" -ForegroundColor Cyan

$fb = (Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power" -Name HiberbootEnabled -ErrorAction SilentlyContinue).HiberbootEnabled
Write-Host "Hizli Baslat (HiberbootEnabled): $fb  (Dual-boot yapacaksan 0 olmali)" -ForegroundColor Cyan

$bde = (& manage-bde.exe -status C: 2>$null) -join " "
if ($bde -match "Protection On|Koruma Acik|Koruma Açık") {
    Write-Host "[UYARI] BitLocker ACIK! Dual-boot veya BIOS guncellemesi oncesi Yedekler klasorundeki yedek betigini calistir!" -ForegroundColor Red
} else {
    Write-Host "BitLocker C:: Kapali / yok." -ForegroundColor Green
}

$sec = $null
try { $sec = (Confirm-SecureBootUEFI -ErrorAction Stop) } catch {}
Write-Host "Secure Boot: $sec" -ForegroundColor Cyan

Write-Host "`nGhost Toolbox ince ayari YAPMADAN ONCE geri yukleme noktasi aliniyor..." -ForegroundColor Cyan
try {
    Enable-ComputerRestore -Drive "C:\" -ErrorAction SilentlyContinue
    New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" -Name "SystemRestorePointCreationFrequency" -Value 0 -PropertyType DWORD -Force -ErrorAction SilentlyContinue | Out-Null
    Checkpoint-Computer -Description "Once_GhostToolbox_Ince_Ayarlari" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
    Write-Host "[OK] Geri yukleme noktasi alindi." -ForegroundColor Green
} catch {
    Write-Host "Geri yukleme noktasi alinamadi (Windows RE bileseni Ghost'ta kaldirilmis olabilir): $($_.Exception.Message)" -ForegroundColor Yellow
}
