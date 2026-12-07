import 'package:flutter_test/flutter_test.dart';
import 'package:ultimate_mobile/services/local_music.dart';
import 'package:ultimate_mobile/services/player_controller.dart';

SongInfo _song(int id) => SongInfo(
      id: id,
      title: 'Song $id',
      artist: 'Artist',
      album: 'Album',
      durationMs: 1000 * id,
      // MIDI yolu, test ortamında just_audio platform init'ini tetiklemez.
      uri: 'content://media/external/audio/media/$id.mid',
    );

List<int> _ids(PlayerController c) =>
    List<int>.generate(c.queueLength, (i) => c.songAt(i).id);

void main() {
  // AudioPlayer (just_audio) bir platform kanalı kullandığı için gerekli.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('promoteAndPlay şarkıyı başa alır ve çalar (shuffle kapalı)', () async {
    final c = PlayerController.instance;
    c.setShuffle(false);
    final songs = [_song(1), _song(2), _song(3)];
    await c.setQueue(songs, autoPlay: false);
    expect(_ids(c), [1, 2, 3]);

    await c.promoteAndPlay(2);

    expect(_ids(c), [3, 1, 2]);
    expect(c.queue[0].id, songs[2].id);
    expect(c.index, 0);
  });

  test('promoteAndPlay shuffle açıkken _savedOrderı da günceller', () async {
    final c = PlayerController.instance;
    await c.setQueue([_song(1), _song(2), _song(3), _song(4)],
        autoPlay: false);
    c.setShuffle(true);
    expect(c.shuffle, isTrue);

    // Özgün sırada 4. sırada olan şarkıyı (karışık görüntü sırasından) başa al.
    // Böylece _savedOrder güncellenmezse shuffle kapatılınca 1. şarkı başta gelir.
    final targetIndex = c.queue.indexWhere((s) => s.id == 4);
    await c.promoteAndPlay(targetIndex);

    expect(c.queue[0].id, 4);
    expect(c.index, 0);

    // Shuffle kapatılınca _savedOrder geri yüklenir; promoted şarkı hâlâ başta.
    c.setShuffle(false);
    expect(c.queue[0].id, 4);
  });

  test('geçersiz indeks ve boş uri hiçbir şey yapmaz', () async {
    final c = PlayerController.instance;
    c.setShuffle(false);
    await c.setQueue([_song(1), _song(2), _song(3)], autoPlay: false);
    expect(c.index, -1);

    await c.promoteAndPlay(5);
    await c.promoteAndPlay(-1);
    expect(_ids(c), [1, 2, 3]);
    expect(c.index, -1);

    final empty = SongInfo(
      id: 9,
      title: 'Bos',
      artist: 'Artist',
      album: null,
      durationMs: 0,
      uri: '',
    );
    await c.setQueue([_song(1), empty, _song(2)], autoPlay: false);
    await c.promoteAndPlay(1);
    expect(_ids(c), [1, 9, 2]);
    expect(c.index, -1);
  });
}
