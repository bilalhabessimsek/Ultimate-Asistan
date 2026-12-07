# Loop Events, Ayarlar ve Ortak Arkaplan Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Loop Events sekmesi, dolu Ayarlar ekranı ve tüm ekranlarda tek dosyadan yönetilen arkaplanı eklemek.

**Architecture:** Saf Dart cadence/işaret mantığı `lib/utils/loop_events.dart`'ta durur; durum `SettingsStore`'un tek JSON anahtarında tutulur. Yeni 6. sekme ve Dashboard'dan açılan Ayarlar ekranı mevcut stilleri kullanır. Arkaplan `AppBackground` bileşeninde tek yerde yönetilir, `MaterialApp.builder` ile tüm route'lara uygulanır; ekran Scaffold'ları şeffaf yapılır.

**Tech Stack:** Flutter/Dart, shared_preferences, Supabase (`SettingsStore`, `calendar_events` değişmez), Android Kotlin MediaStore köprüsü.

**Spec:** `docs/superpowers/specs/2026-11-30-loop-events-settings-background-design.md`

## Global Constraints

- Flutter SDK: `C:\flutter\bin\flutter.bat` (PATH'te değil). Komutlar proje kökünde çalıştırılır.
- Yeni bağımlılık eklenmez. Görsel seçici: `FileIo.pickImage()` (yerel dosya yolu döner).
- Tarih anahtarı biçimi: `YYYY-M-D`, sıfır dolgusuz (`formatDateKey`, `calendar_screen.dart:36`).
- Fotoğraf/arkaplan yolları yalnızca `SharedPreferences`'ta; `SettingsStore`/Supabase'e yol yazılmaz.
- Mevcut alt menü indeksleri değişmez: Dashboard 0, Notlar 1, Takvim 2, Player 3 (`playerTab`), Kariyer 4. Loop Events 5.
- Depoda kullanıcıya ait birçok değişiklik var: **asla `git add -A` / `git commit -a` kullanma**; her commit yalnızca o görevin dosyalarını içerir.
- Tüm testler: `C:\flutter\bin\flutter.bat test`; analiz: `C:\flutter\bin\flutter.bat analyze`.

## Review Focus

- **3/3'teki rutine 4. kez basmak 4 işaret açmamalı** → Task 1 testinde `tap` son zaman damgasını geri alır.
- **Yılda bir rutin 28 Şubat'ta görünmeli/29 Şubat'ta kaybolmamalı** → Task 1 testinde `yearly` + 28/29 Şubat.
- **Sıra olmayan gün gizlenmeli** → Task 1 testinde `isDue == false` olan gün listede yok.
- **Geçersiz/ silinmiş arkaplan dosyası uygulamayı çökertmemeli** → Task 5 widget testinde `errorBuilder` sade renge düşer.
- **Ses izni yokken Ayarlar çökmemeli** → Task 4 Dart tarafı `PlatformException` yakalar, "İzin verilmedi" gösterir.
- **Uzak ayar yerelin üstüne yazmamalı** → Task 2 `mergeLoopState` testi yerel JSON'u korur.

---

### Task 1: Saf Loop Events mantığı ve testleri

**Files:**
- Create: `lib/utils/loop_events.dart`
- Create: `test/loop_events_test.dart`

**Interfaces:**
- Produces: `enum LoopRepeat { daily, everyNDays, yearly }`; `class LoopEvent { id, name, timesPerDay, repeat, startDate, timeOfDay, toJson(), factory fromJson(Map) }`; `class LoopEventState { List<LoopEvent> events, Map<String, Map<String, List<String>>> log, toJson(), factory fromJson(Map) }`; `String loopDateKey(DateTime)`; `bool isDue(LoopEvent, DateTime)`; `int repetitionCount(LoopEventState, String id, DateTime)`; `LoopEventState tap(LoopEventState, String id, DateTime day, DateTime now)`.

- [ ] **Step 1: Kırmızı testleri yaz** (`test/loop_events_test.dart`)

```dart
test('günde 3 rutin 3/3 sonrası son işareti geri alır', () {
  final s = LoopEventState(events: [
    LoopEvent(id: 'a', name: 'Diş', timesPerDay: 3, repeat: LoopRepeat.daily,
        startDate: '2026-11-30'),
  ]);
  var state = s;
  for (final hour in [8, 9, 10]) {
    state = tap(state, 'a', DateTime(2026, 11, 30, hour), DateTime(2026, 11, 30, hour));
  }
  expect(repetitionCount(state, 'a', DateTime(2026, 11, 30)), 3);
  state = tap(state, 'a', DateTime(2026, 11, 30, 11), DateTime(2026, 11, 30, 11));
  expect(repetitionCount(state, 'a', DateTime(2026, 11, 30)), 2);
  expect(state.log['2026-11-30']!['a']!.last, '2026-11-30T10:00:00.000');
});

test('2 günde 1 başlangıç günü ve 2. gün açık, 3. gün kapalı', () {
  final e = LoopEvent(id: 'b', name: 'Banyo', timesPerDay: 1,
      repeat: LoopRepeat.everyNDays, startDate: '2026-11-30');
  expect(isDue(e, DateTime(2026, 11, 30)), isTrue);
  expect(isDue(e, DateTime(2026, 12, 1)), isFalse);
  expect(isDue(e, DateTime(2026, 12, 2)), isTrue);
  expect(isDue(e, DateTime(2026, 12, 4)), isTrue);
});

test('yıllık rutin 29 Şubat tanımı 28 Şubatta görünür', () {
  final e = LoopEvent(id: 'c', name: 'Yıllık', timesPerDay: 1,
      repeat: LoopRepeat.yearly, startDate: '2024-2-29');
  expect(isDue(e, DateTime(2026, 2, 28)), isTrue);
  expect(isDue(e, DateTime(2026, 3, 1)), isFalse);
});

test('log günleri ayrı tutulur', () {
  var state = LoopEventState(events: const [], log: {});
  state = tap(state, 'x', DateTime(2026, 11, 30), DateTime(2026, 11, 30, 8));
  state = tap(state, 'x', DateTime(2026, 12, 1), DateTime(2026, 12, 1, 8));
  expect(state.log.keys, containsAll(['2026-11-30', '2026-12-1']));
  expect(repetitionCount(state, 'x', DateTime(2026, 11, 30)), 1);
});
```

- [ ] **Step 2: Kırmızıyı doğrula**

Run: `C:\flutter\bin\flutter.bat test test/loop_events_test.dart`
Expected: FAIL — `LoopEvent` / `tap` tanımsız.

- [ ] **Step 3: Modeli ve saf fonksiyonları uygula**

`lib/utils/loop_events.dart`: `loopDateKey` `calendar_screen.dart`'taki `formatDateKey` ile aynı biçimi üretir (Flutter importu olmadan, tek satır). `log[dateKey][id]` liste olarak ISO zaman damgaları tutar. `tap`: gün anahtarında o id için liste yoksa `[now.toIso8601String()]`; liste uzunluğu `timesPerDay`'den küçükse ekle, eşitse `removeLast()`. `isDue`: `daily` → true; `everyNDays` → `startDate`'den takvim günü farkı `% N` (N = kaç günde bir; `LoopEvent` içinde `everyNDays` alanı da tutulur, varsayılan 2); `yearly` → ay/gün eşleşmesi, 29 Şubat için 28 Şubat. `LoopEventState.fromJson` eksik alanlarda güvenli varsayılan kullanır.

- [ ] **Step 4: Testleri yeşile çevir**

Run: `C:\flutter\bin\flutter.bat test test/loop_events_test.dart`
Expected: 4 test PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/utils/loop_events.dart test/loop_events_test.dart
git commit -m "feat: add pure loop event cadence and completion logic"
```

---

### Task 2: Loop Events durum deposu

**Files:**
- Create: `lib/utils/loop_event_store.dart`
- Create: `test/loop_event_store_test.dart`

**Interfaces:**
- Consumes: `LoopEventState` (Task 1).
- Produces: `LoopEventState mergeLoopState(String localJson, String remoteJson)`; `class LoopEventStore { Future<LoopEventState> load(); Future<void> save(LoopEventState state); }` — depo `SettingsStore` anahtarı `loop_events`.

- [ ] **Step 1: Kırmızı test** (`test/loop_event_store_test.dart`)

```dart
test('yerel JSON doluysa uzak JSON uygulanmaz', () {
  final local = LoopEventState(events: [
    LoopEvent(id: 'yerel', name: 'Diş', timesPerDay: 3,
        repeat: LoopRepeat.daily, startDate: '2026-11-30'),
  ]);
  final remote = LoopEventState(events: [
    LoopEvent(id: 'uzak', name: 'Banyo', timesPerDay: 1,
        repeat: LoopRepeat.daily, startDate: '2026-11-1'),
  ]);
  expect(mergeLoopState(local.toJsonEncode(), remote.toJsonEncode()).events.single.id, 'yerel');
  expect(mergeLoopState('', remote.toJsonEncode()).events.single.id, 'uzak');
});
```
(`toJsonEncode()` yardımcı olarak `LoopEventState` içinde `jsonEncode(toJson())` döner; Task 1'e eklenir.)

- [ ] **Step 2: Kırmızıyı doğrula**

Run: `C:\flutter\bin\flutter.bat test test/loop_event_store_test.dart`
Expected: FAIL — `mergeLoopState` tanımsız.

- [ ] **Step 3: Depoyu uygula**

`mergeLoopState`: yerel JSON boş değilse `LoopEventState.fromJson(local)`, değilse uzak. `LoopEventStore.load`: `SettingsStore.getLocal('loop_events')` + `SettingsStore.get('loop_events')` ile `mergeLoopState`. `save`: `SettingsStore.setAll({'loop_events': jsonEncode(state.toJson())})`.

- [ ] **Step 4: Testleri yeşile çevir**

Run: `C:\flutter\bin\flutter.bat test test/loop_event_store_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/utils/loop_event_store.dart test/loop_event_store_test.dart lib/utils/loop_events.dart
git commit -m "feat: persist loop events with local-authoritative settings sync"
```

---

### Task 3: Loop Events sekmesi ve alt menü entegrasyonu

**Files:**
- Create: `lib/screens/loop_events_screen.dart`
- Modify: `lib/main.dart:7-13` (import), `:226-232` (`_screens`), `:185-196` (`loopEventsTab`), `:326-337` (`BottomNavigationBarItem`)

**Interfaces:**
- Consumes: `LoopEventStore.load/save`, `LoopEvent`, `isDue`, `repetitionCount`, `tap` (Task 1–2), `formatDateKey` (`calendar_screen.dart`).
- Produces: `const LoopEventsScreen()`, `MainLayoutScreen.loopEventsTab = 5`.

- [ ] **Step 1: Ekranı uygula**

`LoopEventsScreen` stateful: `initState` → `LoopEventStore.load()`, bugünün tarihini `DateTime.now()` ile alır. Gövde: `Scaffold(backgroundColor: Colors.transparent, body: SafeArea(SingleChildScrollView(...)))`. Başlık `BUGÜN · <tarih>`, sadece `isDue(event, today)` olanlar listelenir; her satır `repetitionCount` gösterir (`1/3`), dokununca `tap` + `store.save` + `setState`. Satır tamamlandığında `TextDecoration.lineThrough`. `+ Rutin ekle` → `AlertDialog`: ad, günde kaç kez (1–10), tekrar (Dropdown: her gün / N günde bir / her yıl), N günde bir seçilirse `everyNDays` sayı alanı (varsayılan 2), `showDatePicker` ile başlangıç tarihi, opsiyonel saat metni (`HH:mm`). Kayıt → yeni `LoopEvent` (id = microsecondsSinceEpoch) listeye eklenir, kaydedilir. Düzenleme/silme: satırın uzun basmasıyla aynı dialog + "Sil" butonu.

- [ ] **Step 2: Alt menüye ekle**

`main.dart`: import ekle; `static const int loopEventsTab = 5;`; `_screens` listesine sona `const LoopEventsScreen()`; `items` listesine sona `BottomNavigationBarItem(icon: Icon(Icons.loop), label: 'Loop')`. Mevcut 0–4 indekslerine dokunma.

- [ ] **Step 3: Doğrula**

Run: `C:\flutter\bin\flutter.bat analyze`
Expected: `No issues found`.

- [ ] **Step 4: Commit**

```bash
git add lib/screens/loop_events_screen.dart lib/main.dart
git commit -m "feat: add Loop Events tab with per-repetition ticks"
```

---

### Task 4: Müzik klasörleri köprüsü

**Files:**
- Modify: `android/app/src/main/kotlin/com/bilalhabessimsek/ultimate_mobile/MainActivity.kt:237-253`, `:1325` öncesi
- Modify: `lib/services/local_music.dart:101-184`
- Modify: `test/local_music_test.dart`

**Interfaces:**
- Consumes: `hasAudioPermission()`, `audioCollection()`, `runAsync` (mevcut Kotlin yardımcıları).
- Produces: `class MusicFolder { String path; int count; factory fromMap(Map) }`; `Future<List<MusicFolder>> LocalMusicService.getMusicFolders()`; MethodChannel metodu `getMusicFolders`.

- [ ] **Step 1: Kırmızı test** (`test/local_music_test.dart`)

```dart
test('MusicFolder.fromMap yol ve sayıyı okur', () {
  final f = MusicFolder.fromMap({'path': 'Music/', 'count': 12});
  expect(f.path, 'Music/');
  expect(f.count, 12);
});
```

- [ ] **Step 2: Kırmızıyı doğrula**

Run: `C:\flutter\bin\flutter.bat test test/local_music_test.dart`
Expected: FAIL — `MusicFolder` tanımsız.

- [ ] **Step 3: Kotlin ve Dart'ı uygula**

Kotlin: `"getMusicFolders"` case → izin yoksa `result.error("no_permission", ...)`, varsa `runAsync(result, "folders_failed") { queryMusicFolders() }`. `queryMusicFolders()`: `audioCollection()` üzerinde `IS_MUSIC != 0`, `RELATIVE_PATH` (Q altında `DATA`) kolonunu oku, boş değerleri `''` (kök) say, `path → count` `LinkedHashMap` ile topla, `mapOf("path" to path, "count" to count)` listesi döner. Dart: `getMusicFolders()` `invokeMethod<List<dynamic>>('getMusicFolders')`, `PlatformException`/`MissingPluginException` → boş liste (mevcut `querySongs` deseni).

- [ ] **Step 4: Testi yeşile çevir**

Run: `C:\flutter\bin\flutter.bat test test/local_music_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add android/app/src/main/kotlin/com/bilalhabessimsek/ultimate_mobile/MainActivity.kt lib/services/local_music.dart test/local_music_test.dart
git commit -m "feat: expose MediaStore music folders to settings"
```

---

### Task 6: Ayarlar ekranı ve Dashboard girişi

**Files:**
- Create: `lib/screens/settings_screen.dart`
- Modify: `lib/screens/dashboard_screen.dart:1-12` (import), `:502-566` (üçüncü 50×50 düğme)
- Modify: `lib/screens/settings_screen.dart` ana `Scaffold.backgroundColor` → `Colors.transparent`

**Interfaces:**
- Consumes: `FileIo.pickImage()`, `LocalMusicService.hasPermission()/getMusicFolders()`, `AppBackground.setPath()` (Task 5), `user_display_name` SharedPreferences anahtarı.
- Produces: `const SettingsScreen()`.

- [ ] **Step 1: Ayarlar ekranını uygula**

`Scaffold(backgroundColor: Colors.transparent, body: SafeArea(SingleChildScrollView(...)))`; mevcut koyu kart stili (`Color(0xFF161B22)`, `Border.all(Colors.white12)`, `BorderRadius.circular(20)`). Bölümler:
  1. **Profil**: daire avatar (`Image.file(File(path))`, yol yoksa baş harf), `pickImage` → `SharedPreferences.setString('profile_image_path', path)` + `setState`; ad düzenleme (`user_display_name`, büyük harf, Dashboard ile aynı anahtar).
  2. **Görünüm**: `Arkaplan seç` → `pickImage` → `AppBackground.setPath(path)`; `Kaldır` → `AppBackground.setPath(null)`.
  3. **Müzik**: sabit satır `Kaynak: Cihazın tamamı (MediaStore)`, `getMusicFolders()` listesi `klasör — N parça`, toplam parça sayısı; `hasPermission() == false` ise `Ses izni verilmedi` metni ve istisna yakalanır.
  4. **Durum**: `Supabase.instance.client.auth.currentUser != null` → `Senkron açık/kapalı`.

- [ ] **Step 2: Dashboard girişini ekle**

`dashboard_screen.dart` üstteki ikon `Row`'una (`:502-566`) mevcut 50×50 kutu stiliyle `Icons.settings_outlined` `GestureDetector` ekle; `onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()))`. Diğer iki düğmeye dokunma.

- [ ] **Step 3: Doğrula**

Run: `C:\flutter\bin\flutter.bat analyze`
Expected: `No issues found`.

- [ ] **Step 4: Commit**

```bash
git add lib/screens/settings_screen.dart lib/screens/dashboard_screen.dart
git commit -m "feat: add settings screen with profile, background and music scan info"
```

---

### Task 5: Tek dosyadan ortak arkaplan

**Files:**
- Create: `lib/widgets/app_background.dart`
- Create: `test/widgets/app_background_test.dart`
- Modify: `lib/main.dart:1-6`, `:94-125`, `:173-179`
- Modify: şu dosyalarda yalnızca ana `Scaffold` satırı: `lib/screens/dashboard_screen.dart:436`, `notes_screen.dart:241`, `calendar_screen.dart:329`, `player_screen.dart:144`, `career_screen.dart:390`, `login_screen.dart:119`, `note_detail_screen.dart:120`, `library_screen.dart:119`, `playlists_screen.dart:175`, `playlist_detail_screen.dart:192`, `import_screen.dart:234`, `loop_events_screen.dart` (`settings_screen.dart` Task 6'da şeffaf yapılır).

**Interfaces:**
- Consumes: `SharedPreferences` `background_image_path`.
- Produces: `class AppBackground extends StatefulWidget { const AppBackground({super.key, required this.child}); static Future<void> load(); static Future<void> setPath(String? path); }`.

- [ ] **Step 1: Kırmızı widget testi** (`test/widgets/app_background_test.dart`, `package:shared_preferences/shared_preferences.dart` importu dahil)

```dart
testWidgets('olmayan dosya yolu çökmez, düz renk gösterir', (tester) async {
  SharedPreferences.setMockInitialValues({});
  await AppBackground.setPath('/yok/boyle/bir/dosya.jpg');
  await tester.pumpWidget(const MaterialApp(home: AppBackground(child: SizedBox())));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  expect(find.byType(AppBackground), findsOneWidget);
});
```

- [ ] **Step 2: Kırmızıyı doğrula**

Run: `C:\flutter\bin\flutter.bat test test/widgets/app_background_test.dart`
Expected: FAIL — `AppBackground` tanımsız.

- [ ] **Step 3: Bileşeni uygula**

`AppBackground`: statik `ValueNotifier<String?> path`; `load()` prefs'ten okur; `setPath()` yazar + notifier'ı günceller. `build`: `ValueListenableBuilder` → `Stack` (almada `ColoredBox(0xFF0D1117)` + varsa `Image.file(File(path), fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink())` + hafif koyu scrim `Colors.black54` Opacity 0.25 + `child`). `errorBuilder` sayesinde bozuk yol çökmez.

- [ ] **Step 4: Tüm ekranlara tek noktadan bağla**

`main.dart`: `AppBackground.load()` çağrısını `main()` içinde `WidgetsFlutterBinding.ensureInitialized()` sonrasına ekle; `MaterialApp.builder: (context, child) => AppBackground(child: child ?? const SizedBox.shrink())`; `_AuthGateState.build` içindeki yükleme `Scaffold` satırını şeffaf yap. Yukarıdaki dosya listesindeki ana `Scaffold.backgroundColor` değerlerini `Colors.transparent` yap (kart renklerine dokunma).

- [ ] **Step 5: Testi yeşile çevir**

Run: `C:\flutter\bin\flutter.bat test test/widgets/app_background_test.dart`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add lib/widgets/app_background.dart test/widgets/app_background_test.dart lib/main.dart lib/screens/dashboard_screen.dart lib/screens/notes_screen.dart lib/screens/calendar_screen.dart lib/screens/player_screen.dart lib/screens/career_screen.dart lib/screens/login_screen.dart lib/screens/note_detail_screen.dart lib/screens/library_screen.dart lib/screens/playlists_screen.dart lib/screens/playlist_detail_screen.dart lib/screens/import_screen.dart lib/screens/loop_events_screen.dart
git commit -m "feat: apply one shared background to every screen"
```

---

### Task 7: Tam doğrulama ve cihaz kontrolü

**Files:** Değişiklik yok (yalnızca doğrulama).

- [ ] **Step 1: Statik ve birim testleri**

Run: `C:\flutter\bin\flutter.bat analyze` → `No issues found`.
Run: `C:\flutter\bin\flutter.bat test` → tüm testler PASS (mevcut 93 + yenileri).

- [ ] **Step 2: APK ve kurulum**

Run: `C:\flutter\bin\flutter.bat build apk --debug`
Run: `adb install -r build\app\outputs\flutter-apk\app-debug.apk`
Expected: `Success`.

- [ ] **Step 3: Cihaz kontrolü (A55)**

`adb shell am force-stop com.bilalhabessimsek.ultimate_mobile`, uygulamayı aç:
  1. Alt menüde 6. sekme **Loop** var; rutin ekle → tarih seç → 1/3 → 2/3 → 3/3 → geri 2/3.
  2. Dashboard dişli ikonu Ayarlar'ı açar; fotoğraf seç, arkaplan seç → tüm sekmelerde görünür; `Kaldır` → düz renk döner.
  3. Ayarlar'da müzik klasörleri ve toplam parça sayısı görünür.
  4. Bildirim panelindeki **Müzik oynatma** düğmesi Player sekmesine geçer (önceki düzeltme bozulmadı).

- [ ] **Step 4: Kablosuz ADB'yi kapat**

Run: `adb usb`
Expected: cihaz USB moduna döner.
