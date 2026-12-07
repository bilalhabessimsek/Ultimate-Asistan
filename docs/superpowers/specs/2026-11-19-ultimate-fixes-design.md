# ULTİMATE + ultimate_mobile — düzeltme ve çalma listesi davranışı tasarımı

Tarih: 2026-11-19
Kapsam: `ULTİMATE` (Tauri/React/TS) ve `ultimate_mobile` (Flutter/Dart), iki cihazlı kişisel kullanım.
Bu doküman tek yerde tutuluyor; masaüstü dosyaları mutlak yollarla belirtiliyor.

## Niyet

Telefondaki iki çalma listesi davranışı istenen şekle getirilecek:

1. Başka bir uygulamanın çalma listesine dokununca liste **kendi listelerime kaydedilebilecek** (bugün sadece çalma sırasına ekleme var).
2. Bir şarkıya dokununca şarkı **kuyruğun ilk sırasına geçip çalacak** (bugün karışık çalma kapalıyken olduğu yerde çalıyor).

Ayrıca önceki denetimde bulunan tüm hatalar kök nedenlerinden düzeltilecek. Amaç veri kaybı ve hesaplar arası sızmayı kapatmak, telefonun arka plan/ bildirim akışını güvenilir kılmak.

## Hedefler

- Silinen not, takvim olayı, favori/çalma listesi değişikliği kalıcı ve senkron olsun.
- CV ve proxy bilgileri hesaba göre ayrılsın, düz metin saklanmasın.
- Android'de bildirim kontrolleri, arka plan çalma ve pil optimizasyonu sorunsuz çalışsın.
- İki yeni liste davranışı yukarıdaki gibi olsun.

## Hedef dışı / istenmeyen

- Çok kullanıcılı/sunucu ölçeği, yeni mimari, yeni veritabanı tablosu, yeni bağımlılık yığını (istisnalar: `audio_session`, `flutter_secure_storage`).
- Kullanıcı çalma listesinin **kalıcı sırasını** değiştirmek — "başa geçme" yalnızca o anki kuyruk içinde.
- Cihaz listelerini açılışta otomatik kopyalamak.

## Kısıtlar

- Yük varsayımı: tek kullanıcı, PC + telefon; `schema.sql` yorumu kişisel kullanım diyor.
- Telefonda kurulu APK 26.10.2026, kaynak kod 17.11.2026 — düzeltmeler görünmez, yeniden derle+kur gerekir.
- Telefon: SM-A556E / Android 17 (SDK 37), SM-A556E, release build (`run-as` kapalı). Flutter SDK `C:\flutter\bin\flutter.bat`, PATH'te değil.
- `flutter analyze` temiz; 9 test dosyası var ama widget/lifecycle akışlarını kapsamıyor.
- `ULTİMATE` için test script'i yok.
- Kaynakta gizli anahtar sızıntısı yok; mobildeki `sb_publishable_...` anahtarı tasarım gereği herkese açık, gerçek kontrol RLS.

## Seçilen yaklaşımlar (kullanıcı A/A'yı onayladı)

### Çalma listesi davranışı

**1. Şarkıya dokununca başa geçme — A:** `PlayerController` içine tek `promoteAndPlay(int i)` eklenir. Şarkı kuyrukta 0. indekse taşınır (mevcut `reorder` mantığı), sonra `playAt(0)` çağrılır. Kuyruk ekranındaki *Şimdi Çal* (`player_screen.dart:974-979`) ve liste detayındaki şarkı dokunuşu (`playlist_detail_screen.dart:460-468`) bu metodu kullanır. Kayıtlı liste sırası değişmez. Shuffle açıkken kuyruk zaten `setQueue` içinde başa alınıyor (`player_controller.dart:565-571`); yeni metod bu durumu bozmamalı, gerekirse shuffle aktifken `_savedOrder` da güncellenir.

Reddedilen: `setQueue`'a `promoteStart` parametresi eklemek (imza büyüyor, yanlış kullanım riski); kalıcı liste sıralaması (senkron çakışması).

**2. Cihaz listesini kaydetme — A:** `_DevicePlaylistSheet` içine *"Listelerime Kaydet"* butonu eklenir. `MusicLibrary.trackIdOf()` ile şarkılar `trackId`'ye çevrilir, `PlaylistStore.create('Cihaz – <ad>')` + `addAll()` çağrılır. Aynı isim varsa üzerine yazılmaz, kullanıcıya "zaten var" denir.

Reddedilen: uzun basma menüsü (keşfedilmesi zor); otomatik kopyalama (istenmeyen veri kopyası).

### Hata düzeltmeleri

Kök neden yaklaşımı seçildi: belirtiyi bastırmak yerine shared kodu bir kez düzeltmek. Aşağıdaki her madde bir kök nedene karşılık gelir.

## Tasarım — uygulama sırası ve kapsam

### Bölüm 1 — Mobil: iki liste davranışı

- `lib/services/player_controller.dart`: `promoteAndPlay(int i)` — `reorder(i, 0)` + `playAt(0)`, shuffle/`_savedOrder` düzeltmesi.
- `lib/screens/player_screen.dart:974-979`: *Şimdi Çal* → `promoteAndPlay(i)`.
- `lib/screens/playlist_detail_screen.dart:460-468`: şarkı dokunuşu → kuyruğu `_visibleSongs` ile kur, `promoteAndPlay(0)` (veya doğrudan başa alınmış listeyle `setQueue`).
- `lib/screens/playlists_screen.dart` `_DevicePlaylistSheet`: yeni *"Listelerime Kaydet"* butonu + `trackId` eşlemesi.
- Kontrol: `flutter analyze` + 1 küçük assert/self-check (kuyruk başı, `trackId` eşlemesi).

### Bölüm 2 — Mobil: telefon runtime/native bulguları

- `android/.../MediaPlaybackService.kt:302-320`: `isForeground` bayrağını `startForeground` **başarıdan sonra** set et; hata durumunda servisi durdur.
- `android/.../MediaPlaybackService.kt:130`: gereksiz `START_STICKY`'yi kaldır (`START_NOT_STICKY`).
- `android/.../MainActivity.kt:411`: engine tear-down'da `MediaPlaybackService.commandChannel = null`.
- `pubspec.yaml`: `audio_session` ekle; odaak kaybında `pause`, kazanımda (kullanıcı çalmaya devam ediyorsa) `play`.
- `AndroidManifest.xml:12`: `BLUETOOTH_CONNECT` runtime'da istenecek ya da manifest'ten kaldırılacak (tercih: kaldır — medya tuşları MediaSession'dan gidiyor).
- Pil optimizasyonu: ilk açılışta `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` iste (kullanıcı onaylı).

### Bölüm 3 — Mobil: senkron/lifecycle

- `login_screen.dart:34`: şifreyi `trim` etme.
- `note_detail_screen.dart:206-208`, `import_screen.dart:120-126`, `dashboard_screen.dart:83-92`: await sonrası `if (!mounted) return;`.
- `playlists_screen.dart:100-114`: `_exportArchive` try/finally ile `_exporting` sıfırla — kodda hâlâ yok, `saveTextFile` hata verirse düğme kilitleniyor.
- `import_screen.dart:154-157`: URL indirmede 15 MB sınırı.
- `import_screen.dart:78-85`: `SongMatcher` önbellek anahtarını şarkı içeriğine göre değiştir (sadece `length` yetmiyor).
- `utils/settings_store.dart:16-42`: `updated_at` karşılaştırması, yerel daha yeniyse koru/yukarı gönder.
- `services/cv_sync_store.dart:487-503`: alan bazlı merge yerine `savedAt` ile tüm profili seç; boş alanı silmeyi mümkün kıl.
- `services/playlist_store.dart:190-199,276-297,411-422`: tek await zinciri/kuyruk ile sıralı push.
- Hızlı not: çıkış yapılmışken sessizce başarısız olma — kullanıcıya mesaj.

### Bölüm 4 — Masaüstü: veri kaybı ve güvenlik

- `supabase/schema.sql:59-117,163-178`: açık (`using true`) politikaları hiç oluşturma; sadece `auth.uid() = user_id`.
- `src-tauri/src/lib.rs:59-72`: `read_audio_file`/`save_txt_file` yolunu izinli köklerle sınırla.
- `src-tauri/src/lib.rs:120-164`: `cmd /C` yerine doğrudan `code.cmd`/`explorer` çağrısı.
- `src-tauri/tauri.conf.json:20-26`: CSP ekle, `assetProtocol.scope` daralt.
- `NotesView.tsx:352-358`: `deleteNote` içinde `.from('notes').delete().eq('id', id)`.
- `NotesView.tsx:225-232,302-317`: içe aktarılan HTML kaçır, `innerHTML` yerine `textContent` tabanlı temizlik.
- `NotesView.tsx:38-103,218-222`: Realtime callback için `activeIdRef`.
- `cvSync.ts:164,381-394` + `GithubView.tsx:170,493-505`: `cv_*`/`custom_api_url` erişimlerini `uGet`/`uSet`'e çevir, `SYNCED_KEYS`'e ekle.
- `GithubView.tsx:203-207,667-672` + `cvSync.ts:394-424`: proxy URL'sindeki credential/secret'ı saklamadan önce çıkar.
- `PlayerView.tsx:129-133,302-328`: önce `await loadCloudMusicData()`, sonra yerel migration.
- `PlayerView.tsx:136-145,260-297,521-527`: dirty bayrağı, bekleyen yerel yazı varken uzak veriyle ezme.
- `CalendarView.tsx:63-72,149-173`: `syncNow` yerel `id < 0` olaylarını birleştirip yükle.
- `App.tsx:281-295`: sadece aktif görünümü render et.
- `App.tsx:227-242`: legacy devir kontrolünü tüm `SYNCED_KEYS`'e yay.

### Bölüm 5 — Küçük temizlikler

Nesne URL'lerini revoke et; mediaSession handler'larını cleanup'da null'la; proje taramasında generation guard + `JSON.parse` try/catch; GitHub/LinkedIn normalizer'ı tek paylaşılan fonksiyon; kullanılmayan `@base-ui/react` kaldır; `fullcode.txt`/`repomix-output.xml` dökümleri sil (private repo, kaynak zaten git'te); README `[cite: 3]` kalıntıları.

## Doğrulama

- Her bölüm sonunda: `flutter analyze` (mobil), `npm run build` + Tauri derlemesi (masaüstü), ardından cihaza yeni APK kur.
- Telefonda elle kontrol: listeye dokun→kaydet, şarkıya dokun→başa geç, bildirim düğmeleri, arka plan çalma, çevrimdışı favori/takvim senkronu.
- Supabase'de RLS: anon anahtarla okuma/yazma denemesi reddedilmeli.

## Bölüm 6 — Rainmeter: notların altına çalan şarkı satırı (hatalar sonra)

Kullanıcı isteği: ULTİMATE'in Rainmeter widget'ında "NOTLARIM" bölümünün altına çalan şarkı için basit bir kontrol. **Önce Bölüm 1-5 (problemler) yapılacak, bu faz sonda.**

Mevcut yapı: `Ultimate.rmskin` bir zip; içinde `RMSKIN.ini` ve `Skins/Ultimate/Ultimate.ini` var. Notlar `notes.txt`'i WebParser ile okuyor (satır 36-43), not metni Y=55'te `ClipStringH=240` ile Y=295'e kadar uzanıyor, sistem durumu Y=310'da başlıyor. Arayüz `NotesView` kullanıcının seçtiği `notes.txt` yolunu `localStorage['rainmeter_path']` ile tutuyor.

Seçilen yaklaşım — **gerçek işlevli** (kullanıcı onayı: "gerçek işlevli olsun"):

- **Komut kanalı:** `ultimate://player/toggle`, `/play`, `/pause`, `/next`, `/prev` deep-link'leri. Rainmeter düğmeleri bu URL'leri açar.
- **Rust:** `tauri-plugin-deep-link = "2"` (Windows'ta protokolü HKCU altına runtime'da kaydeder, installer gerekmez) ve `tauri-plugin-single-instance = { version = "2", features = ["deep-link"] }` eklenir. `single-instance` **ilk plugin** olarak kaydedilir; ikinci açılışta URL'yi argümandan alıp `player-command` event'i olarak yeniden yayınlar, böylece ikinci pencere açılmaz. Setup'ta `app.deep_link().register("ultimate")` çağrılır. Yerel Rust 1.97.1, eklentinin istediği 1.90+ şartını karşılıyor.
- **Frontend:** `PlayerView` `@tauri-apps/api/event` ile `player-command` dinler (paket zaten var, yeni npm bağımlılığı yok); gelen aksiyonu mevcut `togglePlayPause` / `playNext` / `playPrevious` metodlarına bağlar. Uygulama kapalıyken gelen ilk URL için mount'ta `invoke('plugin:deep-link|get_current')` okunur — deep-link npm paketi gerekmez.
- **Durum gösterimi:** `PlayerView` şarkı/değişimde `notes.txt` ile **aynı klasöre** `now_playing.txt` yazar: `başlık|sanatçı|1 veya 0`. Klasör `rainmeter_path`'in son `\\` öncesi alınır; yeni ayar anahtarı yok.
- **Skin:** `MeasureNowPlaying` (WebParser, `file://#CURRENTPATH#now_playing.txt`, `RegExp=(?s)^(.*)$`) + notların altına şarkı adı ve `⏮ ▶/⏸ ⏭` düğmeleri. Yer açmak için `MeterNotesDisplay` `ClipStringH` 240 → 200; satır Y≈270, sistem durumu Y=310'a çarpmaz. Düğmeler `LeftMouseUpAction=["ultimate://player/prev"]` vb.
- **Paketleme:** `.rmskin` zip aç → `Ultimate.ini` düzenle → `RMSKIN.ini` kökte kalacak şekilde yeniden zip → `src-tauri/resources/Ultimate.rmskin` üzerine yaz.
- **Doğrulama:** Windows'ta `ultimate://player/toggle` komut satırından çağrılıp çal/duraklat değişimi gözlemlenir; Rainmeter'da düğmeye basınca ikinci pencere açılmamalı.

Reddedilen: komut dosyası polling'i (gecikme + dosya yarışı), Rainmeter'dan global medya tuşu gönderme (masaüstü uygulaması SMTC kaydetmiyor, çalışmaz).

## Bağımsız okuyucu kontrolü sonrası alınan kararlar

Bunlar uygulayıcının (benim) kararları; kullanıcıya sorulmadı, yanlışsa buradan düzeltilebilir:

1. **Dosya yolu sınırı:** `read_audio_file`/`save_txt_file` yalnızca kullanıcının ev dizini altındaki yollara izin verir ( Rainmeter/AppData ve müzik klasörü orada). Böylece mevcut import/export akışları bozulmaz, XSS + CSP düzeltmeleriyle birlikte disk erişimi sınırlanır. Tauri capability/scope değişimi yerine Rust tarafında tek kontrol.
2. **Masaüstünde görünüm sayısını azaltma maddesi (önceki rapor #17) iptal edildi:** tüm görünümler açık tutuluyor çünkü `PlayerView` içindeki `new Audio()` ref'i müziği ayakta tutuyor. Sadece aktif görünümü render etmek müziği durdurur. Bu bir performans iyileştirmesiydi, veri kaybı değil — riskli olduğu için yapılmıyor.
3. **CV gizliliği:** şifreleme yapılmıyor (anahtar yönetimi yok, yanlış güvenlik iddiası olur). `cv_*` alanları hesap bazlı `uGet`/`uSet`'e taşınır; API URL'sindeki credential saklanmaz. Template/theme gibi kişisel olmayan alanlar da hesap bazlı olur, çünkü aynı anahtar grubu.
4. **Ses odağı:** kalıcı kayıp (telefon görüşmesi) → `pause`; geçici kayıp (bildirim) → duraklatma yok, ses kısılır; geri gelince yalnızca `isPlaying` niyet bayrağı true ise `play`. Kontrolcüye tek bir `playIntent` bayrağı eklenir.
5. **CSP:** `connect-src 'self' https://*.supabase.co wss://*.supabase.co http://localhost:1420 ws://localhost:1420`; `img-src 'self' data: blob: https:`; `default-src 'self'`. Geliştirme sunucusu ve not görselleri korunur.
6. **Pil optimizasyonu:** ilk oynatıcı açılışında sorulur; reddedilirse bir kez bilgi verilip devam edilir, tekrar sorulmaz.
7. **Cihaz listesi kaydı:** `trackId` eşleşmeyen şarkılar atlanır, eşleşenler kaydedilir ve "X şarkı eşleşmedi" mesajı gösterilir. Kısmi liste — hiç eşleşme yoksa liste oluşturulmaz.
8. **HTML temizliği:** satır başına escape edilip `<p>` içine alınır; link/stil korunmaz, satır sonları korunur. Tiptap editörü düz metin + paragraf görür.
9. **`settings_store.updated_at` geçişi:** mevcut kurulumlarda "yerel kazanır" varsayılır ve şimdi damgası yazılır; çevrimdışı değişiklik kaybı olmaz. Sonraki senkronlarda normal `updated_at` karşılaştırması.
10. **Proxy kimlik bilgisi (kullanıcı kararı: "var, kalıcı kalsın"):** Saklanan `apiUrl`'den kullanıcı/şifre ve token parametreleri çıkarılır; gerçek istekte kullanılacak sır ayrı bir alanda tutulur.
    - Mobil: `flutter_secure_storage` ile cihazın native anahtarlığı (Android Keystore / iOS Keychain), anahtar `user:<id>:career_github_api_secret`. Supabase'e, `career_github_api_url`'e veya CV geçmişine asla yazılmaz.
    - Masaüstü: `user:<id>:custom_api_secret` anahtarıyla hesap bazlı localStorage; `SYNCED_KEYS`'e eklenmez, buluta/git/e-posta adresine çıkmaz. Windows kullanıcı profili zaten korunuyor; şifreleme yok, bunu yanlış güvenlik iddiası olarak sunmayacağız.
    - İstek kurulurken sır URL'ye geçici olarak eklenir (bellekte), saklanan hiçbir yere yazılmaz.

## Uygulıcıya bırakılanlar

- Çalışma zamanı testi (cihaz + Tauri) bu ortamda tam yapılamıyor; kullanıcıdan geri bildirim istenecek.
- Supabase panelindeki gerçek RLS durumu SQL dosyasından varsayıldı.
- Commit: kullanıcı istemediği sürece yapılmayacak.
