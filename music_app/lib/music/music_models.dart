class MusicTrack {
  final String id, title, artist, audioUrl;
  final String? artworkUrl;

  const MusicTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.audioUrl,
    this.artworkUrl,
  });
}

class MusicVideo {
  final String id, title, artist, videoUrl;
  final String? thumbnailUrl;

  const MusicVideo({
    required this.id,
    required this.title,
    required this.artist,
    required this.videoUrl,
    this.thumbnailUrl,
  });
}
