$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$kok = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)

Write-Host "=== 1) Yedeklenen suruculer kuruluyor (00_Bu_PC_Yedek) ===" -ForegroundColor Cyan
$drv = Join-Path $kok "Suruculer\00_Bu_PC_Yedek"
if (Test-Path $drv) {
    & pnputil.exe /add-driver "$drv\*.inf" /subdirs /install
} else {
    Write-Host "Yedek surucu klasoru bulunamadi: $drv" -ForegroundColor Yellow
}

# 1B) Internet / Ethernet hala yoksa: 08_MSI_B550_Cevrimdisi_Suruculer (imzali .cat kontrollu)
$netHata = @(Get-PnpDevice -Class Net -ErrorAction SilentlyContinue | Where-Object { $_.Status -in @("Error", "Degraded", "Unknown") -and $_.FriendlyName -match "(?i)Ethernet|Realtek|PCIe|Controller" })
$ethVar = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -notmatch "(?i)Wi-Fi|Wireless|Bluetooth|Virtual|VPN|TAP" })
if ($netHata.Count -gt 0 -or $ethVar.Count -eq 0) {
    Write-Host "`n=== 1B) Ethernet surucusu eksik gorunuyor -> 08_MSI_B550_Cevrimdisi_Suruculer deneniyor ===" -ForegroundColor Yellow
    $lanBase = Join-Path $kok "Suruculer\08_MSI_B550_Cevrimdisi_Suruculer"
    $isW11 = ([Environment]::OSVersion.Version.Build -ge 22000)
    $lanDir = Join-Path $lanBase $(if ($isW11) { "LAN_Win11_RTL8111H" } else { "LAN_Win10_RTL8111H" })
    if (-not (Test-Path $lanDir)) {
        $alt = Join-Path $lanBase $(if ($isW11) { "LAN_Win10_RTL8111H" } else { "LAN_Win11_RTL8111H" })
        if (Test-Path $alt) { $lanDir = $alt }
    }
    if (Test-Path $lanDir) {
        $cats = @(Get-ChildItem -LiteralPath $lanDir -Filter "*.cat" -Recurse -File -ErrorAction SilentlyContinue)
        $catOk = ($cats.Count -eq 0) -or (@($cats | Where-Object { (Get-AuthenticodeSignature -LiteralPath $_.FullName).Status -eq "Valid" }).Count -gt 0)
        if ($catOk) {
            & pnputil.exe /add-driver "$lanDir\*.inf" /subdirs /install
            Write-Host "Realtek LAN INF taramasi tamamlandi." -ForegroundColor Green
        } else {
            Write-Host "[RED] Cevrimdisi LAN paketindeki .cat imzasi gecersiz — yuklenmedi!" -ForegroundColor Red
        }
    } else {
        Write-Host "Cevrimdisi LAN paketi henuz indirilmemis. ACIL PLAN: Android telefonu USB kablosuyla bagla -> USB Tethering (USB ile internet paylasimi) ac!" -ForegroundColor Cyan
    }
}

Write-Host "`n=== 2) 7-Zip, VC++ Runtime ve (varsa dogrulanmis) AMD B550 Chipset kuruluyor ===" -ForegroundColor Cyan
$kur = Join-Path $kok "Programlar\Kurulumlar"
$z7 = Join-Path $kur "7z2606-x64.exe"
if (Test-Path $z7) { Start-Process -FilePath $z7 -ArgumentList "/S" -Wait; Write-Host "7-Zip kuruldu." -ForegroundColor Green }
foreach ($vc in @("vc_redist.x64.exe", "vc_redist.x86.exe")) {
    $vp = Join-Path $kur $vc
    if (Test-Path $vp) { Start-Process -FilePath $vp -ArgumentList "/install", "/quiet", "/norestart" -Wait; Write-Host "$vc kuruldu." -ForegroundColor Green }
}
$chip = Join-Path $kok "Suruculer\08_MSI_B550_Cevrimdisi_Suruculer\AMD_Chipset_B550_8.11.26.148.exe"
if (Test-Path $chip) {
    $cpuN = [string](Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Name)
    $cs = Get-AuthenticodeSignature -LiteralPath $chip
    if ($cpuN -match "(?i)AMD|Ryzen" -and $cs.Status -eq "Valid" -and ([string]$cs.SignerCertificate.Subject) -match "Advanced Micro Devices") {
        Write-Host "AMD B550 Chipset (imzali) sessiz kuruluyor..." -ForegroundColor Cyan
        Start-Process -FilePath $chip -ArgumentList "-install" -Wait
        Write-Host "AMD Chipset kurulumu tamamlandi." -ForegroundColor Green
    } else {
        Write-Host "AMD Chipset atlandi (AMD islemci yok veya imza dogrulanamadi)." -ForegroundColor Yellow
    }
}

Write-Host "`n=== 3) Sistem Geri Yukleme aciliyor ve guvenli baslangic noktasi aliniyor ===" -ForegroundColor Cyan
try {
    Enable-ComputerRestore -Drive "C:\" -ErrorAction SilentlyContinue
    New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" -Name "SystemRestorePointCreationFrequency" -Value 0 -PropertyType DWORD -Force -ErrorAction SilentlyContinue | Out-Null
    Checkpoint-Computer -Description "USB_Format_Sonrasi_Temiz_Baslangic" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
    Write-Host "Geri yukleme noktasi olusturuldu." -ForegroundColor Green
} catch {
    Write-Host "Geri yukleme noktasi notu: $($_.Exception.Message)" -ForegroundColor Yellow
}
Write-Host "`nTamamlandi. Siradaki adimlar:" -ForegroundColor Cyan
Write-Host "  4_Kisisel_55_Program_Tek_Tik_Kurulum_YONETICI.bat -> AMD/NVIDIA suruculeri + kisisel programlar" -ForegroundColor White
Write-Host "  6_WinUtil_ve_Ince_Ayar_Merkezi_YONETICI.bat      -> geri alinabilir gizlilik/performans ayarlari" -ForegroundColor White
Write-Host "  PC'yi yeniden baslat!" -ForegroundColor Cyan
