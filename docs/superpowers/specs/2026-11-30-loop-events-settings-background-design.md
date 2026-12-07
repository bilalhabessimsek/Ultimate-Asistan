# Loop Events + Ayarlar + ortak arkaplan tasarımı

Tarih: 2026-11-30
Kapsam: `ultimate_mobile` (Flutter/Dart + Android Kotlin köprüsü). Tek kullanıcı, tek telefon (A55).

## Niyet

Dikkat dağınıklığı için günlük rutinleri (diş fırçalama, banyo gibi) her tekrarı ayr işaretlenecek şekilde takip etmek. Rutin tanımı, gün içi saati ve tekrar aralığı **takvimden seçilen tarihe göre** ayarlanabilmeli; yılda bir kez olanlar da desteklenmeli. Her işaret tarih/saat olarak kaydedilir. Ayrıca uygulamada gerçek bir Ayarlar ekranı, profil fotoğrafı, tüm ekranlarda ortak arkaplan ve müziklerin nereden tarandığının görünmesi isteniyor.

"Müzik oynatma" hatası ayrı ve **bitti**: Samsung hızlı ayar düğmesi `android.intent.action.MUSIC_PLAYER` gönderiyordu; manifest'e intent-filter, `MainActivity`→`QuickNoteBridge.openPlayer`, Dart'ta `openPlayer` eklendi. Doğrulandı. Bu tasarımda tekrar yok.

## Hedefler

- 6. sekme **Loop Events**: bugünün rutinleri, her tekrar için ayrı ilerleme (`1/3 → 2/3 → 3/3`), ekleme/düzenleme/silme.
- Rutin alanları: ad, günde kaç kez, tekrar şekli (`daily` / `everyNDays` / `yearly`), takvimden seçilen başlangıç tarihi (`YYYY-M-D`, `formatDateKey` ile aynı biçim), gün içi saat (opsiyonel). Yıllıkta ay-gün kullanılır.
- Dashboard'daki dişli ikonundan açılan **Ayarlar** ekranı: profil fotoğrafı + ad, arkaplan seç/kaldır, müzik tarama kaynağı (klasör listesi), izin/senkron durumu.
- Arkaplan tek bir dosyada (`lib/widgets/app_background.dart`) tanımlanır, tüm ekranlar aynı bileşeni kullanır; görünüm mantığı hiçbir ekrana kopyalanmaz.

## Hedef dışı / istenmeyen

- Supabase Storage bucket/policy: fotoğraf ve arkaplan **yalnızca cihazda** tutulur. `SettingsStore` uzak senkron yaptığı için dosya yolları onunla yazılmaz; doğrudan `SharedPreferences` kullanılır.
- Gerçek zamanlı hatırlatma bildirimi / `AlarmManager` (v1 dışı). Saat alanı bilgi amaçlıdır.
- Müzik tarama kökünü değiştirme: ayarlar sadece **gösterir** (MediaStore tüm cihazı tarar, klasör seçici yok).
- Yeni paket eklemek: görsel seçici (`pickImage`) zaten var.

## Kısıtlar

- `SettingsStore` yalnızca string senkron eder; dosya yolu senkron edilirse diğer cihazda bozuk yol olur.
- Her ekran kendi `Scaffold.backgroundColor`'ını opak çiziyor (ör. `0xFF0D1117`, `0xFF1F1F24`). Üstten tek bir wrapper yetmez: arkaplanın görünmesi için ilgili Scaffold'ların `Colors.transparent` olması gerekir. Bu, ekran başına **tek satırlık** değişikliktir; arkaplan mantığı hâlâ tek dosyada.
- `LocalMusicService` → Kotlin `querySongs`: `MediaStore.Audio.Media`, `IS_MUSIC != 0`, tüm external volume.
- Flutter SDK `C:\flutter\bin\flutter.bat`, PATH'te değil. Testler `flutter test` ile çalışıyor (93 test).

## Yaklaşımlar ve seçim

**Loop Events**
1. Takvim içinde tekrar kayıtları: en az kod ama takvim modeline cadence mantığı karışır, günlük kontrol listesi kaybolur.
2. **Ayrı Loop Events sekmesi (seçildi)**: dikkat dağınıklığı için en net günlük görünüm; alt menü 6 olur. Takvim'de yeni bir tablo/kolon açmak yerine takvimden tarih seçme (`showDatePicker`) kullanılır; `calendar_events` şeması değişmez.
3. Sadece Dashboard kartı: sıkışık, rutin düzenleme zor.

**Arkaplan**
1. Her ekrana ayrı `Container` / `DecorationImage`: kopyalanan kod, istenmeyen.
2. **Tek `AppBackground` bileşeni + `MaterialApp.builder` ile tüm route'ları sarma (seçildi)**: mantık tek dosya; ekranlarda yalnızca opak rengi kaldırma.
3. Native window background: Flutter bunu çizmez, işe yaramaz.

**Ayarlar**
1. 7. alt sekme: kalabalık.
2. **Dashboard dişli ikonu → `Navigator.push` ile Ayarlar ekranı (seçildi)**: ana menü 6'da kalır.

## Tasarım

### Veri

`lib/utils/loop_events.dart` (Flutter bağımlılığı olmayan saf Dart):

- `LoopEvent`: `id`, `name`, `timesPerDay`, `repeat` (`daily` | `everyNDays` | `yearly`), `startDate` (`YYYY-M-D`, takvimden seçilir), `timeOfDay` (opsiyonel `HH:mm`).
- `LoopEventStore`: `SettingsStore` üzerinden tek JSON anahtarı `loop_events` ile kayıt (uzak yedek dahil). Tamamlanmalar `log: {'YYYY-M-D': {eventId: ['ISO timestamp', ...]}}` olarak tutulur — "tarihe entegre" bu kayıttır; kaçıncı tekrar olduğu listeyi sayarak bulunur.
- Saf fonksiyonlar:
  - `isDue(event, today)`: `daily` → her gün; `everyNDays` → `startDate`'den takvim günü farkı `% N == 0` (başlangıç günü 1. gün, dolayısıyla due); `yearly` → `today.month/day == startDate.month/day` (29 Şubat şimdilik 28 Şubat'a düşer).
  - `tap(event, today, now)`: işaret yoksa o güne `now.toIso8601String()` ekler; günlük tekrar sayısı `timesPerDay`'e ulaştıysa **son işareti geri alır** (3/3 → 2/3 → … → 0/3). Sayaç yerine zaman damgaları tutulduğu için geri alma tek satır.
  - Eski günlerin log'u silinmez (geçmiş bakılabilir); bugünün listesi `isDue` ile süzülür.
- `SettingsStore` string olduğu için tüm liste `jsonEncode` ile tek değer. Çakışmada **yerel kazanır** (tek telefon; uzak yalnızca yedek).

Saf cadence/ilerleme mantığı için `test/loop_events_test.dart` (TDD: kırmızı → yeşil): yıllık eşleşme, 2 günde 1, başlangıç günü, geri alma.

### Ekran

```
BUGÜN · 30 Kasım
□ Diş fırçalama        1/3   08:00 · her gün
□ Banyo                0/1   2 günde 1 · 29 Kasım'dan
+ Rutin ekle
```

- Satıra dokununca o gün için zaman damgalı işaret eklenir; 3/3'teyken dokunmak son işareti geri alır.
- Ekleme/düzenleme: `AlertDialog` — ad, günde kaç kez, tekrar şekli, **takvimden tarih seç** (`showDatePicker`), saat (opsiyonel). Seçilen tarih satırda gösterilir.
- Sekme ikonu: `Icons.loop`, label `Loop`. Alt menüye **en sona** eklenir (`loopEventsTab = 5`); mevcut 0–4 indeksleri ve `MainLayoutScreen.goToTab(2/4)` kısayolları değişmez. "Müzik oynatma" düğmesi `playerTab = 3`'e gitmeye devam eder.

### Ayarlar ekranı

- Giriş: Dashboard header'ına `Icons.settings_outlined` `IconButton`.
- Profil: mevcut `user_display_name` + `pickImage` ile seçilen yol; daire avatar (`Image.file`, yoksa baş harf), ad düzenleme.
- Görünüm: `Arkaplan seç` (`pickImage`) / `Kaldır`. Yollar `SharedPreferences` anahtarları `profile_image_path`, `background_image_path`.
- Müzik: `Kaynak: Cihazın tamamı (MediaStore)`, şarkı sayısı ve klasör listesi. Kotlin köprüsüne `getMusicFolders()` eklenir: `IS_MUSIC != 0` sorgusundan `RELATIVE_PATH` distinct + count; Dart tarafı `LocalMusicService.getMusicFolders()`.
- Durum: **müzik okuma izni** (`LocalMusicService.hasPermission()` gerçekte Kotlin `hasAudioPermission()`'u çağırır; `POST_NOTIFICATIONS` için Dart köprüsü yok), Supabase giriş durumu.

### Ortak arkaplan

`lib/widgets/app_background.dart`:

- `AppBackground({required Widget child})`: `Image.file(File(path), fit: BoxFit.cover, errorBuilder → sade renk)` + üstte hafif koyu `Container` (beyaz metin okunur kalsın); dosya yoksa düz `Color(0xFF0D1117)`.
- `MaterialApp.builder` içinde tüm route'ları sarar (tek tanım).
- Ekranlardaki opak `Scaffold.backgroundColor` → `Colors.transparent` (dashboard, notes, calendar, player, career, loop events, settings, login, note_detail, library, playlists, playlist_detail, import). Kartların kendi opak renkleri değişmez, okunabilirlik korunur.
- Check: arkaplan kapalıyken mevcut görünümle kıyasla yalnızca player'larda zemin `0xFF1F1F24` → `0xFF0D1117` olur; kabul edilen küçük görsel fark.

### Kullanıcı kararları (2026-11-30)

- İşaretler tarihe entegre edilecek: sayı değil, tarih/saat damgası tutulur.
- Tekrar aralığı takvimden seçilebilecek; yılda bir kez rutinler de desteklenmeli.
- Sıra olmayan günlerde rutin gizlenir.
- Tasarım onaylandı; plan aşamasına geçilecek.

Builder kontrolünde kalan iki nokta bu dokümanda karara bağlandı: Ayarlar satırı "müzik okuma izni" olarak etiketlenir; uzak/yerel çakışmasında tek telefon senaryosu için yerel kazanır.

## Test / doğrulama

- `flutter test` (yeni cadence testi dahil), `flutter analyze`.
- Debug APK A55'e kurulur; Loop sekmesi, ayarlar, arkaplan ve "Müzik oynatma" düğmesi cihazda kontrol edilir.
- Dosya yolları cihazda kalır; Supabase `music_state` tablosuna yol yazılmaz.
