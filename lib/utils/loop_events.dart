// Tekrarlayan rutinler için saf (Flutter bağımlılığı olmayan) mantık.

import 'dart:convert';

const int loopMaxMinutes = 1435;
const int loopStepMinutes = 5;
const List<int> loopReminderOptions = [60, 30, 10, 5];

const List<String> _monthNames = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

/// Masaüstündeki formatDateKey ile birebir: 'YYYY-M-D' (sıfır dolgusuz).
String loopDateKey(DateTime date) => '${date.year}-${date.month}-${date.day}';

/// Dakikayı prototipteki gibi 'HH:mm' yapar; gece yarısını iki yöne de taşır.
String loopTimeLabel(int minutes) {
  final dayMinute = ((minutes % 1440) + 1440) % 1440;
  return '${(dayMinute ~/ 60).toString().padLeft(2, '0')}:'
      '${(dayMinute % 60).toString().padLeft(2, '0')}';
}

/// [count] tekrar için 5 dakikaya hizalı eşit aralıklı saatler.
List<int> loopDefaultTimes(int count) => List<int>.generate(
      count.clamp(1, 10),
      (i) => (((i + 1) * 1440 / (count + 1) / 5).round() * 5),
    );

bool _sameTimes(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Stepper değişince işaretçi sayısını ayarlar; özel saatleri korur.
List<int> loopResizeTimes(List<int> times, int target) {
  final count = target.clamp(1, 10);
  if (times.length == count) return List<int>.from(times);
  if (times.length < count && _sameTimes(times, loopDefaultTimes(times.length))) {
    return loopDefaultTimes(count);
  }
  final result = List<int>.from(times);
  if (result.length > count) return result.sublist(0, count);
  final defaults = loopDefaultTimes(count);
  while (result.length < count) {
    var next = defaults[result.length];
    var guard = 0;
    while (result.contains(next) && guard++ < 288) {
      next = (next + loopStepMinutes) % 1440;
    }
    result.add(next);
  }
  return result;
}

/// Satır altındaki küçük açıklama: saatler sıralı, 1 gün her gün demek.
String formatLoopEventMeta(LoopEvent event) {
  if (event.interval > 1) {
    return '${event.interval} günde bir · ${_startLabel(event.startDate)}';
  }
  if (event.times.isEmpty) return 'her gün';
  final labels = [...event.times]..sort();
  return '${labels.map(loopTimeLabel).join(' · ')} · her gün';
}

/// Prototipteki canlı önizleme satırı; çipler büyükten küçüğe sıralanır.
String formatReminderPreview(List<int> times, List<int> reminders) {
  if (times.isEmpty || reminders.isEmpty) return '';
  final first = times.first;
  final labels = [...reminders]..sort((a, b) => b.compareTo(a));
  return '${loopTimeLabel(first)} → '
      '${labels.map((m) {
        final at = first - m;
        return '${loopTimeLabel(at)}${at < 0 ? ' (önceki gün)' : ''}';
      }).join(' · ')}';
}

/// Bir gün için tüm (saat × hatırlatma) alarm zamanları.
List<DateTime> loopAlarmTimes(LoopEvent event, DateTime day) {
  final alarms = <DateTime>[];
  for (final time in event.times) {
    final at = DateTime(day.year, day.month, day.day, time ~/ 60, time % 60);
    for (final minutes in event.reminders) {
      alarms.add(at.subtract(Duration(minutes: minutes)));
    }
  }
  return alarms;
}

String _startLabel(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return key;
  final day = int.tryParse(parts[2]);
  final month = int.tryParse(parts[1]);
  if (day == null || month == null || month < 1 || month > 12) return key;
  return "$day ${_monthNames[month - 1]}'tan";
}

String loopReminderLabel(int minutes) => switch (minutes) {
      60 => '1 saat önce',
      30 => '30 dk önce',
      10 => '10 dk önce',
      _ => '5 dk önce',
    };

/// Native alarm köprüsüne gönderilecek, yaklaşan hatırlatmaların listesi.
List<Map<String, dynamic>> loopAlarmPayload(
  LoopEventState state,
  DateTime now,
  int days,
) {
  final alarms = <Map<String, dynamic>>[];
  for (var d = 0; d < days; d++) {
    final day = DateTime(now.year, now.month, now.day).add(Duration(days: d));
    for (final event in state.events) {
      if (!isDue(event, day)) continue;
      for (final time in event.times) {
        final at = DateTime(day.year, day.month, day.day, time ~/ 60, time % 60);
        for (final minutes in event.reminders) {
          final when = at.subtract(Duration(minutes: minutes));
          if (!when.isAfter(now)) continue;
          alarms.add({
            'id': alarms.length + 1,
            'at': when.millisecondsSinceEpoch,
            'title': event.name,
            'text': '${loopTimeLabel(time)} için ${loopReminderLabel(minutes)}',
          });
        }
      }
    }
  }
  return alarms;
}

class LoopEvent {
  final String id;
  final String name;
  final int timesPerDay;
  /// Kaç günde bir: 1 = her gün.
  final int interval;
  final String startDate;
  /// Gece yarısından itibaren dakika (0..1435, 5'er adım).
  final List<int> times;
  /// Kaç dakika önce hatırlatılacak (60/30/10/5).
  final List<int> reminders;

  LoopEvent({
    required this.id,
    required this.name,
    this.timesPerDay = 1,
    this.interval = 1,
    this.startDate = '',
    this.times = const [],
    this.reminders = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'timesPerDay': timesPerDay,
        'interval': interval,
        'startDate': startDate,
        'times': times,
        'reminders': reminders,
      };

  factory LoopEvent.fromJson(Map<String, dynamic> json) {
    // Eski kayıtlar: repeat + everyNDays + tek 'HH:mm' alanı.
    final repeat = (json['repeat'] ?? '').toString();
    final legacyDays = int.tryParse(json['everyNDays']?.toString() ?? '');
    final parsedInterval = int.tryParse(json['interval']?.toString() ?? '');
    final interval = parsedInterval ??
        (repeat == 'everyNDays' ? (legacyDays ?? 2) : 1);

    final raw = json['times'];
    List<int> times;
    if (raw is List) {
      times = raw
          .map((t) => int.tryParse(t.toString()) ?? -1)
          .where((t) => t >= 0 && t <= loopMaxMinutes)
          .toList();
    } else {
      final parts = (json['timeOfDay'] ?? '').toString().split(':');
      final hour = parts.isEmpty ? null : int.tryParse(parts[0]);
      final minute = parts.length > 1 ? int.tryParse(parts[1]) : 0;
      times = (hour != null &&
              minute != null &&
              hour >= 0 &&
              hour < 24 &&
              minute >= 0 &&
              minute < 60)
          ? [hour * 60 + minute]
          : <int>[];
    }

    final reminders = (json['reminders'] as List? ?? const [])
        .map((m) => int.tryParse(m.toString()) ?? -1)
        .where((m) => loopReminderOptions.contains(m))
        .toList();

    return LoopEvent(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      timesPerDay: int.tryParse(json['timesPerDay']?.toString() ?? '') ?? 1,
      interval: interval > 0 ? interval : 1,
      startDate: (json['startDate'] ?? '').toString(),
      times: times,
      reminders: reminders,
    );
  }
}

class LoopEventState {
  final List<LoopEvent> events;
  final Map<String, Map<String, List<String>>> log;

  LoopEventState({this.events = const [], this.log = const {}});

  Map<String, dynamic> toJson() => {
        'events': events.map((e) => e.toJson()).toList(),
        'log': log,
      };

  String toJsonEncode() => jsonEncode(toJson());

  factory LoopEventState.fromJson(Map<String, dynamic> json) {
    final events = (json['events'] as List? ?? const [])
        .map((e) => LoopEvent.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final log = <String, Map<String, List<String>>>{};
    (json['log'] as Map? ?? const {}).forEach((day, ids) {
      final perId = <String, List<String>>{};
      (ids as Map? ?? const {}).forEach((id, stamps) {
        perId[id.toString()] =
            (stamps as List? ?? const []).map((s) => s.toString()).toList();
      });
      log[day.toString()] = perId;
    });
    return LoopEventState(events: events, log: log);
  }
}

/// 'YYYY-M-D' anahtarını takvim günü olarak okur; bozuksa [day]'i kullanır.
DateTime _startDay(String key, DateTime day) {
  final parts = key.split('-');
  if (parts.length != 3) return DateTime.utc(day.year, day.month, day.day);
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) {
    return DateTime.utc(day.year, day.month, day.day);
  }
  return DateTime.utc(y, m, d);
}

bool isDue(LoopEvent event, DateTime day) {
  final start = _startDay(event.startDate, day);
  final diff =
      DateTime.utc(day.year, day.month, day.day).difference(start).inDays;
  if (diff < 0) return false;
  final n = event.interval > 0 ? event.interval : 1;
  return diff % n == 0;
}

int repetitionCount(LoopEventState state, String id, DateTime day) =>
    state.log[loopDateKey(day)]?[id]?.length ?? 0;

/// Günlük işareti ekler; kapasite doluysa son işareti geri alır (saf).
LoopEventState tap(LoopEventState state, String id, DateTime day, DateTime now) {
  final key = loopDateKey(day);
  final dayLog = Map<String, List<String>>.from(state.log[key] ?? const {});
  final stamps = <String>[...dayLog[id] ?? const <String>[]];
  final matches = state.events.where((e) => e.id == id);
  final times = matches.isEmpty ? 1 : matches.first.timesPerDay;

  if (stamps.isEmpty || stamps.length < times) {
    stamps.add(now.toIso8601String());
  } else {
    stamps.removeLast();
  }

  dayLog[id] = stamps;
  final log = Map<String, Map<String, List<String>>>.from(state.log);
  log[key] = dayLog;
  return LoopEventState(events: state.events, log: log);
}
