# Loop rutin: N gün, saat çizgisi ve bildirimler

> **For agentic workers:** REQUIRED SUB-SKILL: executing-plans. Steps use `- [x]` checkboxes.

**Goal:** Rutin formunu verilen Figma prototipine göre "Kaç günde bir?" + çoklu saat çizgisi + çoklu hatırlatma çiplerine çevirmek ve seçilen saatlerden Android alarmı kurmak.

**Architecture:** Saf saat/aralık/hizaplama mantığı `lib/utils/loop_events.dart` içinde kalır; form `loop_events_screen.dart` içinde `StatefulBuilder` + özel `StatefulWidget` çizgi ile güncellenir; alarm işi `MethodChannel('ultimate_mobile/loop_reminders')` üzerinden Kotlin `AlarmManager` + `BroadcastReceiver`'a devredilir.

**Tech Stack:** Flutter/Dart, Kotlin, Android AlarmManager/NotificationManager, SharedPreferences.

**Spec:** `C:\Users\bilal\AppData\Local\Temp\opencode\loop-rutin-ekrani-2\src\App.tsx`

## Global Constraints

- Prototip referansdır: "Her yıl" ve 3'lü "Tekrar şekli" segmenti kaldırılır; yalnızca sayısal "Kaç günde bir?" kalır (1 = her gün).
- Saat çizgisi ve bildirim çipleri N>1 iken de görünür kalır (prototip bölüm 03).
- Saatler 5 dakika adımına yapışır, 0..1435 aralığı; etiketler 12px tabular.
- Hatırlatma seçenekleri sabit: 60 / 30 / 10 / 5 dakika, çoklu seçim, varsayılan boş.
- Renkler: #090909 / #111111 / #161616 / #0c0c0c / #363636, beyaz vurgu, kenar white/%10.
- Eski JSON okunmaya devam eder (`repeat`, `everyNDays`, `timeOfDay`), yeni kayıt `interval`, `times`, `reminders` yazar.
- Android 12+ tam zamanlı alarm izni `SCHEDULE_EXACT_ALARM`; izin yoksa inexact alarm.

## Review Focus

- Geçmiş başlangıçlı N>1 rutininde gün hesabı (negatif gün modu) → `isDue` testi.
- `timesPerDay` azaltılıp artırılınca çizgi işaretçi sayısı ve benzersiz saatler → `loopResizeTimes` testi.
- Gece yarısını geçen hatırlatma (00:15 - 30dk) → önizleme ve alarm zamanı testi.
- Eski veri geçişi (daily + everyNDays:2 + 08:00) → fromJson testi.
- Aynı gün birden çok rutin/hatırlatma çakışması → native request code ayrımı, cihazda kontrol.

## Tasks

### Task 1: Saf model ve yardımcılar

- Modify: `lib/utils/loop_events.dart`
- Test: `test/loop_events_test.dart`

- [x] Yeni API için kırmızı testler yaz: `loopTimeLabel`, `loopDefaultTimes`, `loopResizeTimes`, `formatReminderPreview`, `loopAlarmTimes`, `formatLoopEventMeta`, `isDue`, legacy `fromJson`.
- [x] Testleri çalıştır, fonksiyonlar olmadığı için kırmızı olduğunu gör.
- [x] `LoopEvent` alanlarını `interval`, `times`, `reminders` olarak değiştir; `LoopRepeat` kaldır; legacy JSON dönüşümü ekle.
- [x] Yardımcıları uygula; testleri yeşile çevir.
- [x] Commit.

### Task 2: Form ve saat çizgisi

- Modify: `lib/screens/loop_events_screen.dart`
- Test: `test/screens/loop_events_screen_test.dart`

- [x] Sheet'te "Kaç günde bir?", "Saatler", "Bildirim", 4 çip ve sürükleme sonrası etiket için kırmızı widget testleri yaz.
- [x] "Tekrar şekli" segmentini kaldır; sayısal alan + takvim yan yana; stepper her zaman görünür.
- [x] `_Timeline` widget'ı: 24s çizgi, 5dk snap, 48dp dokunma, 44px lane çakışması, canlı etiket.
- [x] Çoklu çip + önizleme satırı; kaydederken `times`/`reminders`/`interval` yaz.
- [x] Testleri yeşile çevir.
- [x] Commit.

### Task 3: Android hatırlatmaları

- Create: `android/.../LoopReminder.kt`, `android/.../LoopReminderReceiver.kt`, `lib/services/loop_reminders.dart`
- Modify: `AndroidManifest.xml`, `MainActivity.kt`, `loop_events_screen.dart`

- [x] Dart servis sözleşmesi: `replace(List<Map>)`, `canSchedule()`, `requestPermission()`.
- [x] Kotlin `AlarmManager` köprüsü + receiver + bildirim kanalı; izin yoksa inexact fallback.
- [x] Kaydet/sil/load sonrası alarm listesini yenile.
- [x] `flutter analyze` + `flutter test` + release APK + cihazda doğrulama.
- [x] Commit.
