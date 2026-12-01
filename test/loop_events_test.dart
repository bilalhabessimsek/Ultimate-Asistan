import 'package:flutter_test/flutter_test.dart';

import 'package:ultimate_mobile/utils/loop_events.dart';

void main() {
  test('günde 3 rutin 3/3 sonrası son işareti geri alır', () {
    final s = LoopEventState(events: [
      LoopEvent(
        id: 'a',
        name: 'Diş',
        timesPerDay: 3,
        repeat: LoopRepeat.daily,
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
      timesPerDay: 1,
      repeat: LoopRepeat.everyNDays,
      startDate: '2026-11-30',
    );
    expect(isDue(e, DateTime(2026, 11, 30)), isTrue);
    expect(isDue(e, DateTime(2026, 12, 1)), isFalse);
    expect(isDue(e, DateTime(2026, 12, 2)), isTrue);
    expect(isDue(e, DateTime(2026, 12, 4)), isTrue);
  });

  test('yıllık rutin 29 Şubat tanımı 28 Şubatta görünür', () {
    final e = LoopEvent(
      id: 'c',
      name: 'Yıllık',
      timesPerDay: 1,
      repeat: LoopRepeat.yearly,
      startDate: '2024-2-29',
    );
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

  test('saat boşsa meta yalnızca tekrar bilgisini gösterir', () {
    final e = LoopEvent(
      id: 'a',
      name: 'Bir bardak su iç',
      repeat: LoopRepeat.daily,
      startDate: '2026-11-30',
      timeOfDay: '',
    );
    expect(formatLoopEventMeta(e), 'her gün');
  });

  test('saat varsa meta saati de gösterir', () {
    final e = LoopEvent(
      id: 'b',
      name: 'Dişlerini fırçala',
      repeat: LoopRepeat.daily,
      startDate: '2026-11-30',
      timeOfDay: '08:00',
    );
    expect(formatLoopEventMeta(e), '08:00 · her gün');
  });
}
