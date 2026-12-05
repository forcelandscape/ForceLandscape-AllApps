$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
function Invoke-NativeContinue([scriptblock]$Block) {
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try { . $Block } finally { $ErrorActionPreference = $prevEap }
}
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " LINUX / CIFT BOOT ONCESI: HIZLI BASLAT & BITLOCKER HAZIRLIK" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " Ne yapar?" -ForegroundColor Yellow
Write-Host "  1) Hizli Baslat (Fast Startup) kapatilir -> Linux, D:/E: NTFS disklerini"
Write-Host "     'salt okunur' baglamaz; GRUB/acilis menusu atlanmaz."
Write-Host "  2) Istege bagli: Hazirbekletme (hiberfil.sys) kapatilir -> C: kucultme siniri genisler"
Write-Host "     ve birkac GB disk alani geri kazanilir (Uyku modu etkilenmez!)."
Write-Host "  3) Istege bagli: C: BitLocker koruyuculari 2 yeniden baslatma icin askiya alinir"
Write-Host "     -> Linux kurarken / BIOS degisince 48 haneli kurtarma anahtari sormaz."
Write-Host "     (Sifreleme COZULMEZ; verilerin sifreli kalir, sadece koruyucu duraklar.)"
Write-Host ""

Write-Host "[1/3] Hizli Baslat kapatiliyor (HiberbootEnabled = 0)..." -ForegroundColor Cyan
Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power" -Name HiberbootEnabled -Value 0 -Type DWord
Write-Host "      [OK] Hizli Baslat kapatildi." -ForegroundColor Green

$hb = Read-Host "`n[2/3] Hazirbekletme (hiberfil.sys) de kapatilsin mi? (C: kuculteceksen onerilir) [E/H]"
if ($hb -imatch "^(E|Y)$") {
    Invoke-NativeContinue { & powercfg.exe /h off | Out-Null }
    Write-Host "      [OK] Hazirbekletme kapatildi, hiberfil.sys kaldirildi." -ForegroundColor Green
} else {
    Write-Host "      Hazirbekletmeye dokunulmadi (Hizli Baslat yine de kapali)." -ForegroundColor Gray
}

Write-Host "`n[3/3] C: BitLocker durumu kontrol ediliyor..." -ForegroundColor Cyan
$kontrol = $false
try {
    $blv = Get-BitLockerVolume -MountPoint "C:" -ErrorAction Stop
    if ($blv.ProtectionStatus -eq "On") {
        $kontrol = $true
        $bo = Read-Host "      C: BitLocker ACIK. 2 yeniden baslatma icin askiya alinsin mi? [E/H]"
        if ($bo -imatch "^(E|Y)$") {
            Suspend-BitLocker -MountPoint "C:" -RebootCount 2 -ErrorAction Stop
            Write-Host "      [OK] C: BitLocker 2 yeniden baslatma icin askiya alindi (sifre cozulmedi!)." -ForegroundColor Green
        }
    } else {
        Write-Host "      [OK] C: BitLocker korumasi su an ACIK degil; ek islem gerekmez." -ForegroundColor Green
    }
} catch {
    $st = (Invoke-NativeContinue { & manage-bde.exe -status C: 2>&1 }) -join " "
    if ($st -match "(?i)Protection On|Koruma A") {
        $bo = Read-Host "      C: BitLocker ACIK gorunuyor. 2 yeniden baslatma icin askiya alinsin mi? [E/H]"
        if ($bo -imatch "^(E|Y)$") {
            Invoke-NativeContinue { & manage-bde.exe -protectors -disable C: -RebootCount 2 | Out-Host }
            Write-Host "      [OK] manage-bde ile 2 yeniden baslatmalik askiya alma uygulandi." -ForegroundColor Green
        }
    } else {
        Write-Host "      [OK] BitLocker acik gorunmuyor veya bu surumde yok (Home/Ghost)." -ForegroundColor Green
    }
}
Write-Host "`nTamamlandi! Simdi Cift_Boot_Sihirbazi [1] ile guvenle alan ayirabilirsin." -ForegroundColor Green
