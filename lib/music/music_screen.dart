import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

const _gold = Color(0xFFFFC247);
const _dark = Color(0xFF080808);
const _panel = Color(0xFF191613);

/// A track is supplied by the future music catalogue/API integration.
class MusicTrack {
  final String id;
  final String title;
  final String artist;
  final String audioUrl;
  final String? artworkUrl;

  const MusicTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.audioUrl,
    this.artworkUrl,
  });
}

class MusicScreen extends StatefulWidget {
  /// Keeping the catalogue injectable makes it possible to connect the
  /// existing Avaye Kavir API without hard-coding fake songs or URLs.
  final List<MusicTrack> tracks;

  const MusicScreen({super.key, this.tracks = const []});

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  late final AudioPlayer _player;
  int? _currentIndex;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
  }

  Future<void> _play(int index) async {
    final track = widget.tracks[index];
    setState(() {
      _loading = true;
      _error = null;
      _currentIndex = index;
    });
    try {
      await _player.setAudioSource(
        AudioSource.uri(
          Uri.parse(track.audioUrl),
          tag: MediaItem(
            id: track.id,
            title: track.title,
            artist: track.artist,
            artUri: track.artworkUrl == null
                ? null
                : Uri.tryParse(track.artworkUrl!),
          ),
        ),
      );
      await _player.play();
    } catch (e) {
      if (mounted) setState(() => _error = 'پخش این آهنگ انجام نشد. آدرس فایل را بررسی کنید.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _closePlayer() async {
    await _player.stop();
    if (mounted) setState(() => _currentIndex = null);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = _currentIndex == null ? null : widget.tracks[_currentIndex!];
    return Scaffold(
      backgroundColor: _dark,
      appBar: AppBar(
        backgroundColor: _dark,
        foregroundColor: _gold,
        title: const Text('موسیقی آوای کویر',
            style: TextStyle(color: _gold, fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(20),
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: _gold.withOpacity(.55)),
                gradient: const LinearGradient(
                  colors: [Color(0xFF382817), _panel, _dark],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
              ),
              child: Column(
                children: [
                  const Icon(Icons.graphic_eq_rounded, color: _gold, size: 54),
                  const SizedBox(height: 10),
                  const Text('آوای کویر',
                      style: TextStyle(color: _gold, fontSize: 22,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 5),
                  const Text('موسیقی و نغمه‌های ماندگار',
                      style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 18),
                  if (current != null) ...[
                    Text(current.title,
                        style: const TextStyle(color: Colors.white,
                            fontWeight: FontWeight.bold)),
                    Text(current.artist,
                        style: const TextStyle(color: Colors.white60)),
                    const SizedBox(height: 8),
                    StreamBuilder<Duration?>(
                      stream: _player.durationStream,
                      builder: (context, snapshot) {
                        final duration = snapshot.data ?? Duration.zero;
                        return StreamBuilder<Duration>(
                          stream: _player.positionStream,
                          builder: (context, position) {
                            final value = duration.inMilliseconds == 0
                                ? 0.0
                                : (position.data?.inMilliseconds ?? 0)
                                    .clamp(0, duration.inMilliseconds).toDouble();
                            return Column(children: [
                              Slider(
                                value: value,
                                max: duration.inMilliseconds > 0
                                    ? duration.inMilliseconds.toDouble() : 1,
                                activeColor: _gold,
                                inactiveColor: Colors.white24,
                                onChanged: duration == Duration.zero ? null :
                                    (v) => _player.seek(Duration(milliseconds: v.round())),
                              ),
                              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(_time(position.data ?? Duration.zero),
                                      style: const TextStyle(color: Colors.white54)),
                                  Text(_time(duration),
                                      style: const TextStyle(color: Colors.white54)),
                                ]),
                            ]);
                          },
                        );
                      },
                    ),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      IconButton(
                        tooltip: 'بستن پلیر',
                        onPressed: _closePlayer,
                        icon: const Icon(Icons.close_rounded, color: _gold),
                      ),
                      StreamBuilder<PlayerState>(
                        stream: _player.playerStateStream,
                        builder: (context, snapshot) {
                          final playing = snapshot.data?.playing ?? false;
                          return IconButton(
                            iconSize: 48,
                            onPressed: () => playing ? _player.pause() : _player.play(),
                            icon: Icon(playing ? Icons.pause_circle_filled :
                                Icons.play_circle_fill, color: _gold),
                          );
                        },
                      ),
                    ]),
                  ] else
                    const Text('برای شروع، یک آهنگ از فهرست انتخاب کنید.',
                        style: TextStyle(color: Colors.white70)),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
              child: Row(children: const [
                Text('فهرست آهنگ‌ها',
                    style: TextStyle(color: _gold, fontSize: 17,
                        fontWeight: FontWeight.bold)),
              ]),
            ),
            Expanded(
              child: widget.tracks.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(28),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.library_music_outlined,
                              color: _gold, size: 48),
                          SizedBox(height: 12),
                          Text('هنوز آهنگی به کتابخانه متصل نشده است.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white70)),
                          SizedBox(height: 6),
                          Text('در مرحله بعد، فهرست آهنگ‌ها را به منبع موسیقی آوای کویر وصل می‌کنیم.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white38, fontSize: 12)),
                        ]),
                      ),
                    )
                  : ListView.separated(
                      itemCount: widget.tracks.length,
                      separatorBuilder: (_, __) =>
                          const Divider(color: Colors.white12, height: 1),
                      itemBuilder: (context, index) {
                        final track = widget.tracks[index];
                        return ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: _panel,
                            child: Icon(Icons.music_note, color: _gold),
                          ),
                          title: Text(track.title,
                              style: const TextStyle(color: Colors.white)),
                          subtitle: Text(track.artist,
                              style: const TextStyle(color: Colors.white54)),
                          trailing: _loading && _currentIndex == index
                              ? const SizedBox(width: 22, height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2,
                                      color: _gold))
                              : IconButton(
                                  icon: const Icon(Icons.play_circle_fill,
                                      color: _gold, size: 30),
                                  onPressed: () => _play(index),
                                ),
                          onTap: () => _play(index),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String _time(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
