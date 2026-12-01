import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ultimate_mobile/screens/loop_events_screen.dart';
import 'package:ultimate_mobile/utils/loop_events.dart';

void main() {
  testWidgets('rutin satırında kademeli doluluk 1/3 olarak görünür', (tester) async {
    final today = DateTime.now();
    final state = LoopEventState(
      events: [
        LoopEvent(
          id: 'a',
          name: 'Dişlerini fırçala',
          timesPerDay: 3,
          repeat: LoopRepeat.daily,
          startDate: loopDateKey(today),
          timeOfDay: '08:00',
        ),
      ],
      log: {loopDateKey(today): {'a': ['işaret']}},
    );
    SharedPreferences.setMockInitialValues({
      'setting_loop_events': jsonEncode(state.toJson()),
    });

    await tester.pumpWidget(const MaterialApp(home: LoopEventsScreen()));
    await tester.pumpAndSettle();

    final fill = tester.widget<FractionallySizedBox>(
      find.byKey(const Key('loop-mark-fill-a')),
    );
    expect(fill.heightFactor, closeTo(1 / 3, 0.0001));
  });

  testWidgets('bugün rutin yoksa boş gün mesajı görünür', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const MaterialApp(home: LoopEventsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Bugün rutin yok'), findsOneWidget);
  });
}
