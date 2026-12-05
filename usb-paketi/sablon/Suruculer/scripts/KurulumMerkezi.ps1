# ============================================================================
#  KURULUM MERKEZI - Windows kurulum sonrasi tek pencere (GUI)
#  --------------------------------------------------------------------------
#  Winutil / UniGetUI / Win11Debloat mantigi: sol tarafta kategori, ortada
#  tik atilabilir program listesi, altta "SECILENLERI KUR" dugmesi.
#
#  Internet VAR  -> winget ile kurar (Microsoft'un resmi deposu, kimlikler
#                   winget-pkgs uzerinde dogrulandi)
#  Internet YOK  -> USB'deki hazir dosyalardan kurar (cevrimdisi.json)
#
#  Bu betik yalnizca ARAYUZDUR. Hicbir indirme adresini uydurmaz:
#  - programlar  : kurulum_katalogu.json  (winget kimligi dogrulanmis)
#  - suruculer   : suruculer.json          (254 kayit, 24 kategori)
#  - cevrimdisi  : cevrimdisi.json         (sabit URL + sha256)
#  - hazir araclar: hazir_araclar.json     (GitHub Releases API)
# ============================================================================
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Script:Kok = $PSScriptRoot
$Script:Usb = Split-Path -Parent (Split-Path -Parent $Script:Kok)
$Script:Secili = @{}
$Script:Durum = @{}
$Script:Kategori = $null
$Script:Liste = New-Object System.Collections.ArrayList

# ----------------------------------------------------------------- okuma
function Get-Json([string]$Ad) {
    $y = Join-Path $Script:Kok $Ad
    if (-not (Test-Path -LiteralPath $y)) { return $null }
    try { return Get-Content -LiteralPath $y -Raw -Encoding UTF8 | ConvertFrom-Json }
    catch { return $null }
}

$Script:Katalog = Get-Json 'kurulum_katalogu.json'
$Script:Suruculer = Get-Json 'suruculer.json'
$Script:Cevrimdisi = Get-Json 'cevrimdisi.json'
$Script:Hazir = Get-Json 'hazir_araclar.json'

function Get-Winget {
    $w = Get-Command winget.exe -ErrorAction SilentlyContinue
    if ($w) { return $w.Source }
    $p = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
    if (Test-Path -LiteralPath $p) { return $p }
    return $null
}

function Test-Internet {
    try {
        $r = Test-NetConnection -ComputerName 'www.microsoft.com' -Port 443 -InformationLevel Quiet -WarningAction SilentlyContinue
        return [bool]$r
    } catch { return $false }
}

# ----------------------------------------------------------------- veri
function Get-Kategoriler {
    $l = New-Object System.Collections.ArrayList
    [void]$l.Add('★ ONERILEN (cekirdek)')
    [void]$l.Add('TUM PROGRAMLAR')
    if ($Script:Katalog) {
        foreach ($k in ($Script:Katalog.programlar | Select-Object -ExpandProperty kategori -Unique | Sort-Object)) {
            [void]$l.Add($k)
        }
    }
    [void]$l.Add('--- SURUCULER (254) ---')
    [void]$l.Add('SURUCU: Kategoriler')
    [void]$l.Add('--- CEVRIMDISI (USB''de var) ---')
    [void]$l.Add('CEVRIMDISI DOSYALAR')
    [void]$l.Add('--- HAZIR ARACLAR (GitHub) ---')
    [void]$l.Add('HAZIR ARACLAR')
    [void]$l.Add('--- SISTEM ---')
    [void]$l.Add('ONARIM / BILGI')
    return $l
}

function Get-Ogeler([string]$Kat) {
    $out = New-Object System.Collections.ArrayList
    if ($Kat -like '*ONERILEN*' -and $Script:Katalog) {
        foreach ($p in $Script:Katalog.programlar) {
            if ($p.oncelik -eq 'cekirdek') { [void]$out.Add((New-Oge $p)) }
        }
        return $out
    }
    if ($Kat -eq 'TUM PROGRAMLAR' -and $Script:Katalog) {
        foreach ($p in $Script:Katalog.programlar) { [void]$out.Add((New-Oge $p)) }
        return $out
    }
    if ($Kat -eq 'SURUCU: Kategoriler' -and $Script:Suruculer) {
        foreach ($k in $Script:Suruculer.kategoriler) {
            $n = @($Script:Suruculer.suruculer | Where-Object { $_.kategori -eq $k.id }).Count
            $o = New-Oge $null
            $o.Ad = $k.ad
            $o.Aciklama = "{0} kayit" -f $n
            $o.Tur = 'surucu-kategori'
            $o.Id = 'KAT:' + $k.id
            [void]$out.Add($o)
        }
        return $out
    }
    if ($Kat -like 'SURUCU KAT:*' -and $Script:Suruculer) {
        $kid = $Kat.Substring(11)
        foreach ($r in $Script:Suruculer.suruculer) {
            if ($r.kategori -ne $kid) { continue }
            $o = New-Oge $null
            $o.Ad = $r.ad
            $o.Aciklama = "{0} | {1}" -f @($r.uretici, $r.yontem)
            $o.Tur = 'surucu'
            $o.Id = $r.id
            [void]$out.Add($o)
        }
        return $out
    }
    if ($Kat -eq 'CEVRIMDISI DOSYALAR' -and $Script:Cevrimdisi) {
        foreach ($c in $Script:Cevrimdisi.kayitlar) {
            if ($c.tur -eq 'yerel') { continue }
            $o = New-Oge $null
            $o.Ad = $c.ad
            $o.Aciklama = "{0} | {1} MB | {2}" -f @($c.tur, $c.boyut_mb, $c.grup)
            $o.Tur = 'cevrimdisi'
            $o.Id = $c.id
            [void]$out.Add($o)
        }
        return $out
    }
    if ($Kat -eq 'HAZIR ARACLAR' -and $Script:Hazir) {
        foreach ($a in $Script:Hazir.araclar) {
            $o = New-Oge $null
            $o.Ad = $a.proje + ' ' + $a.surum
            if ($a.windows) {
                $o.Aciklama = "{0}  [{1} MB]" -f @($a.ne_ise_yarar, $a.windows.boyut_mb)
                $o.Tur = 'hazir'
            } else {
                $o.Aciklama = $a.ne_ise_yarar + '  [surum yayinlamiyor: GitHub sayfasi acilir]'
                $o.Tur = 'hazir-sayfa'
            }
            $o.Id = $a.repo
            [void]$out.Add($o)
        }
        return $out
    }
    if ($Kat -eq 'ONARIM / BILGI') {
        $onarim = @(
            @('sfc-scannow', 'Sistem dosyasi bozukluklarini onar (SFC)', 'Yonetici gerekir; 5-15 dk'),
            @('dism-restorehealth', 'Windows imajini onar (DISM)', 'Yonetici gerekir; 10-30 dk'),
            @('chkdsk', 'Disk hatasi tara (yeniden baslatinca)', 'Yeniden baslatma ister'),
            @('wu-reset', 'Windows Update bilesenlerini sifirla', 'Guncelleme yapilamiyorsa'),
            @('net-reset', 'Ag yiginini sifirla (winsock + ipconfig)', 'Internet yoksa ilk deneme'),
            @('pnp-scan', 'Donanim degisikligi tara (surucu bulur)', 'Yeni takilan aygit icin'),
            @('cleanup', 'Disk temizligi (temp + Windows.old)', 'Yer acar'),
            @('size-report', 'Disk kullanim raporu (ne yer kapliyor)', 'Salt okunur')
        )
        foreach ($o in $onarim) {
            $x = New-Oge $null
            $x.Ad = $o[1]
            $x.Aciklama = $o[2]
            $x.Tur = 'onarim'
            $x.Id = $o[0]
            [void]$out.Add($x)
        }
        return $out
    }
    if ($Script:Katalog) {
        foreach ($p in $Script:Katalog.programlar) {
            if ($p.kategori -eq $Kat) { [void]$out.Add((New-Oge $p)) }
        }
    }
    return $out
}

function New-Oge($P) {
    $o = New-Object PSObject
    if ($null -ne $P) {
        $o | Add-Member NoteProperty Ad        $P.ad
        $o | Add-Member NoteProperty Aciklama  $P.aciklama
        $o | Add-Member NoteProperty Tur       'program'
        $o | Add-Member NoteProperty Id        $P.id
        $o | Add-Member NoteProperty Oncelik   $P.oncelik
    } else {
        $o | Add-Member NoteProperty Ad ''
        $o | Add-Member NoteProperty Aciklama ''
        $o | Add-Member NoteProperty Tur ''
        $o | Add-Member NoteProperty Id ''
        $o | Add-Member NoteProperty Oncelik ''
    }
    return $o
}

# ----------------------------------------------------------------- XAML
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="KURULUM MERKEZI - Tek pencere, hepsi burada"
        Height="820" Width="1280" WindowStartupLocation="CenterScreen"
        Background="#11151C" Foreground="#E8EEF7" FontFamily="Segoe UI">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Background" Value="#1E2733"/>
      <Setter Property="Foreground" Value="#E8EEF7"/>
      <Setter Property="BorderBrush" Value="#2F3D4F"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="12,7"/>
      <Setter Property="Margin" Value="0,0,8,0"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"
                                Margin="{TemplateBinding Padding}"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Setter Property="Background" Value="#2A3646"/>
          <Setter Property="BorderBrush" Value="#4F92FF"/>
        </Trigger>
        <Trigger Property="IsEnabled" Value="False">
          <Setter Property="Opacity" Value="0.45"/>
        </Trigger>
      </Style.Triggers>
    </Style>
    <Style x:Key="Birincil" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Background" Value="#1F6FEB"/>
      <Setter Property="BorderBrush" Value="#3B82F6"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Setter Property="Background" Value="#2F7FF5"/>
        </Trigger>
        <Trigger Property="IsEnabled" Value="False">
          <Setter Property="Opacity" Value="0.45"/>
        </Trigger>
      </Style.Triggers>
    </Style>
    <Style x:Key="Kategori" TargetType="ListBoxItem">
      <Setter Property="Foreground" Value="#C3D0E0"/>
      <Setter Property="Padding" Value="12,8"/>
      <Setter Property="Margin" Value="4,1"/>
      <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListBoxItem">
            <Border x:Name="B" Background="Transparent" CornerRadius="5" Padding="{TemplateBinding Padding}">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="B" Property="Background" Value="#1B2430"/>
              </Trigger>
              <Trigger Property="IsSelected" Value="True">
                <Setter TargetName="B" Property="Background" Value="#1F6FEB"/>
                <Setter Property="Foreground" Value="White"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#E8EEF7"/>
      <Setter Property="VerticalContentAlignment" Value="Center"/>
    </Style>
  </Window.Resources>

  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="170"/>
    </Grid.RowDefinitions>

    <!-- UST BAR -->
    <Border Grid.Row="0" Background="#0C1017" BorderBrush="#243040" BorderThickness="0,0,0,1" Padding="18,14">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <StackPanel Grid.Column="0">
          <TextBlock Text="KURULUM MERKEZI" FontSize="21" FontWeight="Bold" Foreground="#FFFFFF"/>
          <TextBlock x:Name="TxtAlt" Text="Windows kuruldu. Simdi ne kurmak istiyorsan tik at." FontSize="12" Foreground="#7E8FA6" Margin="0,3,0,0"/>
        </StackPanel>
        <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
          <Border Background="#16202B" CornerRadius="5" Padding="10,6" Margin="0,0,8,0">
            <StackPanel Orientation="Horizontal">
              <Ellipse x:Name="ElipsNet" Width="9" Height="9" Fill="#6B7280" VerticalAlignment="Center"/>
              <TextBlock x:Name="TxtNet" Text="kontrol ediliyor" FontSize="12" Margin="7,0,0,0" Foreground="#9FB0C6"/>
            </StackPanel>
          </Border>
          <Border Background="#16202B" CornerRadius="5" Padding="10,6">
            <TextBlock x:Name="TxtWinget" Text="winget?" FontSize="12" Foreground="#9FB0C6"/>
          </Border>
        </StackPanel>
      </Grid>
    </Border>

    <!-- ORTA: kategori + liste -->
    <Grid Grid.Row="1">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="270"/>
        <ColumnDefinition Width="*"/>
      </Grid.ColumnDefinitions>

      <Border Grid.Column="0" Background="#0F141B" BorderBrush="#243040" BorderThickness="0,0,1,0">
        <DockPanel>
          <TextBlock DockPanel.Dock="Top" Text="KATEGORI" FontSize="11" FontWeight="SemiBold"
                     Foreground="#6B7C93" Margin="16,14,0,8"/>
          <ListBox x:Name="ListeKategori" Background="Transparent" BorderThickness="0"
                   ItemContainerStyle="{StaticResource Kategori}"
                   ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
        </DockPanel>
      </Border>

      <DockPanel Grid.Column="1">
        <Border DockPanel.Dock="Top" Background="#0F141B" BorderBrush="#243040" BorderThickness="0,0,0,1" Padding="16,10">
          <Grid>
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <TextBox x:Name="TxtAra" Grid.Column="0" Background="#16202B" Foreground="#E8EEF7"
                     BorderBrush="#2F3D4F" BorderThickness="1" Padding="9,7" FontSize="13"
                     ToolTip="Ada gore ara"/>
            <Button x:Name="BtnTumunuSec" Grid.Column="1" Content="Tumunu sec" Margin="8,0,8,0"/>
            <Button x:Name="BtnTemizle" Grid.Column="2" Content="Secimi sil"/>
          </Grid>
        </Border>

        <ScrollViewer VerticalScrollBarVisibility="Auto" Padding="14,10">
          <StackPanel x:Name="PanelListe"/>
        </ScrollViewer>
      </DockPanel>
    </Grid>

    <!-- DUGMELER -->
    <Border Grid.Row="2" Background="#0C1017" BorderBrush="#243040" BorderThickness="0,1,0,0" Padding="16,12">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
          <TextBlock x:Name="TxtSecili" Text="0 secili" FontSize="13" Foreground="#9FB0C6" VerticalAlignment="Center" Margin="0,0,14,0"/>
          <CheckBox x:Name="ChkSessiz" Content="Sessiz kurulum (pencere yok)" IsChecked="True" Margin="0,0,16,0"/>
          <CheckBox x:Name="ChkGuncelle" Content="Kurulumdan sonra guncelle" IsChecked="True"/>
        </StackPanel>
        <StackPanel Grid.Column="1" Orientation="Horizontal">
          <Button x:Name="BtnRapor" Content="Rapor" Margin="0,0,8,0"/>
          <Button x:Name="BtnWinutil" Content="Winutil ac" Margin="0,0,8,0"/>
          <Button x:Name="BtnBaslat" Content="SECILENLERI KUR" Style="{StaticResource Birincil}" Padding="20,9" FontSize="14"/>
        </StackPanel>
      </Grid>
    </Border>

    <!-- ALT: gunluk -->
    <Border Grid.Row="3" Background="#080B10">
      <DockPanel>
        <TextBlock DockPanel.Dock="Top" Text="ISLEM GUNLUGU" FontSize="10" FontWeight="SemiBold"
                   Foreground="#5A6B80" Margin="16,8,0,4"/>
        <TextBox x:Name="TxtLog" Background="Transparent" Foreground="#8FA3BC" BorderThickness="0"
                 FontFamily="Consolas" FontSize="12" IsReadOnly="True" AcceptsReturn="True"
                 VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto"
                 TextWrapping="NoWrap" Padding="16,0,10,10"/>
      </DockPanel>
    </Border>
  </Grid>
</Window>
'@

$pencere = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ad = @{}
foreach ($n in $('TxtAlt', 'ElipsNet', 'TxtNet', 'TxtWinget', 'ListeKategori', 'TxtAra', 'BtnTumunuSec',
                 'BtnTemizle', 'PanelListe', 'TxtSecili', 'ChkSessiz', 'ChkGuncelle', 'BtnRapor',
                 'BtnWinutil', 'BtnBaslat', 'TxtLog')) {
    $ad[$n] = $pencere.FindName($n)
}

function Yaz([string]$M) {
    $ad['TxtLog'].AppendText(("{0}  {1}`r`n" -f (Get-Date -Format 'HH:mm:ss'), $M))
    $ad['TxtLog'].ScrollToEnd()
}

function Guncelle-Secili {
    $ad['TxtSecili'].Text = ("{0} secili" -f $Script:Secili.Count)
    $ad['BtnBaslat'].IsEnabled = ($Script:Secili.Count -gt 0)
}

# ----------------------------------------------------------------- liste ciz
function Ciz([string]$Kat) {
    $Script:Kategori = $Kat
    $ad['PanelListe'].Children.Clear()
    $ogeler = Get-Ogeler $Kat
    $Script:Liste = $ogeler
    $ara = $ad['TxtAra'].Text.Trim()
    foreach ($o in $ogeler) {
        if ($ara -and $o.Ad -notlike "*$ara*" -and $o.Aciklama -notlike "*$ara*") { continue }

        $kenar = New-Object System.Windows.Controls.Border
        $kenar.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#141B24')
        $kenar.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#212D3C')
        $kenar.BorderThickness = '1'
        $kenar.CornerRadius = '6'
        $kenar.Padding = '10,8'
        $kenar.Margin = '0,0,0,6'

        $izgara = New-Object System.Windows.Controls.Grid
        $c1 = New-Object System.Windows.Controls.ColumnDefinition
        $c1.Width = 'Auto'
        $c2 = New-Object System.Windows.Controls.ColumnDefinition
        $c2.Width = '*'
        $c3 = New-Object System.Windows.Controls.ColumnDefinition
        $c3.Width = 'Auto'
        [void]$izgara.ColumnDefinitions.Add($c1)
        [void]$izgara.ColumnDefinitions.Add($c2)
        [void]$izgara.ColumnDefinitions.Add($c3)

        $onay = New-Object System.Windows.Controls.CheckBox
        $onay.VerticalAlignment = 'Center'
        $onay.ToolTip = $o.Id
        if ($Script:Secili.ContainsKey($o.Id)) { $onay.IsChecked = $true }
        $onay.Tag = $o.Id
        $onay.Add_Click({
            param($s, $e)
            $k = [string]$s.Tag
            if ($s.IsChecked) { $Script:Secili[$k] = $true } else { $Script:Secili.Remove($k) }
            Guncelle-Secili
        })
        [System.Windows.Controls.Grid]::SetColumn($onay, 0)
        [void]$izgara.Children.Add($onay)

        $yigin = New-Object System.Windows.Controls.StackPanel
        $yigin.Margin = '10,0,10,0'
        $bAd = New-Object System.Windows.Controls.TextBlock
        $bAd.Text = $o.Ad
        $bAd.FontSize = '13.5'
        $bAd.FontWeight = 'SemiBold'
        $bAd.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#E8EEF7')
        $bAlt = New-Object System.Windows.Controls.TextBlock
        $bAlt.Text = $o.Aciklama
        $bAlt.FontSize = '11.5'
        $bAlt.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#8296AE')
        $bAlt.TextWrapping = 'Wrap'
        $bAlt.Margin = '0,2,0,0'
        [void]$yigin.Children.Add($bAd)
        [void]$yigin.Children.Add($bAlt)
        [System.Windows.Controls.Grid]::SetColumn($yigin, 1)
        [void]$izgara.Children.Add($yigin)

        $calistir = New-Object System.Windows.Controls.Button
        $calistir.Content = 'Ac'
        $calistir.FontSize = '11'
        $calistir.Padding = '9,3'
        $calistir.Margin = '0'
        $calistir.ToolTip = 'Bunu hemen ac / kur (sadece bu oge)'
        $calistir.Tag = $o.Id
        $calistir.Add_Click({
            param($s, $e)
            $k = [string]$s.Tag
            $oge = $Script:Liste | Where-Object { $_.Id -k $k } | Select-Object -First 1
            if (-not $oge) { return }
            switch ($oge.Tur) {
                'program'    { [void](Kur-Program $k) }
                'cevrimdisi' { [void](Kur-Cevrimdisi $k) }
                'hazir'      { [void](Ac-Hazir $k) }
                'hazir-sayfa' {
                    $a = $Script:Hazir.araclar | Where-Object { $_.repo -k $k } | Select-Object -First 1
                    if ($a -and $a.url_sayfa) { Start-Process $a.url_sayfa }
                }
                'surucu'     { [void](Ac-Surucu $k) }
                'onarim'     { Kur-Onarim $k }
                'surucu-kategori' {
                    Ciz ('SURUCU KAT:' + $k.Substring(4))
                }
            }
        })

        if ($o.Tur -eq 'program' -and $o.Oncelik) {
            $etiket = New-Object System.Windows.Controls.Border
            $renk = switch ($o.Oncelik) {
                'cekirdek' { '#14532D' }
                'yaygin'   { '#1E3A5F' }
                default    { '#2A2A35' }
            }
            $etiket.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($renk)
            $etiket.CornerRadius = '4'
            $etiket.Padding = '7,3'
            $etiket.VerticalAlignment = 'Center'
            $etiketTxt = New-Object System.Windows.Controls.TextBlock
            $etiketTxt.Text = $o.Oncelik
            $etiketTxt.FontSize = '10'
            $etiketTxt.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#9FD5B5')
            [void]$etiket.Child = $etiketTxt
            [System.Windows.Controls.Grid]::SetColumn($etiket, 2)
            [void]$izgara.Children.Add($etiket)
            $c4 = New-Object System.Windows.Controls.ColumnDefinition
            $c4.Width = 'Auto'
            [void]$izgara.ColumnDefinitions.Add($c4)
            [System.Windows.Controls.Grid]::SetColumn($calistir, 3)
            [void]$izgara.Children.Add($calistir)
        } else {
            $c4 = New-Object System.Windows.Controls.ColumnDefinition
            $c4.Width = 'Auto'
            [void]$izgara.ColumnDefinitions.Add($c4)
            [System.Windows.Controls.Grid]::SetColumn($calistir, 3)
            [void]$izgara.Children.Add($calistir)
        }

        $kenar.Child = $izgara
        [void]$ad['PanelListe'].Children.Add($kenar)
    }
    if ($ad['PanelListe'].Children.Count -eq 0) {
        $bos = New-Object System.Windows.Controls.TextBlock
        $bos.Text = 'Bu kategoride (veya aramada) kayit yok.'
        $bos.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#6B7C93')
        $bos.Margin = '6,10,0,0'
        [void]$ad['PanelListe'].Children.Add($bos)
    }
}

# ----------------------------------------------------------------- kur
function Kur-Program([string]$Id) {
    $w = Get-Winget
    if (-not $w) { Yaz "[ATLA] winget yok: $Id"; return $false }
    $arg = @('install', '--id', $Id, '--exact', '--accept-package-agreements', '--accept-source-agreements')
    if ($ad['ChkSessiz'].IsChecked) { $arg += '--silent' }
    if ($ad['ChkGuncelle'].IsChecked) { $arg += '--force' }
    Yaz ("[KUR] {0}" -f $Id)
    try {
        $p = Start-Process -FilePath $w -ArgumentList $arg -Wait -PassThru -NoNewWindow
        if ($p.ExitCode -eq 0) { Yaz ("  [OK] {0}" -f $Id); return $true }
        Yaz ("  [HATA {0}] {1}" -f $p.ExitCode, $Id)
        return $false
    } catch { Yaz ("  [ISTISNA] {0}: {1}" -f $Id, $_.Exception.Message); return $false }
}

function Kur-Cevrimdisi([string]$Id) {
    if (-not $Script:Cevrimdisi) { return $false }
    $c = $Script:Cevrimdisi.kayitlar | Where-Object { $_.id -eq $Id } | Select-Object -First 1
    if (-not $c) { return $false }
    $hedef = Join-Path $Script:Usb ('Suruculer\_Cevrimdisi\' + $c.dosya)
    if (Test-Path -LiteralPath $hedef) {
        Yaz ("[AC] USB'de var: {0}" -f $c.dosya)
        Start-Process -FilePath $hedef
        return $true
    }
    if ($c.tur -eq 'sayfa') {
        Yaz ("[SAYFA] {0} -> elle indirilecek sayfa aciliyor" -f $c.ad)
        Start-Process $c.url
        return $true
    }
    Yaz ("[EKSIK] {0} USB'de yok. Cevrimdisi Indirici ile cek." -f $c.dosya)
    return $false
}

function Ac-Surucu([string]$Id) {
    if (-not $Script:Suruculer) { return $false }
    $r = $Script:Suruculer.suruculer | Where-Object { $_.id -eq $Id } | Select-Object -First 1
    if (-not $r) { return $false }
    if (-not $r.url) { Yaz ("[SURUCU] {0}: kayitli adres yok (elle arastir)" -f $r.ad); return $false }
    Yaz ("[SURUCU] {0} ({1}) -> {2}" -f $r.ad, $r.yontem, $r.url)
    Start-Process $r.url
    return $true
}

function Ac-Hazir([string]$Repo) {
    if (-not $Script:Hazir) { return $false }
    $a = $Script:Hazir.araclar | Where-Object { $_.repo -eq $Repo } | Select-Object -First 1
    if (-not $a -or -not $a.windows) { return $false }
    # winutil gibi .ps1 araclar: indir ve calistir (yalnizca resmi GitHub adresi)
    if ($a.windows.ad -like '*.ps1') {
        $yerel = Join-Path $env:TEMP $a.windows.ad
        Yaz ("[CEK] {0} {1}" -f $a.proje, $a.surum)
        try {
            Invoke-WebRequest -Uri $a.windows.url -OutFile $yerel -UseBasicParsing
            if ($a.windows.sha256) {
                $h = (Get-FileHash -LiteralPath $yerel -Algorithm SHA256).Hash.ToLower()
                if ($h -ne $a.windows.sha256.ToLower()) {
                    Yaz "  [RED] sha256 uyusmadi! Calistirilmiyor."
                    Remove-Item -LiteralPath $yerel -Force -ErrorAction SilentlyContinue
                    return $false
                }
                Yaz "  [OK] sha256 dogru"
            }
            Start-Process powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $yerel)
            return $true
        } catch { Yaz ("  [HATA] {0}" -f $_.Exception.Message); return $false }
    }
    Yaz ("[SAYFA] {0} surum {1} -> GitHub sayfasi" -f $a.proje, $a.surum)
    Start-Process $a.url_sayfa
    return $true
}

function Kur-Onarim([string]$Id) {
    $yonetici = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
    switch ($Id) {
        'sfc-scannow' {
            if (-not $yonetici) { Yaz '[HATA] SFC icin yonetici gerekir. Programi yonetici olarak ac.'; return }
            Yaz '[CALIS] sfc /scannow'
            Start-Process cmd.exe -ArgumentList '/c', 'sfc /scannow & pause' -Verb RunAs
        }
        'dism-restorehealth' {
            if (-not $yonetici) { Yaz '[HATA] DISM icin yonetici gerekir.'; return }
            Yaz '[CALIS] DISM /Online /Cleanup-Image /RestoreHealth'
            Start-Process cmd.exe -ArgumentList '/c', 'DISM /Online /Cleanup-Image /RestoreHealth & pause' -Verb RunAs
        }
        'chkdsk' {
            Yaz '[CALIS] chkdsk C: /scan (on tarama, yeniden baslatma istemez)'
            Start-Process cmd.exe -ArgumentList '/c', 'chkdsk C: /scan & pause' -Verb RunAs
        }
        'wu-reset' {
            Yaz '[CALIS] Windows Update bilesenlerini sifirla'
            $b = @(
                'net stop wuauserv', 'net stop bits', 'net stop cryptsvc',
                'ren %systemroot%\SoftwareDistribution SoftwareDistribution.old',
                'ren %systemroot%\System32\catroot2 catroot2.old',
                'net start cryptsvc', 'net start bits', 'net start wuauserv'
            ) -join ' & '
            Start-Process cmd.exe -ArgumentList '/c', ($b + ' & pause') -Verb RunAs
        }
        'net-reset' {
            Yaz '[CALIS] Ag yiginini sifirla'
            Start-Process cmd.exe -ArgumentList '/c', 'netsh winsock reset & netsh int ip reset & ipconfig /flushdns & pause' -Verb RunAs
        }
        'pnp-scan' {
            Yaz '[CALIS] pnputil /scan-devices'
            & pnputil.exe /scan-devices 2>&1 | ForEach-Object { Yaz ("  " + $_) }
        }
        'cleanup' {
            Yaz '[CALIS] Disk temizligi'
            Start-Process cleanmgr.exe -ArgumentList '/d C:' -Verb RunAs
        }
        'size-report' {
            Yaz '[RAPOR] En buyuk 20 klasor (C:)'
            Get-ChildItem 'C:\' -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object {
                $b = (Get-ChildItem $_.FullName -Recurse -File -Force -ErrorAction SilentlyContinue |
                      Measure-Object -Property Length -Sum).Sum
                [pscustomobject]@{ Yol = $_.FullName; GB = [math]::Round($b / 1GB, 2) }
            } | Sort-Object GB -Descending | Select-Object -First 20 | ForEach-Object {
                Yaz ("  {0,8} GB  {1}" -f $_.GB, $_.Yol)
            }
        }
        default { Yaz ("[BILINMEYEN] {0}" -f $Id) }
    }
}

# ----------------------------------------------------------------- olaylar
$Script:Kategoriler = Get-Kategoriler
$ad['ListeKategori'].ItemsSource = $Script:Kategoriler
$ad['ListeKategori'].SelectedIndex = 0

$ad['ListeKategori'].Add_SelectionChanged({
    if ($null -ne $ad['ListeKategori'].SelectedItem) {
        Ciz ([string]$ad['ListeKategori'].SelectedItem)
    }
})

$ad['TxtAra'].Add_TextChanged({ if ($Script:Kategori) { Ciz $Script:Kategori } })

$ad['BtnTumunuSec'].Add_Click({
    foreach ($o in $Script:Liste) { if ($o.Id) { $Script:Secili[$o.Id] = $true } }
    Ciz $Script:Kategori
    Guncelle-Secili
    Yaz ("[SEC] {0} oge isaretlendi ({1})" -f @($Script:Liste).Count, $Script:Kategori)
})

$ad['BtnTemizle'].Add_Click({
    $Script:Secili.Clear()
    Ciz $Script:Kategori
    Guncelle-Secili
    Yaz '[SEC] Secim temizlendi'
})

$ad['BtnRapor'].Add_Click({
    Yaz '--- KATALOG RAPORU ---'
    if ($Script:Katalog) {
        Yaz ("  Program  : {0} dogrulanmis winget kimligi" -f @($Script:Katalog.programlar).Count)
        Yaz ("  Yok      : {0}" -f @($Script:Katalog.yoklar).Count)
    }
    if ($Script:Suruculer) { Yaz ("  Surucu   : {0} kategori / {1} kayit" -f @($Script:Suruculer.kategoriler).Count, @($Script:Suruculer.suruculer).Count) }
    if ($Script:Cevrimdisi) { Yaz ("  Cevrimdisi: {0} dosya / {1} GB" -f @($Script:Cevrimdisi.kayitlar).Count, $Script:Cevrimdisi.istatistik.toplam_mb / 1024) }
    if ($Script:Hazir) { Yaz ("  Hazir arac: {0} proje" -f @($Script:Hazir.araclar).Count) }
    Yaz ("  USB      : {0}" -f $Script:Usb)
})

$ad['BtnWinutil'].Add_Click({ [void](Ac-Hazir 'ChrisTitusTech/winutil') })

$ad['BtnBaslat'].Add_Click({
    $ad['BtnBaslat'].IsEnabled = $false
    $secilen = @($Script:Secili.Keys)
    Yaz ("=== BASLA: {0} oge ===" -f $secilen.Count)
    $basari = 0
    $hata = 0
    foreach ($id in $secilen) {
        $oge = $Script:Liste | Where-Object { $_.Id -eq $id } | Select-Object -First 1
        $tur = if ($oge) { $oge.Tur } else { 'program' }
        $ok = $false
        switch ($tur) {
            'program'    { $ok = Kur-Program $id }
            'cevrimdisi' { $ok = Kur-Cevrimdisi $id }
            'hazir'      { $ok = Ac-Hazir $id }
            'hazir-sayfa' {
                $a = $Script:Hazir.araclar | Where-Object { $_.repo -eq $id } | Select-Object -First 1
                if ($a -and $a.url_sayfa) { Start-Process $a.url_sayfa; $ok = $true }
            }
            'surucu'     { $ok = Ac-Surucu $id }
            'surucu-kategori' {
                $k = $id.Substring(4)
                $ad['ListeKategori'].SelectedItem = $null
                Ciz ('SURUCU KAT:' + $k)
                $ok = $true
            }
            'onarim'     { Kur-Onarim $id; $ok = $true }
            default      { $ok = Kur-Program $id }
        }
        if ($ok) { $basari++ } else { $hata++ }
    }
    $ad['BtnBaslat'].IsEnabled = $true
    Yaz ("=== BITTI: {0} basarili, {1} sorunlu ===" -f $basari, $hata)
    Yaz 'Not: kategoriler arasi secimler korunur; islem bittikten sonra secim silinmedi.'
})

# ----------------------------------------------------------------- acilis
$pencere.Add_Loaded({
    Yaz 'KURULUM MERKEZI v7.0 hazir.'
    $w = Get-Winget
    if ($w) { $ad['TxtWinget'].Text = 'winget hazir' } else { $ad['TxtWinget'].Text = 'winget YOK' }
    $net = Test-Internet
    if ($net) {
        $ad['ElipsNet'].Fill = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#22C55E')
        $ad['TxtNet'].Text = 'internet var - winget ile kurar'
    } else {
        $ad['ElipsNet'].Fill = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#F59E0B')
        $ad['TxtNet'].Text = 'internet yok - USB cevrimdisi'
    }
    if (-not $w) {
        Yaz '[UYARI] winget bulunamadi. App Installer eksikse: Microsoft Store > App Installer'
        Yaz '        veya USB icindeki hazir araclar > UniGetUI ile kurulum yapilabilir.'
    }
    if (-not $Script:Katalog) { Yaz '[UYARI] kurulum_katalogu.json okunamadi.' }
    if (-not $Script:Suruculer) { Yaz '[UYARI] suruculer.json okunamadi.' }
    Guncelle-Secili
    if ($Script:Kategori) { Ciz $Script:Kategori }
})

[void]$pencere.ShowDialog()
