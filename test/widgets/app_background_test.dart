import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ultimate_mobile/widgets/app_background.dart';

void main() {
  testWidgets('olmayan dosya yolu çökmez, düz renk gösterir', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AppBackground.setPath('/yok/boyle/bir/dosya.jpg');
    await tester.pumpWidget(const MaterialApp(home: AppBackground(child: SizedBox())));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(AppBackground), findsOneWidget);
  });
}
