import 'dart:convert';

import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio_background/just_audio_background.dart';

import 'music/music_screen.dart';

const _gold = Color(0xFFFFC247);
const _dark = Color(0xFF080808);
const _storage = FlutterSecureStorage();
const _tokenKey = 'avaye_kavir_music_manager_token';
const _userKey = 'avaye_kavir_music_manager_user';
const _reservationLogin = 'https://avakv.ir/avaye-kavir-api/login.php';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Audio notification setup must never prevent the app's first screen from opening.
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'ir.avayekavir.music.playback',
      androidNotificationChannelName: 'پخش موسیقی آوای کویر',
      androidNotificationOngoing: true,
    ).timeout(const Duration(seconds: 8));
  } catch (error, stackTrace) {
    debugPrint('Audio background initialization skipped: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  runApp(const AvayeKavirMusicApp());
}

class AvayeKavirMusicApp extends StatelessWidget {
  const AvayeKavirMusicApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'موسیقی آوای کویر',
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: _dark,
      colorScheme: ColorScheme.fromSeed(seedColor: _gold, brightness: Brightness.dark),
      appBarTheme: const AppBarTheme(backgroundColor: _dark, foregroundColor: _gold),
      useMaterial3: true,
    ),
    builder: (context, child) => Directionality(
      textDirection: TextDirection.rtl,
      child: child ?? const SizedBox.shrink(),
    ),
    home: const MusicHome(),
  );
}

class MusicHome extends StatefulWidget {
  const MusicHome({super.key});

  @override
  State<MusicHome> createState() => _MusicHomeState();
}

class _MusicHomeState extends State<MusicHome> {
  String? _token;
  Map<String, dynamic>? _user;
  bool _checkingSession = true;

  bool get _isAdmin {
    final role = (_user?['role'] ?? '').toString().toLowerCase();
    return role == 'admin' || role == 'manager';
  }

  @override
  void initState() {
    super.initState();
    _restoreManager();
  }

  Future<void> _restoreManager() async {
    try {
      final token = await _storage.read(key: _tokenKey);
      final rawUser = await _storage.read(key: _userKey);
      if (token != null && token.isNotEmpty && rawUser != null) {
        final decoded = jsonDecode(rawUser);
        if (decoded is Map) {
          _token = token;
          _user = Map<String, dynamic>.from(decoded);
        }
      }
    } catch (error) {
      debugPrint('Could not restore manager session: $error');
      // A damaged or unavailable secure-storage entry must not block startup.
      try {
        await _storage.delete(key: _tokenKey);
        await _storage.delete(key: _userKey);
      } catch (deleteError) {
        debugPrint('Could not clear stored manager session: $deleteError');
      }
    } finally {
      if (mounted) setState(() => _checkingSession = false);
    }
  }

  Future<void> _managerLogin() async {
    final username = TextEditingController();
    final password = TextEditingController();
    bool busy = false;
    bool hidePassword = true;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          backgroundColor: const Color(0xFF191613),
          title: const Text('ورود مدیر', style: TextStyle(color: _gold, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('برای افزودن یا حذف آهنگ و موزیک‌ویدئو وارد حساب مدیر شوید.', style: TextStyle(color: Colors.white70, height: 1.7)),
              const SizedBox(height: 14),
              TextField(controller: username, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'نام کاربری')),
              const SizedBox(height: 10),
              TextField(
                controller: password,
                obscureText: hidePassword,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: 'رمز عبور',
                  suffixIcon: IconButton(
                    onPressed: () => refresh(() => hidePassword = !hidePassword),
                    icon: Icon(hidePassword ? Icons.visibility : Icons.visibility_off),
                  ),
                ),
              ),
              if (busy) const Padding(padding: EdgeInsets.only(top: 16), child: CircularProgressIndicator(color: _gold)),
            ],
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(dialogContext), child: const Text('انصراف')),
            FilledButton(
              onPressed: busy ? null : () async {
                if (username.text.trim().isEmpty || password.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نام کاربری و رمز عبور را وارد کنید.')));
                  return;
                }
                refresh(() => busy = true);
                try {
                  final response = await http.post(
                    Uri.parse(_reservationLogin),
                    headers: {'Accept': 'application/json', 'Content-Type': 'application/json'},
                    body: jsonEncode({'username': username.text.trim(), 'password': password.text}),
                  ).timeout(const Duration(seconds: 25));
                  final data = jsonDecode(response.body);
                  if (response.statusCode != 200 || data is! Map || data['success'] != true) {
                    throw Exception(data is Map ? (data['message'] ?? 'ورود ناموفق بود.') : 'پاسخ سرور معتبر نیست.');
                  }
                  final token = data['token']?.toString() ?? '';
                  final rawUser = data['user'];
                  if (token.isEmpty || rawUser is! Map) throw Exception('اطلاعات ورود ناقص است.');
                  final user = Map<String, dynamic>.from(rawUser);
                  final role = (user['role'] ?? '').toString().toLowerCase();
                  if (role != 'admin' && role != 'manager') throw Exception('این حساب دسترسی مدیریت ندارد.');
                  if (dialogContext.mounted) Navigator.pop(dialogContext, {'token': token, 'user': user});
                } catch (error) {
                  refresh(() => busy = false);
                  if (dialogContext.mounted) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('ورود انجام نشد: $error')));
                  }
                }
              },
              child: const Text('ورود'),
            ),
          ],
        ),
      ),
    );
    username.dispose();
    password.dispose();
    if (result != null && mounted) {
      _token = result['token'] as String;
      _user = Map<String, dynamic>.from(result['user'] as Map);
      await _storage.write(key: _tokenKey, value: _token);
      await _storage.write(key: _userKey, value: jsonEncode(_user));
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ورود مدیر موفق بود.')));
    }
  }

  Future<void> _logoutManager() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
    if (!mounted) return;
    setState(() { _token = null; _user = null; });
  }

  Future<void> _openReservations() async {
    try {
      const intent = AndroidIntent(
        action: 'android.intent.action.MAIN',
        category: 'android.intent.category.LAUNCHER',
        package: 'ir.avayekavir.avaye_kavir',
      );
      await intent.launch();
    } catch (_) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF191613),
          title: const Text('اپلیکیشن رزرو نصب نیست', style: TextStyle(color: _gold)),
          content: const Text('برای ورود به بخش رزرو، ابتدا اپلیکیشن «مراسمات آوای کویر» را روی همین گوشی نصب کنید.'),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('متوجه شدم'))],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingSession) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(color: _gold)));
    }
    return Scaffold(
      body: MusicScreen(
        key: ValueKey(_token ?? 'public-music'),
        sessionToken: _token ?? '',
        isAdmin: _isAdmin,
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const GlobalMusicMiniPlayer(),
            Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: const BoxDecoration(
            color: Color(0xFF14110D),
            border: Border(top: BorderSide(color: Color(0x55FFC247))),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openReservations,
                  icon: const Icon(Icons.calendar_month_rounded),
                  label: const Text('رزرو مراسم'),
                  style: OutlinedButton.styleFrom(foregroundColor: _gold, side: const BorderSide(color: _gold)),
                ),
              ),
              const SizedBox(width: 10),
              if (_isAdmin)
                IconButton(
                  tooltip: 'خروج مدیر',
                  onPressed: _logoutManager,
                  icon: const Icon(Icons.logout_rounded, color: Colors.white70),
                )
              else
                IconButton(
                  tooltip: 'ورود مدیر',
                  onPressed: _managerLogin,
                  icon: const Icon(Icons.admin_panel_settings_outlined, color: _gold),
                ),
            ],
          ),
          ),
          ],
        ),
      ),
    );
  }
}
