import 'local_music.dart';

/// Şarkının telefondaki eşleşmesi (ortak `trackId`) ya da `null`.
typedef DeviceTrackLookup = String? Function(int songId);

/// Eşleşen şarkı id'leri. `trackIdOf` null dönenler atlanır, sıra korunur.
List<int> matchedDeviceSongIds(
  Iterable<SongInfo> songs,
  DeviceTrackLookup trackIdOf,
) =>
    songs.where((s) => trackIdOf(s.id) != null).map((s) => s.id).toList(
          growable: false,
        );

enum DeviceImportStatus { noMatch, nameExists, saved }

/// Kaydetme sonucu: durum, kaydedilen ve eşleşmeyen şarkı sayıları.
typedef DeviceImportResult = ({
  DeviceImportStatus status,
  int savedCount,
  int unmatchedCount,
});

/// Cihaz listesini kendi listemize yazar.
///
/// [create] yalnızca en az bir eşleşme varsa ve [canCreate] izin veriyorsa
/// çağrılır; eşleşmeyen şarkılar [addAll]'a gönderilmez.
Future<DeviceImportResult> importDevicePlaylist({
  required Iterable<SongInfo> songs,
  required String name,
  required DeviceTrackLookup trackIdOf,
  required bool Function(String name) canCreate,
  required Future<bool> Function(String name) create,
  required Future<int> Function(String name, Iterable<int> songIds) addAll,
}) async {
  final matched = matchedDeviceSongIds(songs, trackIdOf);
  if (matched.isEmpty) {
    return (
      status: DeviceImportStatus.noMatch,
      savedCount: 0,
      unmatchedCount: 0,
    );
  }
  if (!canCreate(name)) {
    return (
      status: DeviceImportStatus.nameExists,
      savedCount: 0,
      unmatchedCount: 0,
    );
  }
  await create(name);
  final added = await addAll(name, matched);
  return (
    status: DeviceImportStatus.saved,
    savedCount: added,
    unmatchedCount: songs.length - added,
  );
}
