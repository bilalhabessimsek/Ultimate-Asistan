// Tekrarlayan rutinler için saf (Flutter bağımlılığı olmayan) mantık.

import 'dart:convert';

enum LoopRepeat { daily, everyNDays, yearly }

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

/// Satır altındaki küçük açıklama: saat boşsa yalnızca tekrar bilgisi.
String formatLoopEventMeta(LoopEvent event) {
  final prefix = event.timeOfDay.isEmpty ? '' : '${event.timeOfDay} · ';
  switch (event.repeat) {
    case LoopRepeat.daily:
      return '${prefix}her gün';
    case LoopRepeat.everyNDays:
      return '$prefix${event.everyNDays} günde 1 · ${_startLabel(event.startDate)}';
    case LoopRepeat.yearly:
      return '${prefix}her yıl · ${_startLabel(event.startDate)}';
  }
}

String _startLabel(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return key;
  final day = int.tryParse(parts[2]);
  final month = int.tryParse(parts[1]);
  if (day == null || month == null || month < 1 || month > 12) return key;
  return "$day ${_monthNames[month - 1]}'tan";
}

class LoopEvent {
  final String id;
  final String name;
  final int timesPerDay;
  final LoopRepeat repeat;
  final String startDate;
  final String timeOfDay;
  final int everyNDays;

  LoopEvent({
    required this.id,
    required this.name,
    this.timesPerDay = 1,
    this.repeat = LoopRepeat.daily,
    this.startDate = '',
    this.timeOfDay = '',
    this.everyNDays = 2,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'timesPerDay': timesPerDay,
        'repeat': repeat.name,
        'startDate': startDate,
        'timeOfDay': timeOfDay,
        'everyNDays': everyNDays,
      };

  factory LoopEvent.fromJson(Map<String, dynamic> json) => LoopEvent(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        timesPerDay: int.tryParse(json['timesPerDay']?.toString() ?? '') ?? 1,
        repeat: LoopRepeat.values.firstWhere(
          (r) => r.name == json['repeat'],
          orElse: () => LoopRepeat.daily,
        ),
        startDate: (json['startDate'] ?? '').toString(),
        timeOfDay: (json['timeOfDay'] ?? '').toString(),
        everyNDays: int.tryParse(json['everyNDays']?.toString() ?? '') ?? 2,
      );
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
  switch (event.repeat) {
    case LoopRepeat.daily:
      return true;
    case LoopRepeat.everyNDays:
      final start = _startDay(event.startDate, day);
      final diff =
          DateTime.utc(day.year, day.month, day.day).difference(start).inDays;
      final n = event.everyNDays > 0 ? event.everyNDays : 2;
      return diff % n == 0;
    case LoopRepeat.yearly:
      final start = _startDay(event.startDate, day);
      if (start.month == 2 && start.day == 29) {
        return day.month == 2 && (day.day == 28 || day.day == 29);
      }
      return start.month == day.month && start.day == day.day;
  }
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
