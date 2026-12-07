import 'package:flutter_test/flutter_test.dart';
import 'package:ultimate_mobile/services/import_guards.dart';
import 'package:ultimate_mobile/services/local_music.dart';

SongInfo _song(int id, String title) => SongInfo(
      id: id,
      title: title,
      artist: 'Sanatçı',
      album: null,
      durationMs: 0,
      uri: 'content://media/external/audio/media/$id',
    );

void main() {
  group('appendCapped', () {
    test('varsayılan sınır 15 MB', () {
      expect(maxImportBytes, 15 * 1024 * 1024);
    });

    test('sınır dahilinde biriktirir, bir bayt üstünde atar', () {
      final bytes = appendCapped(<int>[], const [1, 2, 3], limit: 5);
      expect(bytes, [1, 2, 3]);
      expect(appendCapped(bytes, const [4, 5], limit: 5), [1, 2, 3, 4, 5]);

      final full = <int>[1, 2, 3];
      expect(
        () => appendCapped(full, const [4, 5, 6], limit: 5),
        throwsA(isA<ImportTooLarge>()),
      );
      // Sınırı aşan parça tampona yazılmaz.
      expect(full, [1, 2, 3]);
    });

    test('tek parça sınırı aşarsa tampona dokunmaz', () {
      final bytes = <int>[9];
      expect(
        () => appendCapped(bytes, List<int>.filled(100, 1), limit: 5),
        throwsA(isA<ImportTooLarge>()),
      );
      expect(bytes, [9]);
    });
  });

  group('songListSignature', () {
    test('aynı içerik aynı imzayı verir', () {
      final songs = [_song(1, 'A'), _song(2, 'B'), _song(3, 'C')];
      expect(songListSignature(songs), songListSignature([...songs]));
    });

    test('aynı uzunlukta farklı şarkılar farklı imza verir', () {
      final a = [_song(1, 'A'), _song(2, 'B'), _song(3, 'C')];
      final b = [_song(1, 'A'), _song(2, 'B'), _song(3, 'D')];
      expect(songListSignature(a), isNot(songListSignature(b)));
    });

    test('uzunluk değişimi imzayı değiştirir', () {
      final a = [_song(1, 'A')];
      final b = [_song(1, 'A'), _song(2, 'B')];
      expect(songListSignature(a), isNot(songListSignature(b)));
    });

    test('boş liste imzası sabittir', () {
      expect(songListSignature(const []), '0');
    });
  });
}
