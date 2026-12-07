import 'package:flutter_test/flutter_test.dart';

import 'package:ultimate_mobile/screens/login_screen.dart';

void main() {
  group('prepareLoginPassword', () {
    test('baştaki ve sondaki boşluklar korunarak auth değeri üretilir', () {
      expect(prepareLoginPassword('  sifre  '), '  sifre  ');
    });

    test('sadece boşluk içeren şifre reddedilir', () {
      expect(prepareLoginPassword('   '), isNull);
    });
  });
}
