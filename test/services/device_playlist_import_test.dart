import 'package:flutter_test/flutter_test.dart';
import 'package:ultimate_mobile/services/device_playlist_import.dart';
import 'package:ultimate_mobile/services/local_music.dart';

SongInfo _song(int id) => SongInfo(
      id: id,
      title: 'Song $id',
      artist: 'Artist',
      album: null,
      durationMs: 1000,
      uri: 'content://media/external/audio/media/$id.mp3',
    );

void main() {
  // Gerçek eşleşme kuralı: yalnızca trackId'si olan şarkılar eşleşir.
  final trackIds = <int, String>{
    1: 'music/a.mp3',
    3: 'music/c.mp3',
    5: 'music/e.mp3',
  };
  String? trackIdOf(int id) => trackIds[id];

  group('matchedDeviceSongIds', () {
    test('eşleşmeyenleri atlar, eşleşenlerin id\'lerini sırayla döner', () {
      final songs = [_song(1), _song(2), _song(3), _song(4), _song(5)];

      expect(matchedDeviceSongIds(songs, trackIdOf), [1, 3, 5]);
    });

    test('hiçbiri eşleşmezse boş liste döner', () {
      final songs = [_song(2), _song(4)];

      expect(matchedDeviceSongIds(songs, trackIdOf), isEmpty);
    });
  });

  group('importDevicePlaylist', () {
    test('eşleşenler addAll\'a gider, eşleşmeyenler kaydedilmez', () async {
      final songs = [_song(1), _song(2), _song(3), _song(4), _song(5)];
      Iterable<int>? added;
      final created = <String>[];

      final result = await importDevicePlaylist(
        songs: songs,
        name: 'Cihaz – Test',
        trackIdOf: trackIdOf,
        canCreate: (_) => true,
        create: (name) async {
          created.add(name);
          return true;
        },
        addAll: (name, ids) async {
          added = ids;
          return ids.length;
        },
      );

      expect(added, [1, 3, 5]);
      expect(created, ['Cihaz – Test']);
      expect(result.status, DeviceImportStatus.saved);
      expect(result.savedCount, 3);
      expect(result.unmatchedCount, 2);
    });

    test('hiç eşleşme yoksa create ve addAll çağrılmaz', () async {
      var createCalled = false;
      var addAllCalled = false;

      final result = await importDevicePlaylist(
        songs: [_song(2), _song(4)],
        name: 'Cihaz – Test',
        trackIdOf: trackIdOf,
        canCreate: (_) => true,
        create: (name) async {
          createCalled = true;
          return true;
        },
        addAll: (name, ids) async {
          addAllCalled = true;
          return 0;
        },
      );

      expect(result.status, DeviceImportStatus.noMatch);
      expect(createCalled, isFalse);
      expect(addAllCalled, isFalse);
    });

    test('aynı adda liste varsa create çağrılmaz', () async {
      var createCalled = false;

      final result = await importDevicePlaylist(
        songs: [_song(1), _song(3)],
        name: 'Cihaz – Test',
        trackIdOf: trackIdOf,
        canCreate: (_) => false,
        create: (name) async {
          createCalled = true;
          return true;
        },
        addAll: (name, ids) async => ids.length,
      );

      expect(result.status, DeviceImportStatus.nameExists);
      expect(createCalled, isFalse);
    });
  });
}
