# ULTİMATE + ultimate_mobile — düzeltmeler ve çalma listesi davranışları Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** İki projedeki veri kaybı/güvenlik/lifecycle hatalarını kök nedeninden düzeltmek, iki çalma listesi davranışını istenen şekle getirmek ve Rainmeter not widget'ına gerçek işlevli çalma kontrolü eklemek.

**Architecture:** Mobil (Flutter/Dart) ve masaüstü (Tauri v2 / React / TS) ayrı projeler; her faz kendi içinde derlenip doğrulanır. Yeni liste davranışları mevcut `PlayerController`/`PlaylistStore` üzerine tek metod ekleyerek yapılır. Rainmeter komutları Tauri deep-link + single-instance ile uygulamaya taşınır, durum `now_playing.txt` dosyasıyla okunur.

**Tech Stack:** Flutter/Dart (`just_audio`, yeni: `audio_session`, `flutter_secure_storage`), Tauri v2 + Rust 1.97.1 (yeni: `tauri-plugin-deep-link`, `tauri-plugin-single-instance`), React 18 + TypeScript, Rainmeter WebParser.

**Spec:** `docs/superpowers/specs/2026-11-19-ultimate-fixes-design.md`

## Global Constraints

- Yük: tek kullanıcı, PC + telefon. Çok kullanıcılı/sunucu ölçeği yok.
- Mobil kök: `C:\Users\bilal\OneDrive\Desktop\PROJELER\2-Kisisel (Hobi)\ultimate_mobile`. Masaüstü kök: `C:\Users\bilal\OneDrive\Desktop\PROJELER\2-Kisisel (Hobi)\ULTİMATE`. Aksi belirtilmedikçe yollar mobil köke göredir.
- Flutter PATH'te değil: `C:\flutter\bin\flutter.bat` kullan. Doğrulama: `flutter analyze --no-pub` (temiz olmalı) + `flutter test`.
- Rust 1.97.1 / cargo PATH'te. Masaüstü Rust doğrulaması: `cd src-tauri && cargo check`.
- Yeni npm bağımlılığı YOK (`@tauri-apps/api` zaten var; event API'si kullanılacak). Yeni Cargo bağımlılığı: sadece Bölüm 5'teki iki Tauri plugin'i.
- Commit: kullanıcı istemediği sürece yapılmaz — her task'teki "Commit" adımı **atlanır**, bunun yerine faz sonunda kullanıcıya diff gösterilir.
- Sır: Bölüm 1→2→3→4→5. Kullanıcı "önce problemleri çöz" dedi; Rainmeter (Bölüm 5) en sonda.
- Şifreleme/idare: mobil sır `flutter_secure_storage` (native keychain); masaüstü sır hesap bazlı localStorage, senkron dışı — "şifreli" denmez.

## Review Focus

Bunlar spec'in sessiz kaldığı, yanlış giderse kullanıcıyı yakan durumlar; her biri ilgili task'te bir test/doğrulama ile sabitlenir:

1. **Boş/kuyruğa eklenemeyen şarkı** (`uri` boş veya `trackId` eşleşmesi yok): atlanır, liste yine oluşur/çalınmaz, patlama olmaz → Task 3, Task 1 self-check.
2. **Shuffle açıkken promoteAndPlay**: `_queue` ve `_savedOrder` tutarlı kalır, dokunulan şarkı 0. indekste çalar → Task 1 self-check.
3. **Çevrimdışı yerel değişiklik + bulut senkronu**: bekleyen yerel yazı uzak veriyle ezilmez → Task 6, Task 13, Task 14 doğrulama.
4. **Deep-link uygulama kapalıyken ve açıkken**: komut iki durumda da iletilir, ikinci pencere açılmaz → Task 15 doğrulama.
5. **Başında/sonunda boşluk olan şifre ile giriş**: `trim` edilmez ama tamamen boş şifre hâlâ reddedilir → Task 4 test.

---

## Faz 1 — Mobil: iki çalma listesi davranışı

### Task 1: `promoteAndPlay` — şarkıyı kuyruğun başına alıp çal

**Files:**
- Modify: `lib/services/player_controller.dart:522-581` (`reorder` ve `setQueue` arasına yeni metod)
- Test: `test/services/player_controller_promote_test.dart` (yeni)

**Interfaces:**
- Consumes: `reorder(int oldIndex, int newIndex)` (satır 526), `playAt(int i)` (satır 207), `_queue`, `_index`, `_shuffle`, `_savedOrder`.
- Produces: `Future<void> promoteAndPlay(int i)` — kuyrukta `i` indeksindeki şarkıyı 0. indekse taşır, `_shuffle` açıksa `_savedOrder`'ı da aynı şekilde günceller, sonra `playAt(0)` çağırır. geçersiz `i` veya boş `uri` ise hiçbir şey yapmaz.

**Steps:**
- [ ] **Step 1: Başarısız test yaz** — `test/services/player_controller_promote_test.dart`: 3 şarkılık kuyruk kur (test için `setQueue(songs, autoPlay: false)` kullanılabilir veya `_queue` test hook'u), `promoteAndPlay(2)` sonrası `queue[0].id == songs[2].id` ve `index == 0` assert et. Shuffle açık senaryo için `_savedOrder[0]` aynı şarkı olmalı.
- [ ] **Step 2: Testin çalıştığını doğrula** — `flutter test test/services/player_controller_promote_test.dart`; "method not defined" ile FAIL beklenir.
- [ ] **Step 3: Metodu uygula** — `promoteAndPlay(int i)`: bounds kontrolü; `_shuffle` true ise `_queue` ve `_savedOrder` üzerinde aynı "removeAt(i) → insert(0, song)" işlemi (shuffle'da `_queue` görüntü sırası, `_savedOrder` orijinal sıradır; her ikisinde de şarkıyı bulup başa taşı); `_shuffle` false ise mevcut `reorder(i, 0)` kullan; ardından `await playAt(0)`. `playAt` zaten boş `uri` kontrolü yapıyor (satır 210).
- [ ] **Step 4: Testi geçir** — `flutter test test/services/player_controller_promote_test.dart`; PASS.
- [ ] **Step 5: Commit** — kullanıcı istemediği için atla, diff'i sakla.

### Task 2: Çağıranları `promoteAndPlay`'e bağla

**Files:**
- Modify: `lib/screens/player_screen.dart:974-979` (`Şimdi Çal` aksiyonu)
- Modify: `lib/screens/playlist_detail_screen.dart:460-468` (nota ikonu dokunuşu)

**Interfaces:**
- Consumes: Task 1 `promoteAndPlay(int i)`.

**Steps:**
- [ ] **Step 1: player_screen.dart** — `() => _ctl.playAt(i)` → `() => _ctl.promoteAndPlay(i)`. Diğer satır aksiyonları (favori, kaldır) değişmez.
- [ ] **Step 2: playlist_detail_screen.dart** — nota ikonu `onTap` içinde `await PlayerController.instance.setQueue(_visibleSongs, startAt: _visibleSongs.indexOf(song))` → `await PlayerController.instance.setQueue(_visibleSongs, autoPlay: false); await PlayerController.instance.promoteAndPlay(_visibleSongs.indexOf(song));`. Böylece kuyruk liste sırasıyla kurulur, dokunulan şarkı başa geçer. `mounted` kontrolü ve `_openPlayerScreen()` kalır.
- [ ] **Step 3: Doğrula** — `flutter analyze --no-pub` temiz olmalı. Not: satır dokunuşu `_toggle` (listeye ekle/çıkar) olarak kalır; sadece nota ikonu çalma yapar — kullanıcı "şarkıya basınca başa geçsin" derken kuyruk davranışını kastetti, liste üyelik mantığı değil.

### Task 3: Cihaz listesini "Listelerime Kaydet"

**Files:**
- Modify: `lib/screens/playlists_screen.dart:641-663` (`_DevicePlaylistSheet` buton grubu)
- Test: `test/services/device_playlist_import_test.dart` (yeni, saf eşleme mantığı için)

**Interfaces:**
- Consumes: `MusicLibrary.trackIdOf(int songId) → String?` (`lib/services/music_library.dart:30`), `PlaylistStore.create(String name) → Future<bool>` (`playlist_store.dart:169`), `PlaylistStore.addAll(String name, Iterable<int> songIds) → Future<int>` (`playlist_store.dart:203`), `PlaylistStore.canCreate(String name) → bool` (`playlist_store.dart:80`).

**Steps:**
- [ ] **Step 1: Test yaz** — `trackIdOf` eşleşmeyen şarkıların atlandığını, eşleşenlerin `addAll`'a gittiğini test et (mock/store veya saf yardımcı fonksiyon `collectTrackIds(songs, music)` ile). En az bir eşleşme yoksa `create` çağrılmamalı.
- [ ] **Step 2: Testin FAIL ettiğini gör** — `flutter test test/services/device_playlist_import_test.dart`.
- [ ] **Step 3: UI + yardımcı uygula** — Alt sayfaya "Sıraya Ekle" butonunun altına ikinci bir `ElevatedButton.icon` (ikon `Icons.save`, label "Listelerime Kaydet") ekle. `onPressed`: `trackIdOf` ile eşleşen `song.id`'leri topla; hiç yoksa `ScaffoldMessenger` ile "Eşleşen şarkı bulunamadı" göster; varsa `final name = 'Cihaz – ${playlist.name}'; if (!store.canCreate(name)) { 'Bu liste zaten var' mesajı; return; } await store.create(name); final n = await store.addAll(name, matchedIds); '$n şarkı kaydedildi (${songs.length - n} eşleşmedi)' mesajı; Navigator.pop`. `_DevicePlaylistSheet` stateless olduğu için `PlaylistStore.instance` ve `MusicLibrary.instance` doğrudan kullanılır (mevcut kullanım kalıbına bak).
- [ ] **Step 4: Testi geçir + analyze** — `flutter test test/services/device_playlist_import_test.dart` PASS; `flutter analyze --no-pub` temiz.
- [ ] **Step 5: Commit atla**, diff sakla.

**Faz 1 doğrulama:** `flutter analyze --no-pub` + `flutter test`. Cihazda elle: listeye dokun→kaydet, şarkı nota ikonuna dokun→başa geç. (Kurulu APK eski; yeni APK gerekir — Faz 3 sonunda.)

## Faz 2 — Mobil: senkron, lifecycle ve güvenlik

### Task 4: Küçük yaşam döngüsü ve şifre düzeltmeleri

**Files:**
- Modify: `lib/screens/login_screen.dart:34`
- Modify: `lib/screens/note_detail_screen.dart:206-208`
- Modify: `lib/screens/import_screen.dart:120-126`
- Modify: `lib/screens/dashboard_screen.dart:83-92`
- Test: `test/screens/login_password_test.dart` (yeni)

**Steps:**
- [ ] **Step 1: Test yaz** — şifre "  sifre  " gönderildiğinde auth'a tam string'in gittiğini, "   " (sadece boşluk) ise reddedildiğini assert et (saf doğrulama yardımcısı veya widget testi).
- [ ] **Step 2: FAIL doğrula** — `flutter test test/screens/login_password_test.dart`.
- [ ] **Step 3: Düzelt** — `login_screen.dart:34`: `password.trim()` → `password`. Boşluk-only kontrol ayrı `if (password.trim().isEmpty)` ile duruyorsa dokunma. Üç ekranda await sonrası `if (!mounted) return;` ekle ( mevcut `mounted` kullanım kalıbına uy).
- [ ] **Step 4: Test + analyze** — PASS + temiz.

### Task 5: Ayar/CV/çalma listesi senkron yarışları

**Files:**
- Modify: `lib/utils/settings_store.dart:16-42`
- Modify: `lib/services/cv_sync_store.dart:487-503`
- Modify: `lib/services/playlist_store.dart:190-199,276-297,411-422`

**Steps:**
- [ ] **Step 1: Ayar çakışması** — `settings_store.dart`: uzak ayarı yerine yazmadan önce `updated_at` karşılaştır; yerel daha yeniyse yereli koru/yukarı gönder. Mevcut kurulumlarda `updated_at` yoksa "yerel kazanır + şimdi damgası" (spec kararı #9). `DateTime.parse` try/catch ile güvenli.
- [ ] **Step 2: CV alan merging** — `cv_sync_store.dart:487-503`: alan bazlı merge yerine `savedAt` ile tüm profili seç; boş alan bilinçli silme olarak uygulanabilsin.
- [ ] **Step 3: Playlist push sırası** — `playlist_store.dart`: üç yerdeki paralel push'ları tek bir `_pushQueue` Future zincirine bağla (`_enqueuePush()` yardımcısı), böylece son yazma önce gelen yarışını ezmesin.
- [ ] **Step 4: Doğrula** — `flutter analyze --no-pub`; `flutter test` (mevcut 9 test dosyası) kırılmamalı.

### Task 6: İçe aktarma korumaları ve export kilidi

**Files:**
- Modify: `lib/screens/import_screen.dart:154-157` (URL indirme limiti)
- Modify: `lib/screens/import_screen.dart:78-85` (`SongMatcher` önbellek anahtarı)
- Modify: `lib/screens/playlists_screen.dart:100-114` (`_exportArchive` try/finally)

**Steps:**
- [ ] **Step 1:** URL indirmede okunan byte sayısını say, 15 MB üstünde `throw` + kullanıcıya "Dosya çok büyük" mesajı.
- [ ] **Step 2:** `SongMatcher` önbellek anahtarını `song.length` yanında içerik imzasıyla (ilk/son baytlar + length) genişlet.
- [ ] **Step 3:** `_exportArchive` gövdesini try/finally ile sar; `finally` içinde `_exporting = false; if (mounted) setState(() {});`.
- [ ] **Step 4:** `flutter analyze --no-pub` temiz.

### Task 7: Proxy sırrı — mobil (flutter_secure_storage)

**Files:**
- Modify: `pubspec.yaml` (`flutter_secure_storage` ekle)
- Modify: `lib/services/cv_sync_store.dart:24,143,181,361` (URL'den sır ayırma, native storage'a yazma)
- Modify: ilgili career/api ekranı (sır girişi/gösterimi)

**Steps:**
- [ ] **Step 1:** `flutter pub add flutter_secure_storage` (veya pubspec'e sürüm yazıp `flutter pub get`). `pubspec.lock` güncellenir.
- [ ] **Step 2:** Saklanan `apiUrl` içindeki userinfo (`user:pass@`) ve `token`/`key` query paramlarını çıkar; bunları `user:<id>:career_github_api_secret` anahtarıyla `FlutterSecureStorage`'a yaz. `career_github_api_url`, Supabase CV geçmişi ve log'lara sır yazılmaz.
- [ ] **Step 3:** Gerçek istek kurulurken sırrı bellekte URL'ye geçici olarak ekle (mevcut `github_api.dart` URL building mantığına göre); saklanan hiçbir yere yazma.
- [ ] **Step 4:** `flutter analyze --no-pub` + `flutter test`. Not: bu bağımlılık Android Keystore kullanır, ek izin gerekmez.

**Faz 2 doğrulama:** `flutter analyze --no-pub` + `flutter test` (9 test dosyası) temiz.

## Faz 3 — Mobil: native/runtime (telefon)

### Task 8: Foreground service güvenilirliği

**Files:**
- Modify: `android/app/src/main/kotlin/.../MediaPlaybackService.kt:302-320` (`isForeground` sırası)
- Modify: `android/app/src/main/kotlin/.../MediaPlaybackService.kt:130` (`START_STICKY`)
- Modify: `android/app/src/main/kotlin/.../MainActivity.kt:411` (statik kanal temizliği)

**Steps:**
- [ ] **Step 1:** `isForeground = true` satırını `startForeground(...)` başarılı çağrısının **sonrasına** taşı; catch bloğunda `stopSelf()` çağır.
- [ ] **Step 2:** `START_STICKY` → `START_NOT_STICKY` (proses öldükten sonra hayalet servis yeniden başlamasın).
- [ ] **Step 3:** `MainActivity` engine tear-down metodunda `MediaPlaybackService.commandChannel = null` ekle (activity yenilenince eski kanal kalmasın).
- [ ] **Step 4:** `flutter build apk --release` ile derleme al (APK cihaza kurulacak). Derleme hatasız olmalı.

### Task 9: Ses odağı (audio_session)

**Files:**
- Modify: `pubspec.yaml` (`audio_session` ekle)
- Modify: `lib/services/player_controller.dart` (`playIntent` bayrağı + session dinleyicisi)

**Steps:**
- [ ] **Step 1:** `flutter pub add audio_session`.
- [ ] **Step 2:** `PlayerController` içine `bool _playIntent` ekle; `play()`/`playAt()` içinde true, `pause()` içinde false yap (mevcut `isPlaying` niyet bayrağı yok — spec kararı #4).
- [ ] **Step 3:** `AudioSession.instance` konfigüre et; `interruptionEventStream`: kalıcı kayıp → `pause()`, geçici kayıp → ses kıs (`setVolume` veya just_audio volume), geri gelince yalnızca `_playIntent == true` ise `play()`.
- [ ] **Step 4:** `flutter analyze --no-pub` + APK derleme.

### Task 10: İzinler ve pil optimizasyonu

**Files:**
- Modify: `android/app/src/main/AndroidManifest.xml:12` (`BLUETOOTH_CONNECT`)
- Modify: mobil izin isteyen ekran/servis (Dart tarafı)

**Steps:**
- [ ] **Step 1:** `BLUETOOTH_CONNECT` manifest'ten kaldır — medya tuşları MediaSession'dan gidiyor, Dart/Kotlin'de istenmiyordu, `granted=false` idi. (Alternatif: runtime'da iste; ancak kullanımı yok, kaldırmak en küçük doğru çözüm.)
- [ ] **Step 2:** İlk oynatıcı açılışında `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` intent'ini bir kez sor; reddedilirse bir kez bilgi göster, tekrar sorma (spec kararı #7).
- [ ] **Step 3:** APK derle + cihaza kur; `dumpsys notification` ile bildirim kontrollerini, `dumpsys deviceidle` ile whitelist'i kontrol et.

**Faz 3 doğrulama:** yeni APK kurulu; telefon/başka uygulama sesi üstüne binmiyor; bildirim düğmeleri çalışıyor; arka plan çalma stabil.

## Faz 4 — Masaüstü: veri kaybı ve güvenlik

### Task 11: Supabase RLS ve Tauri CSP/yetenekler

**Files:**
- Modify: `supabase/schema.sql:59-117,163-178`
- Modify: `src-tauri/tauri.conf.json:20-26`
- Modify: `src-tauri/capabilities/default.json`

**Steps:**
- [ ] **Step 1:** `using true` / `with check true` olan tüm politikaları `auth.uid() = user_id` ile değiştir. Yarım çalıştırınca açık kalan eski politika riski için `DROP POLICY IF EXISTS` + yeniden CREATE ekle.
- [ ] **Step 2:** `csp`: `default-src 'self'; connect-src 'self' https://*.supabase.co wss://*.supabase.co http://localhost:1420 ws://localhost:1420; img-src 'self' data: blob: https:` (spec kararı #5). `assetProtocol.scope`'u ev diziniyle sınırla (`"**"` yerine `$HOME/**` — Rust tarafı Task 12 ile aynı kök).
- [ ] **Step 3:** `cargo check` (Rust) + `npm run build` (frontend) hatasız.

### Task 12: Rust dosya yolu ve komut enjeksiyonu

**Files:**
- Modify: `src-tauri/src/lib.rs:59-72` (`read_audio_file`/`save_txt_file`)
- Modify: `src-tauri/src/lib.rs:120-164` (`cmd /C`)

**Steps:**
- [ ] **Step 1:** Her iki komutta gelen yolu `PathBuf` yapıp `dirs`-sız `std::env::var("USERPROFILE")` (Windows) altına normalize et; dışarı çıkan `..` ve mutlak yolları reddet. Rainmeter/AppData/müzik klasörleri ev dizini altında olduğu için import/export bozulmaz (spec kararı #1).
- [ ] **Step 2:** `cmd /C <input>` yerine `Command::new("code.cmd"/"explorer").arg(path)` — kullanıcı girdisi kabuk yorumlanmadan argüman olarak gider.
- [ ] **Step 3:** `cargo check` temiz.

### Task 13: Notlar — silme, XSS, stale activeId

**Files:**
- Modify: `src/components/NotesView.tsx:352-358,234-252,225-232,302-317,38-103,218-222`

**Steps:**
- [ ] **Step 1:** `deleteNote` içinde `.from('notes').delete().eq('id', id)` ekle — buluttan geri gelmesin.
- [ ] **Step 2:** `cleanForRainmeter`: `innerHTML` yerine metin tabanlı kaçırma — her satırı escape edip `<p>` içine al, link/stil korunmaz, satır sonları korunur (spec kararı #8). `innerHTML` ile yazılan diğer yeri de `textContent` tabanlı hale getir.
- [ ] **Step 3:** Realtime callback'te `activeId` yerine `activeIdRef` kullan; güncel referansı `useEffect` ile güncelle — kaydedilmemiş yazı kaybını önle.
- [ ] **Step 4:** `npm run build` temiz.

### Task 14: CV/proxy hesap ayrımı ve sır saklama (masaüstü)

**Files:**
- Modify: `src/lib/cvSync.ts:164,381-394,394-424`
- Modify: `src/components/GithubView.tsx:170,203-207,493-505,667-672`
- Modify: `src/lib/userStorage.ts` (`SYNCED_KEYS`)

**Steps:**
- [ ] **Step 1:** Tüm `cv_*` ve `custom_api_url` erişimlerini `uGet`/`uSet` (hesap bazlı) kullanacak şekilde çevir; `SYNCED_KEYS`'e ekle. Şifreleme yok, hesap bazlı localStorage (spec kararı #3).
- [ ] **Step 2:** Proxy URL'sinden userinfo/token çıkar; `user:<id>:custom_api_secret` anahtarına hesap bazlı localStorage'a yaz, `SYNCED_KEYS`'e **ekleme**. İstekte bellekte URL'ye geçici ekle.
- [ ] **Step 3:** `npm run build` temiz. Doğrulama: iki hesapla giriş yapıp CV/proxy'nin karışmadığını gör.

### Task 15: Player/Calendar senkron veri kaybı

**Files:**
- Modify: `src/components/PlayerView.tsx:129-133,136-145,260-297,302-328,521-527`
- Modify: `src/components/CalendarView.tsx:63-72,149-173`
- Modify: `src/App.tsx:227-242` (legacy migration kapsamı)

**Steps:**
- [ ] **Step 1:** `PlayerView`: yerel migration'dan önce `await loadCloudMusicData()`; dirty bayrağı ekle — bekleyen yerel yazı varken uzak veriyle ezme.
- [ ] **Step 2:** Çevrimdışı favori/liste değişiklikleri için "pending" kuyruğu; çevrimiçi olunca gönder, sessiz silme.
- [ ] **Step 3:** `CalendarView.syncNow`: yerel `id < 0` olaylarını buluta yüklemeden önce birleştir.
- [ ] **Step 4:** `App.tsx` legacy devir kontrolünü tüm `SYNCED_KEYS`'e yay (sadece notlara bakmıyor). NOT: "sadece aktif görünümü render et" maddesi **yapılmıyor** — `PlayerView` içindeki `Audio()` ref'i müziği ayakta tutuyor (spec kararı #2).
- [ ] **Step 5:** `npm run build` temiz.

**Faz 4 doğrulama:** `cargo check` + `npm run build`; Supabase'de anon anahtarla okuma/yazma reddedilmeli; iki hesapla CV izolasyonu.

## Faz 5 — Rainmeter: gerçek işlevli çalma kontrolü (en sonda)

### Task 16: Deep-link + single-instance altyapısı

**Files:**
- Modify: `src-tauri/Cargo.toml` (2 plugin)
- Modify: `src-tauri/src/lib.rs` (plugin registration, setup, event emit)
- Modify: `src-tauri/capabilities/default.json` (gerekirse deep-link izni)

**Interfaces:**
- Consumes: Context7 doğrulaması — Windows'ta deep-link URL CLI argümanı gelir; `single-instance` plugin `deep-link` feature ile bunu `deep-link://new-url` event'ine çevirir.
- Produces: frontend'e `player-command` event'i, payload: `'toggle' | 'play' | 'pause' | 'next' | 'prev'`.

**Steps:**
- [ ] **Step 1:** Cargo.toml'a `tauri-plugin-deep-link = "2"` ve `tauri-plugin-single-instance = { version = "2", features = ["deep-link"] }` ekle.
- [ ] **Step 2:** Builder'da `.plugin(tauri_plugin_single_instance::init(|app, args, _cwd| { ... }))` **ilk** plugin olarak, ardından `.plugin(tauri_plugin_deep_link::init())`. Callback: args içindeki `ultimate://player/<action>` URL'sini parse et, `app.emit("player-command", action)` çağır.
- [ ] **Step 3:** `.setup(|app| { app.deep_link().register("ultimate")?; Ok(()) })` — Windows'ta HKCU protokol kaydı, installer gerekmez.
- [ ] **Step 4:** `cargo check` temiz.

### Task 17: Frontend komut dinleyicisi + now_playing.txt yazıcı

**Files:**
- Modify: `src/components/PlayerView.tsx` (event listener + dosya yazma)
- Modify: `src/components/NotesView.tsx:85-86` (`rainmeter_path` paylaşımı)

**Interfaces:**
- Consumes: Task 16 `player-command` event'i; mevcut `togglePlayPause`, `playNext`, `playPrevious` (veya eşdeğer) metodları.

**Steps:**
- [ ] **Step 1:** `listen<string>('player-command', ({ payload }) => switch(payload) ...)` — toggle/play/pause/next/prev'i mevcut metodlara bağla. Uygulama kapalıyken gelen ilk URL için mount'ta `invoke('plugin:deep-link|get_current')` ile başlangıç komutunu oku.
- [ ] **Step 2:** Şarkı/değişimde `localStorage['rainmeter_path']` klasörüne `now_playing.txt` yaz: `başlık|sanatçı|1 veya 0` (1=çalıyor). YolUN son `\\` öncesi alınır, yeni ayar anahtarı yok. Yazma hatalarını sessizce yut (widget kritik değil).
- [ ] **Step 3:** `npm run build` temiz.

### Task 18: Skin paketleme + doğrulama

**Files:**
- Modify: `src-tauri/resources/Ultimate.rmskin` (ikili zip — geçici klasörde aç→düzenle→yeniden zip)

**Steps:**
- [ ] **Step 1:** `.rmskin` zip'ini `C:\Users\bilal\AppData\Local\Temp\opencode\...` altına aç; `Skins/Ultimate/Ultimate.ini` içine `MeasureNowPlaying` (WebParser, `file://#CURRENTPATH#now_playing.txt`) ve notların altına şarkı adı + `⏮ ▶/⏸ ⏭` butonları ekle. `MeterNotesDisplay` `ClipStringH` 240→200; buton satırı Y≈270, sistem durumu Y=310'a çarpmaz. Butonlar `LeftMouseUpAction=["ultimate://player/prev"]` vb.
- [ ] **Step 2:** `RMSKIN.ini` kökte kalacak şekilde yeniden zip yapıp `Ultimate.rmskin` üzerine yaz.
- [ ] **Step 3:** Windows'ta Rainmeter'ı yeniden yükle; `ultimate://player/toggle` komut satırından çağrılıp çal/duraklat değişimini gör; düğmeye basınca ikinci pencere açılmamalı; uygulama kapalıyken düğme uygulamayı açıp komutu uygulamalı.

**Faz 5 doğrulama:** gerçek medya kontrolü (çal/duraklat/ileri/geri) Rainmeter'dan çalışıyor, ikinci pencere yok, uygulama kapalıyken de çalışıyor.

---

## Self-Review

- **Spec coverage:** Bölüm 1-6'nın tamamı Task 1-18'e eşlendi. 6.2'deki "sadece aktif görünüm" maddesi spec kararı #2 ile iptal edildi, Task 15'te not edildi. RLS/CSP/dosya yolu/sır tümü kapsandı.
- **Step scan:** Her adım tek bir karar/aksiyon; test adımlarında assert var, kod adımlarında imza var. Body'ler yalnızca algoritma serbest kaldığında verildi.
- **Type consistency:** `promoteAndPlay(int)`, `playIntent`, `player-command` payload'ları, `career_github_api_secret` / `custom_api_secret` anahtarları tutarlı.
- **Review Focus:** 5 durum Task 1/3/4/13/14/16'ya test veya doğrulama olarak bağlandı.
- **Proportion:** Plan, spec ile aynı kapsamda; kod blokları yerine imza + doğrulama ağırlıklı.
