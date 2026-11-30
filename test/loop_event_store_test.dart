import 'package:flutter_test/flutter_test.dart';

import 'package:ultimate_mobile/utils/loop_event_store.dart';
import 'package:ultimate_mobile/utils/loop_events.dart';

void main() {
  test('yerel JSON doluysa uzak JSON uygulanmaz', () {
    final local = LoopEventState(events: [
      LoopEvent(
        id: 'yerel',
        name: 'Diş',
        timesPerDay: 3,
        repeat: LoopRepeat.daily,
        startDate: '2026-11-30',
      ),
    ]);
    final remote = LoopEventState(events: [
      LoopEvent(
        id: 'uzak',
        name: 'Banyo',
        timesPerDay: 1,
        repeat: LoopRepeat.daily,
        startDate: '2026-11-1',
      ),
    ]);
    expect(
      mergeLoopState(local.toJsonEncode(), remote.toJsonEncode()).events.single.id,
      'yerel',
    );
    expect(mergeLoopState('', remote.toJsonEncode()).events.single.id, 'uzak');
  });
}
