import 'local_music.dart';

/// İçe aktarma için güvenlik sınırı: 15 MB.
const int maxImportBytes = 15 * 1024 * 1024;

/// Sınır aşıldığında atılır; arayüz "Dosya çok büyük" mesajını gösterir.
class ImportTooLarge implements Exception {
  const ImportTooLarge();

  @override
  String toString() => 'Dosya çok büyük';
}

/// [chunk] parçasını [bytes] tamponuna ekler, [limit] aşımında atar.
/// Parça eklenmeden önce kontrol edilir; tampon sınırsız büyümez.
List<int> appendCapped(
  List<int> bytes,
  List<int> chunk, {
  int limit = maxImportBytes,
}) {
  if (bytes.length + chunk.length > limit) {
    throw const ImportTooLarge();
  }
  return bytes..addAll(chunk);
}

/// Şarkı listesi için ucuz içerik imzası: uzunluk + ilk/son birkaç şarkı.
/// Kütüphane aynı sayıda ama farklı şarkılarla yeniden yüklendiğinde eski
/// eşleştiricinin kullanılmasını önler; tüm dosyayı hash'lemeye gerek yok.
String songListSignature(List<SongInfo> songs, {int edge = 3}) {
  if (songs.isEmpty) return '0';
  final n = edge < songs.length ? edge : songs.length;
  String idOf(SongInfo s) => '${s.id}:${s.title}';
  final head = songs.take(n).map(idOf).join(';');
  final tail = songs.skip(songs.length - n).map(idOf).join(';');
  return '${songs.length}|$head|$tail';
}
