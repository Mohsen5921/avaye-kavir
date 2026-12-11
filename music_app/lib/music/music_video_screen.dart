import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:video_player/video_player.dart';

import 'music_api_service.dart';
import 'music_models.dart';

const _videoGold = Color(0xFFFFC247);
const _videoDark = Color(0xFF080808);
const _videoPanel = Color(0xFF191613);

class MusicVideoScreen extends StatefulWidget {
  final String sessionToken;
  final bool isAdmin;
  const MusicVideoScreen({super.key, required this.sessionToken, this.isAdmin = false});

  @override
  State<MusicVideoScreen> createState() => _MusicVideoScreenState();
}

class _MusicVideoScreenState extends State<MusicVideoScreen> {
  List<MusicVideo> videos = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _loadVideos();
  }

  Future<void> _loadVideos() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await MusicApiService(
        sessionToken: widget.sessionToken,
      ).fetchVideos();
      if (!mounted) return;
      setState(() {
        videos = result;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.toString();
      });
    }
  }

  Future<void> _addVideo() async {
    final titleController = TextEditingController();
    String? videoPath;
    String? thumbnailPath;
    bool uploading = false;
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          backgroundColor: _videoPanel,
          title: const Text('افزودن موزیک‌ویدیو', style: TextStyle(color: _videoGold)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: titleController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'عنوان ویدیو',
                  labelStyle: TextStyle(color: Colors.white70),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: uploading ? null : () async {
                  final result = await FilePicker.platform.pickFiles(
                    type: FileType.video,
                  );
                  if (result != null && result.files.single.path != null) {
                    refresh(() => videoPath = result.files.single.path);
                  }
                },
                icon: const Icon(Icons.video_file, color: _videoGold),
                label: Text(videoPath == null ? 'انتخاب فایل ویدیو' : 'ویدیو انتخاب شد'),
              ),
              OutlinedButton.icon(
                onPressed: uploading ? null : () async {
                  final result = await FilePicker.platform.pickFiles(type: FileType.image);
                  if (result != null && result.files.single.path != null) {
                    refresh(() => thumbnailPath = result.files.single.path);
                  }
                },
                icon: const Icon(Icons.image_outlined, color: _videoGold),
                label: Text(thumbnailPath == null ? 'تصویر بندانگشتی (اختیاری)' : 'تصویر انتخاب شد'),
              ),
              if (uploading) const Padding(
                padding: EdgeInsets.only(top: 12),
                child: CircularProgressIndicator(color: _videoGold),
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
                if (titleController.text.trim().isEmpty || videoPath == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('عنوان و فایل ویدیو را انتخاب کنید.')),
                  );
                  return;
                }
                refresh(() => uploading = true);
                try {
                  await MusicApiService(sessionToken: widget.sessionToken).uploadVideo(
                    title: titleController.text.trim(),
                    videoPath: videoPath!,
                    thumbnailPath: thumbnailPath,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                } catch (error) {
                  refresh(() => uploading = false);
                  if (mounted) ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(content: Text('بارگذاری ویدیو ناموفق بود: $error')),
                  );
                }
              },
              child: const Text('بارگذاری ویدیو'),
            ),
          ],
        ),
      ),
    );
    titleController.dispose();
    if (accepted == true && mounted) {
      await _loadVideos();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ویدیو با موفقیت اضافه شد.')),
      );
    }
  }

  Future<void> _deleteVideo(MusicVideo video) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _videoPanel,
        title: const Text('حذف ویدیو', style: TextStyle(color: _videoGold)),
        content: Text('«${video.title}» حذف شود؟', style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('انصراف')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await MusicApiService(sessionToken: widget.sessionToken).deleteVideo(video.id);
      await _loadVideos();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حذف ویدیو ناموفق بود: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _videoDark,
    appBar: AppBar(
      backgroundColor: _videoDark,
      foregroundColor: _videoGold,
      centerTitle: true,
      actions: [
        if (widget.isAdmin) IconButton(
          tooltip: 'افزودن ویدیو',
          onPressed: _addVideo,
          icon: const Icon(Icons.add_circle_outline, color: _videoGold),
        ),
      ],
      title: const Text(
        'موزیک‌ویدیوهای آوای کویر',
        style: TextStyle(color: _videoGold, fontWeight: FontWeight.bold),
      ),
    ),
    body: SafeArea(
      child: loading
          ? const Center(child: CircularProgressIndicator(color: _videoGold))
          : error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'دریافت ویدئوها ناموفق بود: $error',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadVideos,
                          child: const Text('تلاش دوباره'),
                        ),
                      ],
                    ),
                  ),
                )
              : videos.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: _videoPanel,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: _videoGold.withOpacity(.45),
                            ),
                          ),
                          child: const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.ondemand_video_rounded,
                                color: _videoGold,
                                size: 62,
                              ),
                              SizedBox(height: 16),
                              Text(
                                'آرشیو موزیک‌ویدیوها',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 9),
                              Text(
                                'با اضافه‌شدن ویدئوها، پخش آنلاین از همین بخش انجام می‌شود.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white60,
                                  height: 1.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: videos.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final video = videos[index];
                        return Material(
                          color: _videoPanel,
                          borderRadius: BorderRadius.circular(16),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    _MusicVideoPlayerScreen(video: video),
                              ),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 116,
                                  height: 78,
                                  child: video.thumbnailUrl == null
                                      ? const ColoredBox(
                                          color: Colors.black45,
                                          child: Icon(
                                            Icons.play_circle_fill,
                                            color: _videoGold,
                                            size: 40,
                                          ),
                                        )
                                      : Image.network(
                                          video.thumbnailUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const ColoredBox(
                                            color: Colors.black45,
                                            child: Icon(
                                              Icons.movie,
                                              color: _videoGold,
                                              size: 35,
                                            ),
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        video.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        video.artist,
                                        style: const TextStyle(
                                          color: Colors.white60,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (widget.isAdmin) IconButton(
                                  tooltip: 'حذف ویدیو',
                                  onPressed: () => _deleteVideo(video),
                                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: Icon(
                                    Icons.play_circle_fill,
                                    color: _videoGold,
                                    size: 30,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
    ),
  );
}

class _MusicVideoPlayerScreen extends StatefulWidget {
  final MusicVideo video;
  const _MusicVideoPlayerScreen({required this.video});

  @override
  State<_MusicVideoPlayerScreen> createState() =>
      _MusicVideoPlayerScreenState();
}

class _MusicVideoPlayerScreenState extends State<_MusicVideoPlayerScreen> {
  late final VideoPlayerController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.video.videoUrl),
    );
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _controller.initialize();
      if (!mounted) return;
      await _controller.play();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'ویدیو بارگذاری نشد. لینک ویدیو را بررسی کنید.';
        });
      }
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
    appBar: AppBar(
      backgroundColor: _videoDark,
      foregroundColor: _videoGold,
      title: Text(
        widget.video.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
    body: Center(
      child: _error != null
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
            )
          : !_controller.value.isInitialized
              ? const CircularProgressIndicator(color: _videoGold)
              : AspectRatio(
                  aspectRatio: _controller.value.aspectRatio,
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      VideoPlayer(_controller),
                      Center(
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (context, _) => IconButton(
                            iconSize: 58,
                            onPressed: () => _controller.value.isPlaying
                                ? _controller.pause()
                                : _controller.play(),
                            icon: Icon(
                              _controller.value.isPlaying
                                  ? Icons.pause_circle_filled
                                  : Icons.play_circle_fill,
                              color: _videoGold,
                            ),
                          ),
                        ),
                      ),
                      VideoProgressIndicator(
                        _controller,
                        allowScrubbing: true,
                        padding: const EdgeInsets.only(bottom: 8),
                        colors: const VideoProgressColors(
                          playedColor: _videoGold,
                          bufferedColor: Colors.white38,
                          backgroundColor: Colors.white12,
                        ),
                      ),
                    ],
                  ),
                ),
    ),
  );
}
