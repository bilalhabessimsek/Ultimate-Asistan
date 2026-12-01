import 'package:flutter_test/flutter_test.dart';

import 'package:ultimate_mobile/utils/loop_events.dart';

void main() {
  test('günde 3 rutin 3/3 sonrası son işareti geri alır', () {
    final s = LoopEventState(events: [
      LoopEvent(
        id: 'a',
        name: 'Diş',
        timesPerDay: 3,
        startDate: '2026-11-30',
      ),
    ]);
    var state = s;
    for (final hour in [8, 9, 10]) {
      state = tap(
        state,
        'a',
        DateTime(2026, 11, 30, hour),
        DateTime(2026, 11, 30, hour),
      );
    }
    expect(repetitionCount(state, 'a', DateTime(2026, 11, 30)), 3);
    state = tap(
      state,
      'a',
      DateTime(2026, 11, 30, 11),
      DateTime(2026, 11, 30, 11),
    );
    expect(repetitionCount(state, 'a', DateTime(2026, 11, 30)), 2);
    expect(state.log['2026-11-30']!['a']!.last, '2026-11-30T09:00:00.000');
  });

  test('2 günde 1 başlangıç günü ve 2. gün açık, 3. gün kapalı', () {
    final e = LoopEvent(
      id: 'b',
      name: 'Banyo',
      interval: 2,
      startDate: '2026-11-30',
    );
    expect(isDue(e, DateTime(2026, 11, 30)), isTrue);
    expect(isDue(e, DateTime(2026, 12, 1)), isFalse);
    expect(isDue(e, DateTime(2026, 12, 2)), isTrue);
    expect(isDue(e, DateTime(2026, 12, 4)), isTrue);
  });

  test('başlangıç tarihi gelecekteyse rutin o gün görünmez', () {
    final e = LoopEvent(
      id: 'b',
      name: 'Banyo',
      interval: 1,
      startDate: '2026-12-3',
    );
    expect(isDue(e, DateTime(2026, 12, 2)), isFalse);
    expect(isDue(e, DateTime(2026, 12, 3)), isTrue);
  });

  test('log günleri ayrı tutulur', () {
    var state = LoopEventState(events: const [], log: {});
    state = tap(state, 'x', DateTime(2026, 11, 30), DateTime(2026, 11, 30, 8));
    state = tap(state, 'x', DateTime(2026, 12, 1), DateTime(2026, 12, 1, 8));
    expect(state.log.keys, containsAll(['2026-11-30', '2026-12-1']));
    expect(repetitionCount(state, 'x', DateTime(2026, 11, 30)), 1);
  });

  test('loopTimeLabel gece yarısını iki yöne de taşır', () {
    expect(loopTimeLabel(0), '00:00');
    expect(loopTimeLabel(420), '07:00');
    expect(loopTimeLabel(1435), '23:55');
    expect(loopTimeLabel(-5), '23:55');
    expect(loopTimeLabel(1445), '00:05');
  });

  test('loopDefaultTimes eşit aralıklı ve 5 dakikaya hizalıdır', () {
    expect(loopDefaultTimes(1), [720]);
    expect(loopDefaultTimes(2), [480, 960]);
    expect(loopDefaultTimes(3), [360, 720, 1080]);
  });

  test('loopResizeTimes varsayılan saatleri yeni sayıya yeniden dağıtır', () {
    expect(loopResizeTimes([720], 3), [360, 720, 1080]);
  });

  test('loopResizeTimes özel saatleri korur ve benzersiz saat ekler', () {
    expect(loopResizeTimes([420, 720, 1080], 4), [420, 720, 1080, 1150]);
    expect(loopResizeTimes([420, 720, 1080], 2), [420, 720]);
  });

  test('formatReminderPreview çipleri büyükten küçüğe sıralar', () {
    expect(
      formatReminderPreview([420], [5, 60, 10, 30]),
      '07:00 → 06:00 · 06:30 · 06:50 · 06:55',
    );
  });

  test('formatReminderPreview önceki güne taşan saati işaretler', () {
    expect(
      formatReminderPreview([15], [30]),
      '00:15 → 23:45 (önceki gün)',
    );
  });

  test('loopAlarmTimes her saat için tüm hatırlatmaları üretir', () {
    final e = LoopEvent(
      id: 'a',
      name: 'Diş',
      times: [420],
      reminders: [60, 30],
    );
    final alarms = loopAlarmTimes(e, DateTime(2026, 12, 1));
    expect(
      alarms.map((d) => '${d.day}:${d.hour}:${d.minute}').toList(),
      ['1:6:0', '1:6:30'],
    );
  });

  test('loopAlarmTimes gece yarısını önceki güne taşır', () {
    final e = LoopEvent(
      id: 'a',
      name: 'Su',
      times: [15],
      reminders: [30],
    );
    final alarms = loopAlarmTimes(e, DateTime(2026, 12, 1));
    expect(alarms.single, DateTime(2026, 11, 30, 23, 45));
  });

  test('meta 1 günde bir saatleri sıralayıp her günü gösterir', () {
    final e = LoopEvent(
      id: 'a',
      name: 'Dişlerini fırçala',
      interval: 1,
      times: [1200, 420, 810],
    );
    expect(formatLoopEventMeta(e), '07:00 · 13:30 · 20:00 · her gün');
  });

  test('meta 2 günde bir aralık ve başlangıcı gösterir', () {
    final e = LoopEvent(
      id: 'b',
      name: 'Duş al',
      interval: 2,
      startDate: '2026-12-1',
    );
    expect(formatLoopEventMeta(e), "2 günde bir · 1 Aralık'tan");
  });

  test('eski günlük JSON saat ve aralığı yeni alana taşır', () {
    final e = LoopEvent.fromJson({
      'id': 'a',
      'name': 'Diş',
      'timesPerDay': 3,
      'repeat': 'daily',
      'startDate': '2026-11-30',
      'timeOfDay': '08:00',
      'everyNDays': 2,
    });
    expect(e.interval, 1);
    expect(e.times, [480]);
    expect(e.reminders, isEmpty);
  });

  test('eski N günlük JSON aralığı korur', () {
    final e = LoopEvent.fromJson({
      'id': 'b',
      'name': 'Banyo',
      'repeat': 'everyNDays',
      'everyNDays': 3,
    });
    expect(e.interval, 3);
  });

  test('loopAlarmPayload günler ve hatırlatmalar için benzersiz kimlik üretir', () {
    final state = LoopEventState(events: [
      LoopEvent(
        id: 'a',
        name: 'Diş',
        interval: 1,
        startDate: '2026-11-30',
        times: [420],
        reminders: [60],
      ),
    ]);
    final alarms = loopAlarmPayload(state, DateTime(2026, 12, 1), 2);
    expect(alarms.length, 2);
    expect(alarms.first['id'], 1);
    expect(alarms.last['id'], 2);
    expect(alarms.first['title'], 'Diş');
    expect(alarms.first['text'], '07:00 için 1 saat önce');
    expect(alarms.first['at'], DateTime(2026, 12, 1, 6).millisecondsSinceEpoch);
  });

  test('loopAlarmPayload geçmiş alarm zamanlarını atlar', () {
    final state = LoopEventState(events: [
      LoopEvent(
        id: 'a',
        name: 'Diş',
        interval: 1,
        startDate: '2026-11-30',
        times: [420],
        reminders: [60],
      ),
    ]);
    final alarms = loopAlarmPayload(state, DateTime(2026, 12, 1, 12), 2);
    expect(alarms.length, 1);
    expect(alarms.single['at'], DateTime(2026, 12, 2, 6).millisecondsSinceEpoch);
  });

  test('yeni alanlar JSON gidiş dönüşünde korunur', () {
    final e = LoopEvent(
      id: 'a',
      name: 'Diş',
      interval: 2,
      times: [420, 720],
      reminders: [60, 5],
    );
    final back = LoopEvent.fromJson(e.toJson());
    expect(back.interval, 2);
    expect(back.times, [420, 720]);
    expect(back.reminders, [60, 5]);
  });
}
