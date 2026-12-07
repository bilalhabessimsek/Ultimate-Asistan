import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ultimate_mobile/services/cv_sync_store.dart';
import 'package:ultimate_mobile/services/playlist_store.dart';
import 'package:ultimate_mobile/utils/cv_templates.dart';
import 'package:ultimate_mobile/utils/settings_store.dart';

CvProfile _profile({required String github, required String skills}) =>
    CvProfile.defaults(templateById('software')).copyWith(
          github: github,
          skills: skills,
        );

void main() {
  group('ayar çakışması', () {
    test('damgasız eski kurulumda yerel kazanır, bozuk damga da aynı sayılır',
        () {
      final now = DateTime.utc(2026, 11, 19, 12);
      expect(shouldAcceptRemoteSetting(null, now), isFalse);
      expect(shouldAcceptRemoteSetting(parseSettingStamp('bozuk'), now),
          isFalse);
      expect(shouldAcceptRemoteSetting(now, parseSettingStamp('bozuk')),
          isFalse);
    });

    test('uzak daha yeniyse kabul edilir, yerel daha yeniyse korunur', () {
      final old = DateTime.utc(2026, 11, 18);
      final now = DateTime.utc(2026, 11, 19);
      expect(shouldAcceptRemoteSetting(old, now), isTrue);
      expect(shouldAcceptRemoteSetting(now, old), isFalse);
      expect(shouldAcceptRemoteSetting(now, now), isTrue);
    });
  });

  group('CV profili seçimi', () {
    test('yeni profildeki boş alan geri doldurulmaz', () {
      final newerLocal = _profile(github: '', skills: 'Yeni yetenek');
      final olderCloud = _profile(github: 'github.com/eski', skills: 'Eski');
      final chosen = chooseCvProfileBySavedAt(
        newerLocal,
        olderCloud,
        DateTime.utc(2026, 11, 19),
        DateTime.utc(2026, 11, 18),
      );
      expect(chosen.github, isEmpty);
      expect(chosen.skills, 'Yeni yetenek');
    });

    test('bulut daha yeniyse onun boş alanı da uygulanır', () {
      final local = _profile(github: 'github.com/eski', skills: 'Eski');
      final newerCloud = _profile(github: '', skills: 'Yeni');
      final chosen = chooseCvProfileBySavedAt(
        local,
        newerCloud,
        DateTime.utc(2026, 11, 18),
        DateTime.utc(2026, 11, 19),
      );
      expect(chosen.github, isEmpty);
      expect(chosen.skills, 'Yeni');
    });
  });

  group('çalma listesi push kuyruğu', () {
    test('yazımlar sırayla ve eklenme sırasında çalışır', () async {
      final queue = FutureQueue();
      final gate = Completer<void>();
      final events = <String>[];

      final first = queue.add(() async {
        events.add('basla-1');
        await gate.future;
        events.add('bitir-1');
      });
      final second = queue.add(() async {
        events.add('basla-2');
      });

      await Future<void>.delayed(Duration.zero);
      expect(events, ['basla-1']);

      gate.complete();
      await Future.wait([first, second]);
      expect(events, ['basla-1', 'bitir-1', 'basla-2']);
    });

    test('bir iş hata verse de sonraki yazma çalışır', () async {
      final queue = FutureQueue();
      final events = <String>[];

      final failing = queue.add(() async {
        events.add('hata');
        throw StateError('boom');
      });
      final next = queue.add(() async {
        events.add('sonraki');
      });

      await expectLater(failing, throwsStateError);
      await next;
      expect(events, ['hata', 'sonraki']);
    });
  });
}
