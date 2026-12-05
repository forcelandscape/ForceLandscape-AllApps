Add-Type -AssemblyName System.Windows.Forms
$dlg = New-Object System.Windows.Forms.OpenFileDialog
$dlg.Title = "MD5 / SHA-256 dogrulanacak dosyayi sec (ISO, 7z, ZIP...)"
if ($dlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { exit 0 }
$p = $dlg.FileName
Write-Host "Dosya: $p" -ForegroundColor Cyan
$md5 = (Get-FileHash -LiteralPath $p -Algorithm MD5).Hash.ToLower()
$sha = (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLower()
Write-Host "MD5    : $md5" -ForegroundColor Green
Write-Host "SHA-256: $sha" -ForegroundColor Green
$beklenen = Read-Host "Karsilastirmak icin beklenen hash'i yapistir (bos birakirsan sadece raporlanir)"
if ($beklenen) {
    $b = $beklenen.Trim().ToLower()
    if ($b -eq $md5 -or $b -eq $sha) { Write-Host "[ESLESTI] Dosya dogrulandi!" -ForegroundColor Green }
    else { Write-Host "[ESLESMEDI] Dosya bozuk veya farkli surum!" -ForegroundColor Red }
}
