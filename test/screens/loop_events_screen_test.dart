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
          startDate: loopDateKey(today),
          times: [480],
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

  testWidgets('yeni rutin sheetinde gün aralığı, saat çizgisi ve bildirimler var', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const MaterialApp(home: LoopEventsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rutin ekle'));
    await tester.pumpAndSettle();

    expect(find.text('Kaç günde bir?'), findsOneWidget);
    expect(find.text('Saatler'), findsOneWidget);
    expect(find.text('Bildirim'), findsOneWidget);
    expect(find.text('1 saat önce'), findsOneWidget);
    expect(find.text('30 dk önce'), findsOneWidget);
    expect(find.text('10 dk önce'), findsOneWidget);
    expect(find.text('5 dk önce'), findsOneWidget);
  });

  testWidgets('stepper işaretçi sayısını artırır', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const MaterialApp(home: LoopEventsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rutin ekle'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('loop-time-marker-0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('loop-target-plus')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loop-time-marker-1')), findsOneWidget);
  });

  testWidgets('işaretçiyi sürüklemek saati 5 dakika adımına taşır', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const MaterialApp(home: LoopEventsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rutin ekle'));
    await tester.pumpAndSettle();

    final marker = find.byKey(const Key('loop-time-marker-0'));
    final width = tester.getSize(find.byKey(const Key('loop-timeline-track'))).width;
    await tester.drag(marker, Offset(width / 4, 0));
    await tester.pumpAndSettle();

    expect(find.text('18:00'), findsWidgets);
  });

  testWidgets('bildirim çipi seçilince önizleme görünür', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const MaterialApp(home: LoopEventsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rutin ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 saat önce'));
    await tester.pumpAndSettle();

    expect(find.text('12:00 → 11:00'), findsOneWidget);
  });
}
