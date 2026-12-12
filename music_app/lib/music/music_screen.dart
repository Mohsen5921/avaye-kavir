import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'music_video_screen.dart';
import 'music_download_cache.dart';
import 'music_models.dart';
import 'music_api_service.dart';

const _gold = Color(0xFFFFC247);
const _dark = Color(0xFF080808);
const _panel = Color(0xFF191613);

/// Shared singleton keeps playback alive while the user moves between app pages.
class MusicPlayback {
  MusicPlayback._() {
    player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed &&
          !_handlingCompletion && queue.isNotEmpty) {
        _handlingCompletion = true;
        next().whenComplete(() => _handlingCompletion = false);
      }
    });
  }
  static final MusicPlayback instance = MusicPlayback._();
  final AudioPlayer player = AudioPlayer();
  final ValueNotifier<MusicTrack?> currentTrack = ValueNotifier(null);
  final ValueNotifier<bool> loading = ValueNotifier(false);
  List<MusicTrack> queue = [];
  int currentIndex = -1;
  bool _handlingCompletion = false;

  Future<void> playQueue(List<MusicTrack> tracks, int index) async {
    if (tracks.isEmpty || index < 0 || index >= tracks.length) return;
    queue = List.unmodifiable(tracks);
    await playAt(index);
  }

  Future<void> playAt(int index) async {
    if (index < 0 || index >= queue.length) return;
    currentIndex = index;
    final track = queue[index];
    currentTrack.value = track;
    loading.value = true;
    try {
      final localPath = await MusicDownloadCache.instance.localPath(track.id);
      await player.setAudioSource(localPath != null
        ? AudioSource.file(localPath)
        : AudioSource.uri(Uri.parse(track.audioUrl)));
      await player.play();
    } finally {
      loading.value = false;
    }
  }

  Future<void> next() async {
    if (queue.isEmpty) return;
    if (currentIndex + 1 < queue.length) {
      await playAt(currentIndex + 1);
    } else {
      await player.pause();
      await player.seek(Duration.zero);
    }
  }

  Future<void> previous() async {
    if (queue.isEmpty) return;
    if (player.position > const Duration(seconds: 3)) {
      await player.seek(Duration.zero);
    } else {
      await playAt(currentIndex > 0 ? currentIndex - 1 : 0);
    }
  }

  Future<void> close() async {
    await player.stop();
    currentTrack.value = null;
    queue = [];
    currentIndex = -1;
  }
}

class GlobalMusicMiniPlayer extends StatelessWidget {
  const GlobalMusicMiniPlayer({super.key});
  @override
  Widget build(BuildContext context) {
    final music = MusicPlayback.instance;
    return ValueListenableBuilder<MusicTrack?>(
      valueListenable: music.currentTrack,
      builder: (context, track, _) {
        if (track == null) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.fromLTRB(10, 4, 10, 7),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(color: const Color(0xFF211A10),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _gold.withOpacity(.65))),
          child: Row(children: [
            const Icon(Icons.graphic_eq_rounded, color: _gold, size: 25),
            const SizedBox(width: 8),
            Expanded(child: Column(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white60, fontSize: 11)),
            ])),
            IconButton(tooltip: 'قبلی', visualDensity: VisualDensity.compact,
              onPressed: music.previous,
              icon: const Icon(Icons.skip_previous_rounded, color: _gold)),
            StreamBuilder<PlayerState>(stream: music.player.playerStateStream,
              builder: (context, snapshot) {
                final playing = snapshot.data?.playing ?? false;
                return IconButton(tooltip: playing ? 'مکث' : 'پخش',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => playing ? music.player.pause() : music.player.play(),
                  icon: Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
                    color: _gold, size: 31));
              }),
            IconButton(tooltip: 'بعدی', visualDensity: VisualDensity.compact,
              onPressed: music.next,
              icon: const Icon(Icons.skip_next_rounded, color: _gold)),
            IconButton(tooltip: 'بستن پلیر', visualDensity: VisualDensity.compact,
              onPressed: music.close,
              icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20)),
          ]),
        );
      },
    );
  }
}

class MusicScreen extends StatefulWidget {
  final String sessionToken;
  final bool isAdmin;
  final VoidCallback? onOpenReservations;
  const MusicScreen({super.key, required this.sessionToken, this.isAdmin = false, this.onOpenReservations});
  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  MusicPlayback get music => MusicPlayback.instance;
  MusicDownloadCache get downloads => MusicDownloadCache.instance;
  List<MusicTrack> _tracks = [];
  bool _loadingTracks = true;
  bool _showDownloads = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadTracks();
  }

  Future<void> _loadTracks() async {
    try {
      final tracks = await MusicApiService(sessionToken: widget.sessionToken).fetchTracks();
      if (!mounted) return;
      setState(() { _tracks = tracks; _loadingTracks = false; _loadError = null; });
      await downloads.refresh(_tracks);
    } catch (error) {
      if (!mounted) return;
      setState(() { _loadingTracks = false; _loadError = error.toString(); });
    }
  }

  Future<void> _addTrack() async {
    final api = MusicApiService(sessionToken: widget.sessionToken);
    final titleController = TextEditingController();
    List<Map<String, dynamic>> artists;
    try {
      artists = await api.fetchArtists();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('دریافت فهرست خوانندگان ناموفق بود: $error')),
      );
      return;
    }
    if (!mounted) return;
    if (artists.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ابتدا باید خواننده‌ای در پنل موسیقی ثبت شده باشد.')),
      );
      return;
    }
    String? artistId = artists.first['id']?.toString();
    String? audioPath;
    String? coverPath;
    bool uploading = false;
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          backgroundColor: _panel,
          title: const Text('افزودن آهنگ', style: TextStyle(color: _gold)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: titleController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'عنوان آهنگ', labelStyle: TextStyle(color: Colors.white70)),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: artistId,
                dropdownColor: _panel,
                decoration: const InputDecoration(labelText: 'خواننده', labelStyle: TextStyle(color: Colors.white70)),
                items: artists.map((artist) => DropdownMenuItem<String>(
                  value: artist['id'].toString(),
                  child: Text(artist['name']?.toString() ?? 'خواننده', style: const TextStyle(color: Colors.white)),
                )).toList(),
                onChanged: uploading ? null : (value) => refresh(() => artistId = value),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: uploading ? null : () async {
                  final result = await FilePicker.platform.pickFiles(
                    type: FileType.audio, allowedExtensions: ['mp3'],
                  );
                  if (result != null && result.files.single.path != null) {
                    refresh(() => audioPath = result.files.single.path);
                  }
                },
                icon: const Icon(Icons.audio_file, color: _gold),
                label: Text(audioPath == null ? 'انتخاب فایل MP3' : 'فایل آهنگ انتخاب شد'),
              ),
              OutlinedButton.icon(
                onPressed: uploading ? null : () async {
                  final result = await FilePicker.platform.pickFiles(type: FileType.image);
                  if (result != null && result.files.single.path != null) {
                    refresh(() => coverPath = result.files.single.path);
                  }
                },
                icon: const Icon(Icons.image_outlined, color: _gold),
                label: Text(coverPath == null ? 'انتخاب تصویر کاور (اختیاری)' : 'کاور انتخاب شد'),
              ),
              if (uploading) const Padding(
                padding: EdgeInsets.only(top: 12),
                child: CircularProgressIndicator(color: _gold),
              ),
            ]),
          ),
          actions: [
            TextButton(
              onPressed: uploading ? null : () => Navigator.pop(dialogContext, false),
              child: const Text('انصراف'),
            ),
            ElevatedButton(
              onPressed: uploading ? null : () async {
                if (titleController.text.trim().isEmpty || artistId == null || audioPath == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('عنوان، خواننده و فایل MP3 را انتخاب کنید.')),
                  );
                  return;
                }
                refresh(() => uploading = true);
                try {
                  await api.uploadTrack(
                    title: titleController.text.trim(),
                    artistId: artistId!,
                    audioPath: audioPath!,
                    coverPath: coverPath,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                } catch (error) {
                  refresh(() => uploading = false);
                  if (mounted) ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(content: Text('افزودن آهنگ ناموفق بود: $error')),
                  );
                }
              },
              child: const Text('بارگذاری آهنگ'),
            ),
          ],
        ),
      ),
    );
    titleController.dispose();
    if (accepted == true && mounted) {
      await _loadTracks();
      ScaffoldMessenger.of(this.context).showSnackBar(
        const SnackBar(content: Text('آهنگ با موفقیت اضافه شد.')),
      );
    }
  }

  Future<void> _deleteTrack(MusicTrack track) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('حذف آهنگ', style: TextStyle(color: _gold)),
        content: Text('آهنگ «${track.title}» حذف شود؟', style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('انصراف')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await MusicApiService(sessionToken: widget.sessionToken).deleteTrack(track.id);
      if (!mounted) return;
      if (music.currentTrack.value?.id == track.id) await music.close();
      await _loadTracks();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('آهنگ حذف شد.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حذف آهنگ ناموفق بود: $error')),
      );
    }
  }

  Future<void> _downloadTrack(MusicTrack track) async {
    try {
      await downloads.download(track);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('«${track.title}» برای پخش آفلاین ذخیره شد.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('دانلود انجام نشد: $error')),
      );
    }
  }

  Future<void> _deleteDownload(MusicTrack track) async {
    await downloads.delete(track);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('نسخه آفلاین حذف شد.')),
    );
  }

  void _playTrack(List<MusicTrack> tracks, int index) {
    final task = music.playQueue(tracks, index);
    setState(() {});
    task.catchError((error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('پخش آهنگ انجام نشد: $error')),
      );
    });
  }

  Future<void> _closePlayer() async {
    await music.close();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final tracks = _tracks;
    return ValueListenableBuilder<MusicTrack?>(
      valueListenable: music.currentTrack,
      builder: (context, current, _) => Scaffold(
      backgroundColor: _dark,
      drawer: Drawer(
        backgroundColor: _panel,
        child: SafeArea(child: Column(children: [
          Container(width: double.infinity, padding: const EdgeInsets.fromLTRB(20, 28, 20, 22),
            decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF49331B), _panel], begin: Alignment.topRight, end: Alignment.bottomLeft)),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.graphic_eq_rounded, color: _gold, size: 42), SizedBox(height: 10),
              Text('آوای کویر', style: TextStyle(color: _gold, fontSize: 22, fontWeight: FontWeight.bold)),
              Text('موسیقی و امکانات گروه', style: TextStyle(color: Colors.white60)),
            ])),
          const SizedBox(height: 8),
          ListTile(leading: const Icon(Icons.home_rounded, color: _gold), title: const Text('خانه'),
            selected: !_showDownloads, selectedTileColor: const Color(0x3349A3F5),
            onTap: () { setState(() => _showDownloads = false); Navigator.pop(context); }),
          ListTile(leading: const Icon(Icons.library_music_rounded, color: _gold), title: const Text('همه آهنگ‌ها'),
            onTap: () { setState(() => _showDownloads = false); Navigator.pop(context); }),
          ListTile(leading: const Icon(Icons.video_library_rounded, color: _gold), title: const Text('موزیک‌ویدئوها'),
            onTap: () { Navigator.pop(context); Navigator.of(context).push(MaterialPageRoute(builder: (_) => MusicVideoScreen(sessionToken: widget.sessionToken, isAdmin: widget.isAdmin))); }),
          ListTile(leading: const Icon(Icons.download_for_offline_rounded, color: _gold), title: const Text('دانلودهای من'),
            onTap: () { setState(() => _showDownloads = true); Navigator.pop(context); }),
          const Divider(color: Colors.white24),
          ListTile(leading: const Icon(Icons.event_available_rounded, color: _gold), title: const Text('رزرو مراسم'),
            onTap: () { Navigator.pop(context); widget.onOpenReservations?.call(); }),
          const Spacer(),
          const Padding(padding: EdgeInsets.all(14), child: Text('موسیقی آوای کویر', style: TextStyle(color: Colors.white38, fontSize: 11))),
        ])),
      ),
      appBar: AppBar(backgroundColor: _dark, foregroundColor: _gold,
        leading: Builder(builder: (context) => IconButton(tooltip: 'منو', icon: const Icon(Icons.menu_rounded, color: _gold), onPressed: () => Scaffold.of(context).openDrawer())),
        title: const Text('موسیقی آوای کویر',
          style: TextStyle(color: _gold, fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          if (widget.isAdmin) IconButton(
            tooltip: 'افزودن آهنگ',
            icon: const Icon(Icons.add_circle_outline, color: _gold),
            onPressed: _addTrack,
          ),
          IconButton(
          tooltip: 'موزیک‌ویدیوها',
          icon: const Icon(Icons.video_library_outlined, color: _gold),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => MusicVideoScreen(
              sessionToken: widget.sessionToken,
              isAdmin: widget.isAdmin,
            ),
          )),
        )]),
      body: SafeArea(child: Column(children: [
        Container(
          margin: const EdgeInsets.fromLTRB(15, 8, 15, 13),
          padding: const EdgeInsets.all(18),
          width: double.infinity,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _gold.withOpacity(.55)),
            gradient: const LinearGradient(colors: [Color(0xFF49331B), _panel, _dark],
              begin: Alignment.topRight, end: Alignment.bottomLeft)),
          child: Column(children: [
            Container(width: 76, height: 76,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black26,
                border: Border.all(color: _gold.withOpacity(.6))),
              child: const Icon(Icons.album_rounded, color: _gold, size: 48)),
            const SizedBox(height: 10),
            const Text('آوای کویر', style: TextStyle(color: _gold,
              fontSize: 22, fontWeight: FontWeight.bold)),
            const Text('کتابخانه موسیقی', style: TextStyle(color: Colors.white60)),
            if (current != null) ...[
              const SizedBox(height: 10),
              Text(current.title, style: const TextStyle(color: Colors.white,
                fontWeight: FontWeight.bold, fontSize: 16)),
              Text(current.artist, style: const TextStyle(color: Colors.white60)),
              const SizedBox(height: 5),
              StreamBuilder<Duration?>(stream: music.player.durationStream,
                builder: (context, ds) {
                  final duration = ds.data ?? Duration.zero;
                  return StreamBuilder<Duration>(stream: music.player.positionStream,
                    builder: (context, ps) {
                      final position = ps.data ?? Duration.zero;
                      final max = duration.inMilliseconds > 0
                        ? duration.inMilliseconds.toDouble() : 1.0;
                      final value = position.inMilliseconds.clamp(0, max.toInt()).toDouble();
                      return Column(children: [
                        Slider(value: value, max: max, activeColor: _gold,
                          inactiveColor: Colors.white24,
                          onChanged: duration == Duration.zero ? null :
                            (v) => music.player.seek(Duration(milliseconds: v.round()))),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Text(_time(position), style: const TextStyle(color: Colors.white54, fontSize: 11)),
                          Text(_time(duration), style: const TextStyle(color: Colors.white54, fontSize: 11)),
                        ]),
                      ]);
                    });
                }),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton(onPressed: music.previous,
                  icon: const Icon(Icons.skip_previous_rounded, color: _gold, size: 30)),
                StreamBuilder<PlayerState>(stream: music.player.playerStateStream,
                  builder: (context, snapshot) {
                    final playing = snapshot.data?.playing ?? false;
                    return IconButton(iconSize: 50,
                      onPressed: () => playing ? music.player.pause() : music.player.play(),
                      icon: Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
                        color: _gold));
                  }),
                IconButton(onPressed: music.next,
                  icon: const Icon(Icons.skip_next_rounded, color: _gold, size: 30)),
                IconButton(tooltip: 'بستن پلیر', onPressed: _closePlayer,
                  icon: const Icon(Icons.close_rounded, color: Colors.white70)),
              ]),
            ] else
              const Padding(padding: EdgeInsets.only(top: 10),
                child: Text('یک آهنگ را از فهرست انتخاب کنید.',
                  style: TextStyle(color: Colors.white70))),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(17, 0, 17, 9),
          child: Row(children: [
            Expanded(child: Text(_showDownloads ? 'دانلودهای من' : 'فهرست آهنگ‌ها',
              style: TextStyle(color: _gold, fontSize: 17, fontWeight: FontWeight.bold))),
            Text('${tracks.length} آهنگ', style: const TextStyle(color: Colors.white54, fontSize: 12)),
          ])),
        Expanded(child: _loadingTracks
          ? const Center(child: CircularProgressIndicator(color: _gold))
          : _loadError != null
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.cloud_off, color: _gold, size: 44),
                const SizedBox(height: 10),
                Text('دریافت آرشیو موسیقی ناموفق بود. $_loadError', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 12),
                ElevatedButton(onPressed: _loadTracks, child: const Text('تلاش دوباره')),
              ])))
          : (_showDownloads ? tracks.where((track) => downloads.downloadedIds.value.contains(track.id)).toList() : tracks).isEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(28), child: Text(_showDownloads ? 'هنوز آهنگی دانلود نکرده‌ای.' : 'کتابخانه آماده دریافت آهنگ‌هاست', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70))))
          : ListView.separated(itemCount: (_showDownloads ? tracks.where((track) => downloads.downloadedIds.value.contains(track.id)).toList() : tracks).length,
              separatorBuilder: (_, __) => const Divider(color: Colors.white12, height: 1),
              itemBuilder: (context, index) {
                final visibleTracks = _showDownloads ? tracks.where((track) => downloads.downloadedIds.value.contains(track.id)).toList() : tracks;
                final track = visibleTracks[index];
                final selected = current?.id == track.id;
                return ListTile(
                  leading: CircleAvatar(backgroundColor: _panel,
                    child: Icon(selected ? Icons.graphic_eq_rounded : Icons.music_note_rounded,
                      color: _gold)),
                  title: Text(track.title, style: TextStyle(color: Colors.white,
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal)),
                  subtitle: Text(track.artist, style: const TextStyle(color: Colors.white54)),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    ValueListenableBuilder<Set<String>>(
                      valueListenable: downloads.downloadedIds,
                      builder: (context, saved, _) => ValueListenableBuilder<Set<String>>(
                        valueListenable: downloads.downloadingIds,
                        builder: (context, busy, _) {
                          if (busy.contains(track.id)) {
                            return const SizedBox(width: 38, height: 38,
                              child: Padding(padding: EdgeInsets.all(10),
                                child: CircularProgressIndicator(strokeWidth: 2, color: _gold)));
                          }
                          final isSaved = saved.contains(track.id);
                          return IconButton(
                            tooltip: isSaved ? 'حذف نسخه آفلاین' : 'دانلود برای پخش آفلاین',
                            icon: Icon(isSaved ? Icons.download_done_rounded : Icons.download_for_offline_outlined,
                              color: isSaved ? _gold : Colors.white54, size: 22),
                            onPressed: () => isSaved
                              ? _deleteDownload(track) : _downloadTrack(track),
                          );
                        },
                      ),
                    ),
                    if (widget.isAdmin) IconButton(
                      tooltip: 'حذف آهنگ',
                      onPressed: () => _deleteTrack(track),
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    ),
                    ValueListenableBuilder<bool>(valueListenable: music.loading,
                      builder: (context, loading, _) => loading &&
                        music.currentTrack.value?.id == track.id
                        ? const SizedBox(width: 22, height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2, color: _gold))
                        : IconButton(icon: const Icon(Icons.play_circle_fill, color: _gold, size: 30),
                          onPressed: () => _playTrack(visibleTracks, index))),
                  ]),
                  onTap: () => _playTrack(tracks, index));
              })),
      ])),
    ),
    );
  }

  String _time(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
