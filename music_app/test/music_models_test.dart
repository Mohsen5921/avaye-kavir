import 'package:flutter_test/flutter_test.dart';
import 'package:avaye_kavir_music/music/music_models.dart';

void main() {
  test('music track keeps its public catalogue data', () {
    const track = MusicTrack(
      id: '1',
      title: 'مشهدی',
      artist: 'میلاد اولیایی',
      audioUrl: 'https://avakv.ir/music/uploads/songs/sample.mp3',
    );

    expect(track.title, 'مشهدی');
    expect(track.artist, 'میلاد اولیایی');
    expect(track.artworkUrl, isNull);
  });
}
