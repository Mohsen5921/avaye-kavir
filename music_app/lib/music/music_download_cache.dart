import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'music_models.dart';

/// Keeps downloaded tracks in the app-private documents directory.
class MusicDownloadCache {
  MusicDownloadCache._();
  static final MusicDownloadCache instance = MusicDownloadCache._();

  static const int _maxDownloadBytes = 50 * 1024 * 1024;

  final ValueNotifier<Set<String>> downloadedIds =
      ValueNotifier(<String>{});
  final ValueNotifier<Set<String>> downloadingIds =
      ValueNotifier(<String>{});
  final Map<String, String> _paths = {};
  bool _loaded = false;

  // Base64 avoids collisions between different IDs that sanitize to the
  // same filename (for example "a/b" and "a_b").
  String _fileName(String id) =>
      '${base64Url.encode(utf8.encode(id)).replaceAll('=', '')}.mp3';

  Future<Directory> _directory() async {
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory('${root.path}/music_downloads');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> refresh(List<MusicTrack> tracks) async {
    final dir = await _directory();
    final ids = <String>{};
    _paths.clear();
    for (final track in tracks) {
      final file = File('${dir.path}/${_fileName(track.id)}');
      if (await file.exists() && await file.length() > 0) {
        ids.add(track.id);
        _paths[track.id] = file.path;
      }
    }
    downloadedIds.value = ids;
    _loaded = true;
  }

  Future<String?> localPath(String id) async {
    if (!_loaded) await refresh(const []);
    final path = _paths[id];
    if (path == null) return null;
    final file = File(path);
    if (await file.exists() && await file.length() > 0) return path;
    _paths.remove(id);
    downloadedIds.value = {...downloadedIds.value}..remove(id);
    return null;
  }

  Future<void> download(MusicTrack track) async {
    if (downloadingIds.value.contains(track.id)) return;
    downloadingIds.value = {...downloadingIds.value, track.id};

    HttpClient? client;
    File? temp;
    try {
      final uri = Uri.tryParse(track.audioUrl);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.toLowerCase() != 'avakv.ir') {
        throw const FormatException('آدرس دانلود معتبر نیست.');
      }

      final dir = await _directory();
      final target = File('${dir.path}/${_fileName(track.id)}');
      temp = File('${target.path}.part');
      client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 20);

      final request = await client.getUrl(uri).timeout(
        const Duration(seconds: 25),
      );
      request.headers.set(HttpHeaders.acceptHeader, 'audio/mpeg, audio/*');
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );

      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'خطای سرور هنگام دانلود: ${response.statusCode}',
        );
      }
      if (response.contentLength > _maxDownloadBytes) {
        throw const FormatException('حجم آهنگ بیشتر از ۵۰ مگابایت است.');
      }

      final sink = temp.openWrite();
      var received = 0;
      try {
        await for (final chunk in response) {
          received += chunk.length;
          if (received > _maxDownloadBytes) {
            throw const FormatException(
              'حجم آهنگ بیشتر از ۵۰ مگابایت است.',
            );
          }
          sink.add(chunk);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (received == 0) {
        throw const FormatException('فایل دانلودشده خالی است.');
      }
      if (await target.exists()) await target.delete();
      await temp.rename(target.path);
      _paths[track.id] = target.path;
      downloadedIds.value = {...downloadedIds.value, track.id};
    } catch (_) {
      if (temp != null && await temp.exists()) {
        await temp.delete();
      }
      rethrow;
    } finally {
      client?.close(force: true);
      downloadingIds.value = {...downloadingIds.value}..remove(track.id);
    }
  }

  Future<void> delete(MusicTrack track) async {
    final path = await localPath(track.id);
    if (path != null) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    _paths.remove(track.id);
    downloadedIds.value = {...downloadedIds.value}..remove(track.id);
  }
}
