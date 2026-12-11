import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'music_screen.dart';

/// Downloads tracks into the app's private documents folder for offline playback.
class MusicDownloadCache {
  MusicDownloadCache._();
  static final MusicDownloadCache instance = MusicDownloadCache._();

  final ValueNotifier<Set<String>> downloadedIds = ValueNotifier(<String>{});
  final ValueNotifier<Set<String>> downloadingIds = ValueNotifier(<String>{});
  final Map<String, String> _paths = {};
  bool _loaded = false;

  String _safeId(String id) => id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

  Future<Directory> _directory() async {
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory('${root.path}/music_downloads');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> refresh(List<MusicTrack> tracks) async {
    final dir = await _directory();
    final ids = <String>{};
    for (final track in tracks) {
      final file = File('${dir.path}/${_safeId(track.id)}.mp3');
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
    if (await File(path).exists()) return path;
    _paths.remove(id);
    downloadedIds.value = {...downloadedIds.value}..remove(id);
    return null;
  }

  Future<void> download(MusicTrack track) async {
    if (downloadingIds.value.contains(track.id)) return;
    downloadingIds.value = {...downloadingIds.value, track.id};
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    final dir = await _directory();
    final target = File('${dir.path}/${_safeId(track.id)}.mp3');
    final temp = File('${target.path}.part');
    try {
      final uri = Uri.parse(track.audioUrl);
      if (uri.scheme != 'https' && uri.scheme != 'http') {
        throw const FormatException('آدرس دانلود معتبر نیست.');
      }
      final request = await client.getUrl(uri).timeout(const Duration(seconds: 25));
      final response = await request.close().timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('خطای سرور هنگام دانلود: ${response.statusCode}');
      }
      final sink = temp.openWrite();
      await sink.addStream(response);
      await sink.flush();
      await sink.close();
      if (await temp.length() == 0) throw const FormatException('فایل دانلودشده خالی است.');
      if (await target.exists()) await target.delete();
      await temp.rename(target.path);
      _paths[track.id] = target.path;
      downloadedIds.value = {...downloadedIds.value, track.id};
    } catch (_) {
      if (await temp.exists()) await temp.delete();
      rethrow;
    } finally {
      client.close(force: true);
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
