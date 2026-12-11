import 'dart:convert';
import 'dart:io';

import 'music_models.dart';

class MusicApiService {
  MusicApiService({required this.sessionToken});

  final String sessionToken;
  static const String _baseUrl = 'https://avakv.ir/music/api';
  static const String _mediaBaseUrl = 'https://avakv.ir/music/';

  Future<List<MusicTrack>> fetchTracks() async {
    final data = await _get('tracks.php');
    final rows = data['tracks'];
    if (rows is! List) {
      throw const FormatException('پاسخ فهرست آهنگ‌ها معتبر نیست.');
    }

    return rows.whereType<Map>().map((row) {
      final item = Map<String, dynamic>.from(row);
      return MusicTrack(
        id: '${item['id'] ?? ''}',
        title: '${item['title'] ?? 'بدون عنوان'}',
        artist: '${item['artist'] ?? item['artist_name'] ?? 'آوای کویر'}',
        audioUrl: _absoluteUrl('${item['audio_url'] ?? ''}'),
        artworkUrl: _optionalUrl(
          item['artwork_url'] ?? item['cover_url'] ?? item['cover'],
        ),
      );
    }).where((track) =>
        track.id.isNotEmpty && track.audioUrl.isNotEmpty).toList();
  }

  Future<List<MusicVideo>> fetchVideos() async {
    final data = await _get('videos.php');
    final rows = data['videos'];
    if (rows is! List) {
      throw const FormatException('پاسخ فهرست ویدئوها معتبر نیست.');
    }

    return rows.whereType<Map>().map((row) {
      final item = Map<String, dynamic>.from(row);
      return MusicVideo(
        id: '${item['id'] ?? ''}',
        title: '${item['title'] ?? 'بدون عنوان'}',
        artist: '${item['artist'] ?? item['artist_name'] ?? 'آوای کویر'}',
        videoUrl: _absoluteUrl('${item['video_url'] ?? ''}'),
        thumbnailUrl: _optionalUrl(
          item['thumbnail_url'] ?? item['cover_url'],
        ),
      );
    }).where((video) =>
        video.id.isNotEmpty && video.videoUrl.isNotEmpty).toList();
  }

  Future<Map<String, dynamic>> _get(String endpoint) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client
          .getUrl(Uri.parse('$_baseUrl/$endpoint'))
          .timeout(const Duration(seconds: 15));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (sessionToken.isNotEmpty) {
        request.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer $sessionToken',
        );
      }
      final response =
          await request.close().timeout(const Duration(seconds: 20));
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'خطای سرور موسیقی (${response.statusCode})',
        );
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic> || decoded['success'] != true) {
        final message = decoded is Map ? decoded['message'] : null;
        throw FormatException(
          message?.toString() ?? 'دریافت اطلاعات موسیقی ناموفق بود.',
        );
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  String _absoluteUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || value.trim().isEmpty) return '';
    final resolved = uri.hasScheme
        ? uri
        : Uri.parse(_mediaBaseUrl).resolveUri(uri);
    if (resolved.scheme != 'https' ||
        resolved.host.toLowerCase() != 'avakv.ir') {
      return '';
    }
    return resolved.toString();
  }

  String? _optionalUrl(dynamic value) {
    if (value == null || value.toString().trim().isEmpty) return null;
    final url = _absoluteUrl(value.toString());
    return url.isEmpty ? null : url;
  }
}
