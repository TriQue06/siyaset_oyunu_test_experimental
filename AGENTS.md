# PGM: Republic · Yayın akışı

Oyunun adı **PGM: Republic**. Dosya adlarında `PGMRepublic`, klasörlerde `pgm_republic`, GitHub deposu şimdilik `TriQue06/siyaset_oyunu_test_experimental` (yeniden adlandırma ertelendi). Eski "Siyaset Oyunu" adı kullanılmaz.

Kullanıcı, tamamlanan her oyun değişikliğinden sonra sürüm artırılıp Windows EXE ve Linux (Fedora) build üretilerek mevcut siteye yayınlanmasını istiyor (0.0.400'den beri iki platform tek zip'te; APK üretilmez, sitede Android düğmesi yok); bu işlemler için tekrar onay istemeyin.

- `pgm_republic/project.godot` config/version, export_presets.cfg Windows file/product_version ve Android version/name/code değerlerini birlikte artırın.
- Godot 4.7.2 kullanılır. Windows'ta araç `C:\Users\baris\Desktop\Siyaset Oyunu Build\.godot` klasöründedir; Fedora'da `~/.local/bin/godot` (export şablonları `~/.local/share/godot/export_templates/4.7.2.stable`).
- İki export üretin: Windows için export-release `PGMRepublic` -> `PGMRepublic-<version>.exe`, Linux için export-release `Linux` -> `PGMRepublic-<version>.x86_64`. Android/APK export'u yapılmaz.
- Paketleri `build/release-<version>` içine üretin. İki export da başarıyla tamamlanmadan yayınlamayın.
- `python website/publish.py --build-dir build/release-<version>` iki build'i tek `PGMRepublic.zip` içine koyar (`Windows/PGMRepublic.exe`, `Linux-Fedora/PGMRepublic.x86_64` çalıştırma izniyle), GitHub'da `v<version>` Release'i olarak yükler, önceki Release'leri siler ve sürüm bilgisini builds/version.json ile website/public/version.json içine yazar. gh oturumu açık olmalı. Fedora'da çalıştırılınca Linux build'i masaüstüne de `PGMRepublic.x86_64` olarak koyar (eskisinin üstüne); kullanıcı her güncellemeden sonra bunu istiyor.
- Zip depoya commit'lenmez (100 MB sınırını aşar; indirme adresi `releases/latest/download/PGMRepublic.zip`). İlgili kaynakları ve builds/version.json'ı main dalına commit/push edin; site sürüm bilgisini bu daldan okur. `firebase deploy --only hosting` website/ içinde çalışır (Fedora'da `--project proje-siyaset-oyunu` ekleyin, .firebaserc yok); proje proje-siyaset-oyunu (Firebase proje kimliği değiştirilemez).
- Başarısız yayınları açıkça raporlayın; tamamlanmadan yayınlandı demeyin. Eşzamanlı oturumların ilgisiz değişikliklerini commit'e dahil etmeyin.
- Kullanıcının settings.cfg dosyasına dokunmayın. tools/smoke_test_party_politics.gd başka oturumda değiştirilebilir; kullanıcı istemedikçe düzenlemeyin.
