import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'music_models.dart';

class MusicApiService {
  MusicApiService({required this.sessionToken});

  final String sessionToken;
  static const String _baseUrl = 'https://avakv.ir/music/api';
  static const String _mediaBaseUrl = 'https://avakv.ir/music/';

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    if (sessionToken.isNotEmpty) 'Authorization': 'Bearer $sessionToken',
  };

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

  Future<List<Map<String, dynamic>>> fetchArtists() async {
    final data = await _get('tracks.php');
    final rows = data['artists'];
    if (rows is! List) return [];
    return rows.whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row)).toList();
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

  Future<void> uploadTrack({
    required String title,
    required String artistId,
    required String audioPath,
    String? coverPath,
    bool downloadEnabled = true,
  }) async {
    final request = http.MultipartRequest(
      'POST', Uri.parse('$_baseUrl/tracks.php'),
    )..headers.addAll(_headers)
     ..fields.addAll({
       'action': 'create',
       'title': title,
       'artist_id': artistId,
       'download_enabled': downloadEnabled ? '1' : '0',
     })
     ..files.add(await http.MultipartFile.fromPath('audio_file', audioPath));
    if (coverPath != null) {
      request.files.add(await http.MultipartFile.fromPath('cover_file', coverPath));
    }
    await _sendMultipart(request);
  }

  Future<void> deleteTrack(String id) async {
    await _post('tracks.php', {'action': 'delete', 'id': id});
  }

  Future<void> uploadVideo({
    required String title,
    required String videoPath,
    String? thumbnailPath,
  }) async {
    final request = http.MultipartRequest(
      'POST', Uri.parse('$_baseUrl/videos.php'),
    )..headers.addAll(_headers)
     ..fields.addAll({'action': 'create', 'title': title})
     ..files.add(await http.MultipartFile.fromPath('video_file', videoPath));
    if (thumbnailPath != null) {
      request.files.add(await http.MultipartFile.fromPath(
        'thumbnail_file', thumbnailPath,
      ));
    }
    await _sendMultipart(request);
  }

  Future<void> deleteVideo(String id) async {
    await _post('videos.php', {'action': 'delete', 'id': id});
  }

  Future<void> _sendMultipart(http.MultipartRequest request) async {
    final streamed = await request.send().timeout(const Duration(minutes: 6));
    final response = await http.Response.fromStream(streamed);
    _decodeResponse(response.statusCode, response.body);
  }

  Future<void> _post(String endpoint, Map<String, String> fields) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/$endpoint'),
      headers: _headers,
      body: fields,
    ).timeout(const Duration(seconds: 45));
    _decodeResponse(response.statusCode, response.body);
  }

  Future<Map<String, dynamic>> _get(String endpoint) async {
    final response = await http.get(
      Uri.parse('$_baseUrl/$endpoint'),
      headers: _headers,
    ).timeout(const Duration(seconds: 30));
    return _decodeResponse(response.statusCode, response.body);
  }

  Map<String, dynamic> _decodeResponse(int statusCode, String body) {
    if (statusCode < 200 || statusCode >= 300) {
      String message = 'خطای سرور موسیقی ($statusCode)';
      try {
        final data = jsonDecode(body);
        if (data is Map && data['message'] != null) {
          message = data['message'].toString();
        }
      } catch (_) {}
      throw HttpException(message);
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic> || decoded['success'] != true) {
      final message = decoded is Map ? decoded['message'] : null;
      throw FormatException(
        message?.toString() ?? 'دریافت اطلاعات موسیقی ناموفق بود.',
      );
    }
    return decoded;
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
