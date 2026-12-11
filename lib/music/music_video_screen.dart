import 'package:flutter/material.dart';

const _videoGold = Color(0xFFFFC247);
const _videoDark = Color(0xFF080808);
const _videoPanel = Color(0xFF191613);

/// Video catalogue model. Playback can be connected when the video files/URLs are supplied.
class MusicVideo {
  final String id;
  final String title;
  final String artist;
  final String videoUrl;
  final String? thumbnailUrl;

  const MusicVideo({
    required this.id,
    required this.title,
    required this.artist,
    required this.videoUrl,
    this.thumbnailUrl,
  });
}

class MusicVideoScreen extends StatelessWidget {
  final List<MusicVideo> videos;

  const MusicVideoScreen({super.key, this.videos = const []});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _videoDark,
      appBar: AppBar(
        backgroundColor: _videoDark,
        foregroundColor: _videoGold,
        centerTitle: true,
        title: const Text(
          'موزیک‌ویدیوهای آوای کویر',
          style: TextStyle(color: _videoGold, fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: videos.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: _videoPanel,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: _videoGold.withOpacity(.45)),
                    ),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.ondemand_video_rounded,
                            color: _videoGold, size: 62),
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
                          'این بخش آماده اضافه‌شدن ویدیوهای آوای کویر است. '
                          'با دریافت فایل یا لینک ویدیوها، فهرست و پخش‌کننده را فعال می‌کنیم.',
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
                    const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final video = videos[index];
                  return Container(
                    decoration: BoxDecoration(
                      color: _videoPanel,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _videoGold.withOpacity(.25)),
                    ),
                    child: ListTile(
                      leading: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: Colors.black45,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.play_circle_fill,
                            color: _videoGold, size: 34),
                      ),
                      title: Text(video.title,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                      subtitle: Text(video.artist,
                          style: const TextStyle(color: Colors.white60)),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
