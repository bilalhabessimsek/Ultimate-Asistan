import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Yerel damga yoksa eski kurulum kabul edilir ve yerel kazanır (karar #9).
/// Uzak damga yoksa da uzak daha yeni sayılamayacağı için yerel korunur.
bool shouldAcceptRemoteSetting(DateTime? localStamp, DateTime? remoteStamp) {
  if (localStamp == null || remoteStamp == null) return false;
  return !localStamp.isAfter(remoteStamp);
}

DateTime? parseSettingStamp(dynamic raw) {
  if (raw == null) return null;
  try {
    return DateTime.parse(raw.toString());
  } catch (_) {
    return null;
  }
}

/// Basit anahtar/değer ayar deposu.
///
/// Öncelik sırası:
///   1. Supabase `music_state` tablosu (cihazlar arası senkron).
///   2. Yerel `shared_preferences` (çevrimdışı / tablo erişilemezse yedek).
///
/// Böylece Supabase'e erişim olmasa bile ayarlar kaybolmaz ve ekrana
/// hata basılmaz.
class SettingsStore {
  static const String _localPrefix = 'setting_';
  static const String _localStampPrefix = 'setting_updated_at_';

  Future<String> get(String key) async {
    final localValue = await _loadLocal(key);
    final localStamp = await _loadStamp(key);
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser != null) {
        final row = await client
            .from('music_state')
            .select('value, updated_at')
            .eq('key', key)
            .maybeSingle();
        if (row != null) {
          final remoteStamp = parseSettingStamp(row['updated_at']);
          if (shouldAcceptRemoteSetting(localStamp, remoteStamp)) {
            final value = row['value'];
            final text = value is String ? value : value?.toString();
            if (text != null && text.isNotEmpty) {
              await _saveLocal(key, text);
              await _saveStamp(key, remoteStamp!);
              return text;
            }
          } else if (localValue.isNotEmpty && row['value'] != null) {
            // Yerel daha yeni (veya damgasız eski kurulum): yereli koru ve
            // aynı değeri yeni damgayla yukarı gönder.
            await setAll({key: localValue});
            return localValue;
          }
        }
      }
    } catch (err) {
      debugPrint('Ayar uzaktan okunamadı ($key): $err');
    }
    return localValue;
  }

  /// Yalnızca yerel değeri okur. CV senkronunda bulut ve yerel değerleri
  /// karşılaştırmak için kullanılır.
  Future<String> getLocal(String key) => _loadLocal(key);

  /// Değerleri yalnızca cihaza yazar; ağ isteği yapmaz.
  Future<void> setAllLocal(Map<String, String> values) async {
    final now = DateTime.now().toUtc();
    for (final entry in values.entries) {
      await _saveLocal(entry.key, entry.value);
      await _saveStamp(entry.key, now);
    }
  }

  /// Tüm anahtarları kaydeder. Uzak senkron başarılıysa `true` döner.
  Future<bool> setAll(Map<String, String> values) async {
    final now = DateTime.now().toUtc();
    for (final entry in values.entries) {
      await _saveLocal(entry.key, entry.value);
      await _saveStamp(entry.key, now);
    }

    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) return false;

      final stamp = now.toIso8601String();
      final rows = values.entries
          .map((e) => {
                'user_id': user.id,
                'key': e.key,
                'value': e.value,
                'updated_at': stamp,
              })
          .toList();

      await client.from('music_state').upsert(rows, onConflict: 'user_id,key');
      return true;
    } catch (err) {
      debugPrint('Ayar uzaktan kaydedilemedi: $err');
      return false;
    }
  }

  Future<String> _loadLocal(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('$_localPrefix$key') ?? '';
    } catch (err) {
      debugPrint('Ayar yerelden okunamadı ($key): $err');
      return '';
    }
  }

  Future<void> _saveLocal(String key, String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_localPrefix$key', value);
    } catch (err) {
      debugPrint('Ayar yerele kaydedilemedi ($key): $err');
    }
  }

  Future<DateTime?> _loadStamp(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return parseSettingStamp(prefs.getString('$_localStampPrefix$key'));
    } catch (err) {
      debugPrint('Ayar damgası yerelden okunamadı ($key): $err');
      return null;
    }
  }

  Future<void> _saveStamp(String key, DateTime stamp) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          '$_localStampPrefix$key', stamp.toUtc().toIso8601String());
    } catch (err) {
      debugPrint('Ayar damgası yerele kaydedilemedi ($key): $err');
    }
  }
}
