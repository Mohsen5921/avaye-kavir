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
