import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

const _videoGold = Color(0xFFFFC247);
const _videoDark = Color(0xFF080808);
const _videoPanel = Color(0xFF191613);

class MusicVideo {
  final String id, title, artist, videoUrl;
  final String? thumbnailUrl;
  const MusicVideo({required this.id, required this.title, required this.artist,
    required this.videoUrl, this.thumbnailUrl});
}

class MusicVideoScreen extends StatelessWidget {
  final List<MusicVideo> videos;
  const MusicVideoScreen({super.key, this.videos = const []});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _videoDark,
    appBar: AppBar(
      backgroundColor: _videoDark, foregroundColor: _videoGold, centerTitle: true,
      title: const Text('موزیک‌ویدیوهای آوای کویر',
        style: TextStyle(color: _videoGold, fontWeight: FontWeight.bold)),
    ),
    body: SafeArea(child: videos.isEmpty
      ? Center(child: Padding(
          padding: const EdgeInsets.all(28),
          child: Container(
            width: double.infinity, padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: _videoPanel,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _videoGold.withOpacity(.45))),
            child: const Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.ondemand_video_rounded, color: _videoGold, size: 62),
              SizedBox(height: 16),
              Text('آرشیو موزیک‌ویدیوها',
                style: TextStyle(color: Colors.white, fontSize: 19,
                  fontWeight: FontWeight.bold)),
              SizedBox(height: 9),
              Text('با اضافه‌شدن لینک یا فایل ویدیوها، پخش آنلاین از همین بخش انجام می‌شود.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, height: 1.8)),
            ]),
          ),
        ))
      : ListView.separated(
          padding: const EdgeInsets.all(14), itemCount: videos.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final video = videos[index];
            return Material(
              color: _videoPanel, borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => _MusicVideoPlayerScreen(video: video))),
                child: Row(children: [
                  SizedBox(width: 116, height: 78,
                    child: video.thumbnailUrl == null
                      ? const ColoredBox(color: Colors.black45,
                          child: Icon(Icons.play_circle_fill,
                            color: _videoGold, size: 40))
                      : Image.network(video.thumbnailUrl!, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const ColoredBox(
                            color: Colors.black45,
                            child: Icon(Icons.movie, color: _videoGold, size: 35)))),
                  const SizedBox(width: 12),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(video.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white,
                        fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    Text(video.artist,
                      style: const TextStyle(color: Colors.white60, fontSize: 12)),
                  ])),
                  const Padding(padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Icon(Icons.play_circle_fill, color: _videoGold, size: 30)),
                ]),
              ),
            );
          },
        )),
  );
}

class _MusicVideoPlayerScreen extends StatefulWidget {
  final MusicVideo video;
  const _MusicVideoPlayerScreen({required this.video});
  @override
  State<_MusicVideoPlayerScreen> createState() => _MusicVideoPlayerScreenState();
}

class _MusicVideoPlayerScreenState extends State<_MusicVideoPlayerScreen> {
  late final VideoPlayerController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.video.videoUrl));
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _controller.initialize();
      if (!mounted) return;
      await _controller.play();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _error = 'ویدیو بارگذاری نشد. لینک ویدیو را بررسی کنید.');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _videoDark,
    appBar: AppBar(backgroundColor: _videoDark, foregroundColor: _videoGold,
      title: Text(widget.video.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
    body: Center(child: _error != null
      ? Padding(padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70)))
      : !_controller.value.isInitialized
        ? const CircularProgressIndicator(color: _videoGold)
        : AspectRatio(
            aspectRatio: _controller.value.aspectRatio,
            child: Stack(alignment: Alignment.bottomCenter, children: [
              VideoPlayer(_controller),
              Center(child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => IconButton(
                  iconSize: 58,
                  onPressed: () => _controller.value.isPlaying
                    ? _controller.pause() : _controller.play(),
                  icon: Icon(_controller.value.isPlaying
                    ? Icons.pause_circle_filled : Icons.play_circle_fill,
                    color: _videoGold),
                ),
              )),
              VideoProgressIndicator(_controller, allowScrubbing: true,
                padding: const EdgeInsets.only(bottom: 8),
                colors: const VideoProgressColors(playedColor: _videoGold,
                  bufferedColor: Colors.white38, backgroundColor: Colors.white12)),
            ]),
          )),
  );
}
