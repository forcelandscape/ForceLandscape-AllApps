# Force Landscape - All Apps v2.24.0

## Düzeltilen Gerçek Hatalar (Xiaomi Pad 6 / MIUI 14 / Android 13 / SukiSU Ultra v3.2.0)

1. **`dumpsys platform_compat` okuma hatası (`landscape.sh` → `fl_compat_state_src`):**
   - Android 13 `packageOverrides={..., pkg=true, ...}` biçimi artık doğru okunur (eskiden yalnızca `ENABLED`/`DISABLED` aradığı için her şey `unknown` dönüyor, `verify` ve `ekrana-yay` doğrulamaları bozuluyordu).
2. **MIUI 14 `miui_embedding_window` canlı kural & doğrulama düzeltmesi (`landscape.sh`):**
   - `update-rule` çıktısındaki `No exist config ... Update ... successful` artık başarı sayılır.
   - `dump-rule` çok satırlı `FullRule for <pkg>:\n  <rule>` ve `No fixed-orientation rules` çıktıları doğru okunur.
   - Geri alma ve mailbox kapatmada MIUI 14'ün `clear-fixedOri` komutu kullanılır.
3. **`pkg_meta.txt` ve `appinfo` düzeltmesi (`landscape.sh` → `fl_pkg_meta_build`):**
   - Toybox `awk` köşeli parantez (`[com.pkg]`) regex hatası (`[][():]`) ve `printf: Argument list too long` (`ARG_MAX`) çökmesi düzeltildi; sürüm, hedef SDK, APK yolu ve boyut artık eksiksiz gelir.
4. **Dikey tam ekran yanlış tespiti (`landscape.sh` → `fl_embed_check`):**
   - Tablet dikey tutulduğunda tam ekran uygulamalar (`1800x2880`) artık yanlışlıkla `orta pencere` olarak raporlanmaz.
5. **SukiSU Ultra / KernelSU WebUI köprüsü (`webroot/index.html`):**
   - `ksu.exec` ve `ksu.spawn` çağrılarında `options` parametresi `null` yerine `"{}"` olarak geçirilir.
6. **İzleyici (`watch.sh`) ve shell uyumluluğu:**
   - Çift `watch.sh` süreci engellendi, MIUI `ignoreOrientationRequest` sıfırladığında otomatik geri açma koruması eklendi ve `landscape.sh` satır 1435'teki `bash -n` tırnak hatası giderildi.