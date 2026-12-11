import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'music/music_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Audio background setup must never prevent the reservation app from opening.
  // Some Android devices can delay or fail the native audio-service handshake.
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'ir.avakv.music.playback',
      androidNotificationChannelName: 'پخش موسیقی آوای کویر',
      androidNotificationOngoing: true,
    ).timeout(const Duration(seconds: 5));
  } on TimeoutException {
    debugPrint('Audio background initialization timed out; starting app anyway.');
  } catch (error, stackTrace) {
    debugPrint('Audio background initialization failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  runApp(const AvayeKavirApp());
}

const Color gold = Color(0xFFFFC247);
const Color goldLight = Color(0xFFFFD77A);
const Color dark = Color(0xFF080808);
const Color panel = Color(0xFF191613);
const String apiBaseUrl = 'https://avakv.ir/avaye-kavir-api';

const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
const String _sessionTokenKey = 'avk_session_token';
const String _sessionUserKey = 'avk_session_user';

Future<void> _clearSavedSession() async {
  await _secureStorage.delete(key: _sessionTokenKey);
  await _secureStorage.delete(key: _sessionUserKey);
}

class AvayeKavirApp extends StatelessWidget {
  const AvayeKavirApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'مراسمات آوای کویر',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: dark,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: gold,
          brightness: Brightness.dark,
        ),
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            Expanded(child: child ?? const SizedBox.shrink()),
            const GlobalMusicMiniPlayer(),
          ],
        ),
      ),
      home: const SessionGate(),
    );
  }
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  bool _loading = true;
  String? _token;
  Map<String, dynamic>? _user;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    HttpClient? client;
    try {
      final token = await _secureStorage.read(key: _sessionTokenKey);
      final userJson = await _secureStorage.read(key: _sessionUserKey);
      if (token == null || token.isEmpty || userJson == null) {
        await _clearSavedSession();
        return;
      }

      final decoded = jsonDecode(userJson);
      if (decoded is! Map) {
        await _clearSavedSession();
        return;
      }

      // Keep the encrypted local session available if the phone is temporarily offline.
      _token = token;
      _user = Map<String, dynamic>.from(decoded);

      // Validate the saved token when the server is reachable. A revoked or expired
      // token must not keep an account open on this device.
      client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
      try {
        final request = await client
            .getUrl(Uri.parse('$apiBaseUrl/me.php'))
            .timeout(const Duration(seconds: 8));
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        final response = await request.close().timeout(
          const Duration(seconds: 8),
        );
        final responseText = await utf8.decoder.bind(response).join();
        final responseData = jsonDecode(responseText);

        if (response.statusCode == 401 || response.statusCode == 403) {
          await _clearSavedSession();
          _token = null;
          _user = null;
        } else if (response.statusCode == 200 &&
            responseData is Map &&
            responseData['success'] == true &&
            responseData['user'] is Map) {
          _user = Map<String, dynamic>.from(responseData['user'] as Map);
          await _secureStorage.write(
            key: _sessionUserKey,
            value: jsonEncode(_user),
          );
        }
      } catch (_) {
        // No internet/server response: keep the encrypted local session and retry
        // the API when the user opens an online feature.
      }
    } catch (_) {
      try { await _clearSavedSession(); } catch (_) {}
      _token = null;
      _user = null;
    } finally {
      client?.close(force: true);
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: dark,
        body: Center(child: CircularProgressIndicator(color: gold)),
      );
    }
    if (_token != null && _user != null) {
      return HomeScreen(user: _user!, token: _token!);
    }
    return const LoginScreen();
  }
}

class LogoView extends StatelessWidget {
  final double size;
  const LogoView({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        'assets/images/logo.png',
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Icon(
          Icons.music_note,
          color: gold,
          size: size * 0.55,
        ),
      ),
    );
  }
}

class MusicDecoration extends StatelessWidget {
  const MusicDecoration({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: MusicPainter(),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class MusicPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = gold.withOpacity(0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    for (int i = 0; i < 5; i++) {
      final path = Path();
      final y = size.height * 0.75 + i * 9.0;
      path.moveTo(-20, y + 35);
      path.cubicTo(
        size.width * 0.25,
        y - 40,
        size.width * 0.65,
        y + 75,
        size.width + 20,
        y - 25,
      );
      canvas.drawPath(path, paint);
    }

    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    const notes = ['♫', '♪', '♬', '♪', '♫'];
    for (int i = 0; i < notes.length; i++) {
      textPainter.text = TextSpan(
        text: notes[i],
        style: TextStyle(
          color: gold.withOpacity(0.7),
          fontSize: 27 + (i % 2) * 10,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(
          size.width * (0.12 + i * 0.19),
          size.height * (0.76 + (i % 3) * 0.055),
        ),
      );
    }

    final dunePaint = Paint()
      ..color = gold.withOpacity(0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final dune = Path()
      ..moveTo(0, size.height * 0.94)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.80,
        size.width * 0.65,
        size.height * 0.94,
      )
      ..quadraticBezierTo(
        size.width * 0.85,
        size.height * 1.02,
        size.width,
        size.height * 0.89,
      );
    canvas.drawPath(dune, dunePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final usernameController = TextEditingController();
  final passwordController = TextEditingController();
  bool rememberMe = true;
  bool hidePassword = true;
  bool isLoading = false;

  Future<void> login() async {
    final username = usernameController.text.trim();
    final password = passwordController.text;

    if (username.isEmpty || password.isEmpty) {
      _showMessage('نام کاربری و رمز عبور را وارد کنید');
      return;
    }

    setState(() => isLoading = true);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);

    try {
      final request = await client
          .postUrl(Uri.parse('$apiBaseUrl/login.php'))
          .timeout(const Duration(seconds: 20));
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.write(jsonEncode({
        'username': username,
        'password': password,
      }));

      final response = await request.close().timeout(
            const Duration(seconds: 20),
          );
      final responseText = await utf8.decoder.bind(response).join();
      final decoded = jsonDecode(responseText);
      if (decoded is! Map) {
        throw const FormatException('پاسخ سرور معتبر نیست');
      }
      final data = Map<String, dynamic>.from(decoded);

      if (!mounted) return;
      if (response.statusCode == 200 && data['success'] == true) {
        final token = data['token']?.toString() ?? '';
        final rawUser = data['user'];
        if (token.isEmpty || rawUser is! Map) {
          throw const FormatException('اطلاعات ورود ناقص است');
        }
        final user = Map<String, dynamic>.from(rawUser);
        try {
          if (rememberMe) {
            await _secureStorage.write(key: _sessionTokenKey, value: token);
            await _secureStorage.write(
              key: _sessionUserKey,
              value: jsonEncode(user),
            );
          } else {
            await _clearSavedSession();
          }
        } catch (_) {
          if (mounted) {
            _showMessage('ورود انجام شد، اما ذخیره امن نشست ممکن نشد.');
          }
        }
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => HomeScreen(user: user, token: token),
          ),
        );
      } else {
        _showMessage(data['message']?.toString() ?? 'ورود انجام نشد');
      }
    } on TimeoutException {
      if (mounted) _showMessage('زمان اتصال به سرور تمام شد');
    } on SocketException {
      if (mounted) _showMessage('اتصال اینترنت را بررسی کنید');
    } on FormatException {
      if (mounted) _showMessage('پاسخ دریافتی از سرور قابل خواندن نیست');
    } catch (_) {
      if (mounted) _showMessage('خطا در ارتباط با سرور. دوباره تلاش کنید.');
    } finally {
      client.close(force: true);
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    usernameController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: MusicDecoration()),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 20,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 12),
                        const LogoView(size: 210),
                        const SizedBox(height: 8),
                        const Text(
                          'مراسمات آوای کویر',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: gold,
                            fontSize: 27,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'سامانه مدیریت اجراها و رزرو مراسم',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: goldLight, fontSize: 15),
                        ),
                        const SizedBox(height: 38),
                        _loginField(
                          controller: usernameController,
                          label: 'نام کاربری',
                          icon: Icons.person_outline,
                        ),
                        const SizedBox(height: 18),
                        _loginField(
                          controller: passwordController,
                          label: 'رمز عبور',
                          icon: Icons.lock_outline,
                          obscure: hidePassword,
                          suffix: IconButton(
                            onPressed: () => setState(
                              () => hidePassword = !hidePassword,
                            ),
                            icon: Icon(
                              hidePassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              color: gold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Checkbox(
                              value: rememberMe,
                              activeColor: gold,
                              checkColor: Colors.black,
                              onChanged: (value) => setState(
                                () => rememberMe = value ?? false,
                              ),
                            ),
                            const Text(
                              'مرا به خاطر بسپار',
                              style: TextStyle(fontSize: 14),
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        SizedBox(
                          width: double.infinity,
                          height: 58,
                          child: ElevatedButton(
                            onPressed: isLoading ? null : login,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: gold,
                              foregroundColor: Colors.black,
                              disabledBackgroundColor: gold.withOpacity(0.55),
                              elevation: 8,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                            ),
                            child: isLoading
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.black,
                                    ),
                                  )
                                : const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        'ورود',
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      SizedBox(width: 12),
                                      Icon(Icons.login),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 145),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _loginField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscure = false,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      textAlign: TextAlign.right,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white60),
        prefixIcon: Icon(icon, color: gold),
        suffixIcon: suffix,
        filled: true,
        fillColor: panel.withOpacity(0.85),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(35),
          borderSide: BorderSide(color: gold.withOpacity(0.75)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(35),
          borderSide: const BorderSide(color: gold, width: 2),
        ),
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  final Map<String, dynamic> user;
  final String token;

  const HomeScreen({
    super.key,
    required this.user,
    required this.token,
  });

  static const List<Map<String, dynamic>> items = [
    {
      'title': 'پخش موسیقی',
      'subtitle': 'آهنگ‌ها و موزیک‌ویدیوها',
      'icon': Icons.library_music_rounded,
    },
    {
      'title': 'ثبت رزرو جدید',
      'subtitle': 'ثبت اجرای تازه',
      'icon': Icons.add_box_rounded,
    },
    {
      'title': 'تقویم اجراها',
      'subtitle': 'برنامه زمان‌بندی مراسم',
      'icon': Icons.calendar_month_rounded,
    },
    {
      'title': 'اعضای ارکستر',
      'subtitle': 'مدیریت اعضا و حساب‌ها',
      'icon': Icons.groups_rounded,
    },
    {
      'title': 'گزارش‌ها',
      'subtitle': 'آمار رزروها و دریافتی‌ها',
      'icon': Icons.insert_chart_rounded,
    },
    {
      'title': 'تنظیمات',
      'subtitle': 'حساب کاربری و امنیت',
      'icon': Icons.tune_rounded,
    },
  ];

  Future<void> _logout(BuildContext context) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5);

    // Always end the local session, even if the server is temporarily unavailable.
    try {
      final request = await client
          .postUrl(Uri.parse('$apiBaseUrl/logout.php'))
          .timeout(const Duration(seconds: 7));
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(
        const Duration(seconds: 7),
      );
      await utf8.decoder.bind(response).join();
    } catch (_) {
      // Local logout must not be blocked by a network/API error.
    } finally {
      client.close(force: true);
      try {
        await _clearSavedSession();
      } catch (_) {}
      if (context.mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    final fullName = user['full_name']?.toString() ?? 'کاربر';
    final isAdmin = user['role']?.toString() == 'admin';
    final role = isAdmin ? 'مدیر اصلی' : 'عضو ارکستر';
    final visibleItems = isAdmin
        ? items
        : items.where((item) => item['title'] != 'اعضای ارکستر').toList();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 52,
        backgroundColor: dark,
        elevation: 0,
        title: const Text(
          'مراسمات آوای کویر',
          style: TextStyle(
            color: gold,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'خروج از حساب',
            icon: const Icon(Icons.logout, color: gold),
            onPressed: () => _logout(context),
          ),
        ],
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: MusicDecoration()),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
              child: Column(
                children: [
                  const LogoView(size: 100),
                  const SizedBox(height: 3),
                  const Text(
                    'مراسمات آوای کویر',
                    style: TextStyle(
                      color: gold,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'سامانه مدیریت اجراها و رزرو مراسم',
                    style: TextStyle(color: goldLight, fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    height: 76,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF302316), Color(0xFF17120D)],
                      ),
                      borderRadius: BorderRadius.circular(19),
                      border: Border.all(color: gold.withOpacity(0.8)),
                    ),
                    child: Row(
                      children: [
                        ProfilePhotoControl(
                          token: token,
                          user: user,
                          radius: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'خوش آمدید، $fullName',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: gold,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                role,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_left, color: gold, size: 25),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  LatestReservationsPreview(token: token, user: user),
                  const SizedBox(height: 14),
                  DashboardReservationCounters(token: token, user: user),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 1,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.transparent, gold.withOpacity(0.55)],
                            ),
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'دسترسی سریع',
                          style: TextStyle(
                            color: goldLight,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          height: 1,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [gold.withOpacity(0.55), Colors.transparent],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: visibleItems.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 13,
                      mainAxisSpacing: 13,
                      childAspectRatio: 1.32,
                    ),
                    itemBuilder: (context, index) {
                      final item = visibleItems[index];
                      final title = item['title'] as String;
                      late final Widget destination;
                      switch (title) {
                        case 'پخش موسیقی':
                          destination = MusicScreen(
                            sessionToken: token,
                            isAdmin: user['role']?.toString() == 'admin',
                          );
                          break;
                        case 'ثبت رزرو جدید':
                          destination = ReservationFormScreen(
                            token: token,
                            user: user,
                          );
                          break;
                        case 'تقویم اجراها':
                          destination = CalendarScreen(token: token, user: user);
                          break;
                        case 'اعضای ارکستر':
                          destination = MembersScreen(token: token);
                          break;
                        case 'گزارش‌ها':
                          destination = ReportsScreen(token: token);
                          break;
                        case 'تنظیمات':
                          destination = SettingsScreen(token: token, user: user);
                          break;
                        default:
                          destination = const SizedBox.shrink();
                      }
                      return PremiumMenuCard(
                        title: title,
                        subtitle: item['subtitle'] as String,
                        icon: item['icon'] as IconData,
                        onTap: () {
                          if (destination is SizedBox) return;
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => destination),
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class PremiumMenuCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const PremiumMenuCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(23),
        splashColor: gold.withOpacity(0.12),
        highlightColor: gold.withOpacity(0.05),
        child: Container(
          padding: const EdgeInsets.all(1.25),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(23),
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                Color(0xFFFFE6A6),
                Color(0xFFC28B37),
                Color(0xFF76501F),
                Color(0xFFE9B95D),
              ],
              stops: [0.0, 0.36, 0.72, 1.0],
            ),
            boxShadow: [
              BoxShadow(
                color: gold.withOpacity(0.17),
                blurRadius: 19,
                spreadRadius: 0.5,
                offset: const Offset(0, 7),
              ),
              const BoxShadow(
                color: Colors.black87,
                blurRadius: 9,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [
                          Color(0xFF332719),
                          Color(0xFF211910),
                          Color(0xFF100E0C),
                        ],
                        stops: [0.0, 0.48, 1.0],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: -34,
                  right: -27,
                  child: Container(
                    width: 105,
                    height: 105,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: gold.withOpacity(0.10), width: 1.2),
                      gradient: RadialGradient(
                        colors: [gold.withOpacity(0.13), Colors.transparent],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -44,
                  left: -33,
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: gold.withOpacity(0.08)),
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 18,
                  child: Container(
                    width: 34,
                    height: 2,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      gradient: const LinearGradient(
                        colors: [Colors.transparent, goldLight, Colors.transparent],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 11, 10, 9),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 49,
                        height: 49,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [goldLight, Color(0xFFD49A3C), Color(0xFF9A641F)],
                          ),
                          border: Border.all(
                            color: const Color(0xFFFFE7B2),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: gold.withOpacity(0.28),
                              blurRadius: 13,
                              spreadRadius: 0.5,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Icon(icon, color: const Color(0xFF21170B), size: 26),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFFFE4AE),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          shadows: [
                            Shadow(color: Colors.black, blurRadius: 5, offset: Offset(0, 1)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.57),
                          fontSize: 10.2,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: 38,
                        height: 2,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              gold.withOpacity(0.85),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  bottom: 8,
                  right: 9,
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: gold.withOpacity(0.55),
                    size: 10,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


class MembersScreen extends StatefulWidget {
  final String token;

  const MembersScreen({super.key, required this.token});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  final String endpoint = '$apiBaseUrl/members.php';
  final List<Map<String, dynamic>> members = [];
  bool isLoading = true;
  bool isBusy = false;
  String? loadError;

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Map<String, dynamic> _decodeResponse(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map) {
      throw const FormatException('پاسخ سرور معتبر نیست');
    }
    return Map<String, dynamic>.from(decoded);
  }

  bool _isActive(Map<String, dynamic> member) {
    final value = member['is_active'].toString();
    return value == '1' || value.toLowerCase() == 'true';
  }

  Future<void> _loadMembers() async {
    if (!mounted) return;
    setState(() {
      isLoading = true;
      loadError = null;
    });

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);

    try {
      final request = await client.getUrl(Uri.parse(endpoint)).timeout(
            const Duration(seconds: 20),
          );
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${widget.token}',
      );
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');

      final response = await request.close().timeout(
            const Duration(seconds: 20),
          );
      final body = await utf8.decoder.bind(response).join();
      final data = _decodeResponse(body);

      if (response.statusCode != 200 || data['success'] != true) {
        throw Exception(data['message']?.toString() ?? 'دریافت اعضا ناموفق بود');
      }

      final rawMembers = data['members'];
      if (rawMembers is! List) {
        throw const FormatException('فهرست اعضا معتبر نیست');
      }

      final fetched = rawMembers
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      if (!mounted) return;
      setState(() {
        members
          ..clear()
          ..addAll(fetched);
        isLoading = false;
        loadError = null;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        loadError = 'زمان اتصال به سرور تمام شد.';
      });
    } on SocketException {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        loadError = 'اتصال اینترنت را بررسی کنید.';
      });
    } on FormatException {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        loadError = 'پاسخ سرور قابل خواندن نیست.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        loadError = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _sendMemberAction(Map<String, dynamic> payload) async {
    if (isBusy) return;
    setState(() => isBusy = true);

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);

    try {
      final request = await client.postUrl(Uri.parse(endpoint)).timeout(
            const Duration(seconds: 20),
          );
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${widget.token}',
      );
      request.write(jsonEncode(payload));

      final response = await request.close().timeout(
            const Duration(seconds: 20),
          );
      final body = await utf8.decoder.bind(response).join();
      final data = _decodeResponse(body);

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          data['success'] == true) {
        if (!mounted) return;
        _showMemberMessage(
          data['message']?.toString() ?? 'عملیات با موفقیت انجام شد.',
        );
        await _loadMembers();
      } else {
        throw Exception(
          data['message']?.toString() ?? 'انجام عملیات ناموفق بود.',
        );
      }
    } on TimeoutException {
      if (mounted) _showMemberMessage('زمان اتصال به سرور تمام شد.');
    } on SocketException {
      if (mounted) _showMemberMessage('اتصال اینترنت را بررسی کنید.');
    } on FormatException {
      if (mounted) _showMemberMessage('پاسخ سرور قابل خواندن نیست.');
    } catch (e) {
      if (mounted) {
        _showMemberMessage(e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      client.close(force: true);
      if (mounted) setState(() => isBusy = false);
    }
  }

  Future<void> _showCreateMemberDialog() async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final usernameController = TextEditingController();
    final passwordController = TextEditingController();
    bool obscurePassword = true;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: !isBusy,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: panel,
          title: const Text(
            'افزودن عضو جدید',
            style: TextStyle(color: gold, fontWeight: FontWeight.bold),
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _memberInput(
                    controller: nameController,
                    label: 'نام و نام خانوادگی',
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'نام عضو را وارد کنید'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  _memberInput(
                    controller: usernameController,
                    label: 'نام کاربری',
                    textDirection: TextDirection.ltr,
                    validator: _validateUsername,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: passwordController,
                    obscureText: obscurePassword,
                    textDirection: TextDirection.ltr,
                    decoration: _memberDecoration('رمز عبور (حداقل ۸ کاراکتر)').copyWith(
                      suffixIcon: IconButton(
                        onPressed: () => setDialogState(
                          () => obscurePassword = !obscurePassword,
                        ),
                        icon: Icon(
                          obscurePassword ? Icons.visibility : Icons.visibility_off,
                          color: gold,
                        ),
                      ),
                    ),
                    validator: (value) => (value ?? '').length < 8
                        ? 'رمز باید حداقل ۸ کاراکتر باشد'
                        : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('انصراف', style: TextStyle(color: Colors.white70)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: gold,
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(dialogContext, {
                  'action': 'create',
                  'full_name': nameController.text.trim(),
                  'username': usernameController.text.trim(),
                  'password': passwordController.text,
                });
              },
              child: const Text('ساخت حساب'),
            ),
          ],
        ),
      ),
    );

    nameController.dispose();
    usernameController.dispose();
    passwordController.dispose();

    if (result != null) await _sendMemberAction(result);
  }

  Future<void> _showEditMemberDialog(Map<String, dynamic> member) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(
      text: member['full_name']?.toString() ?? '',
    );
    final usernameController = TextEditingController(
      text: member['username']?.toString() ?? '',
    );
    final id = int.tryParse(member['id'].toString());

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text(
          'ویرایش اطلاعات عضو',
          style: TextStyle(color: gold, fontWeight: FontWeight.bold),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _memberInput(
                controller: nameController,
                label: 'نام و نام خانوادگی',
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'نام عضو را وارد کنید'
                    : null,
              ),
              const SizedBox(height: 12),
              _memberInput(
                controller: usernameController,
                label: 'نام کاربری',
                textDirection: TextDirection.ltr,
                validator: _validateUsername,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('انصراف', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: gold,
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              if (!formKey.currentState!.validate() || id == null) return;
              Navigator.pop(dialogContext, {
                'action': 'update',
                'id': id,
                'full_name': nameController.text.trim(),
                'username': usernameController.text.trim(),
              });
            },
            child: const Text('ذخیره تغییرات'),
          ),
        ],
      ),
    );

    nameController.dispose();
    usernameController.dispose();
    if (result != null) await _sendMemberAction(result);
  }

  Future<void> _showPasswordDialog(Map<String, dynamic> member) async {
    final formKey = GlobalKey<FormState>();
    final passwordController = TextEditingController();
    bool obscurePassword = true;
    final id = int.tryParse(member['id'].toString());

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: panel,
          title: const Text(
            'تغییر رمز عبور عضو',
            style: TextStyle(color: gold, fontWeight: FontWeight.bold),
          ),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: passwordController,
              obscureText: obscurePassword,
              textDirection: TextDirection.ltr,
              decoration: _memberDecoration('رمز جدید (حداقل ۸ کاراکتر)').copyWith(
                suffixIcon: IconButton(
                  onPressed: () => setDialogState(
                    () => obscurePassword = !obscurePassword,
                  ),
                  icon: Icon(
                    obscurePassword ? Icons.visibility : Icons.visibility_off,
                    color: gold,
                  ),
                ),
              ),
              validator: (value) => (value ?? '').length < 8
                  ? 'رمز باید حداقل ۸ کاراکتر باشد'
                  : null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('انصراف', style: TextStyle(color: Colors.white70)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: gold,
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                if (!formKey.currentState!.validate() || id == null) return;
                Navigator.pop(dialogContext, {
                  'action': 'reset_password',
                  'id': id,
                  'password': passwordController.text,
                });
              },
              child: const Text('ثبت رمز جدید'),
            ),
          ],
        ),
      ),
    );

    passwordController.dispose();
    if (result != null) await _sendMemberAction(result);
  }

  Future<void> _confirmDeleteMember(Map<String, dynamic> member) async {
    final id = int.tryParse(member['id'].toString());
    if (id == null) return;
    final name = member['full_name']?.toString() ?? 'این عضو';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text(
          'حذف عضو',
          style: TextStyle(color: gold, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'حساب «$name» حذف شود؟ اگر برای این عضو رزرو ثبت شده باشد، برای حفظ سوابق رزرو، حساب فقط غیرفعال می‌شود و امکان ورودش قطع خواهد شد.',
          style: const TextStyle(color: Colors.white70, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف عضو'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _sendMemberAction({'action': 'delete', 'id': id});
    }
  }

  Future<void> _activateMember(Map<String, dynamic> member) async {
    final id = int.tryParse(member['id'].toString());
    if (id == null) return;
    await _sendMemberAction({'action': 'activate', 'id': id});
  }

  String? _validateUsername(String? value) {
    final text = (value ?? '').trim();
    if (text.length < 3) return 'حداقل ۳ کاراکتر وارد کنید';
    if (text.length > 80) return 'نام کاربری بیش از حد طولانی است';
    if (RegExp(r'\s').hasMatch(text)) return 'نام کاربری نباید فاصله داشته باشد';
    return null;
  }

  InputDecoration _memberDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white70),
      filled: true,
      fillColor: dark,
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: gold.withOpacity(0.55)),
        borderRadius: BorderRadius.circular(12),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: const BorderSide(color: gold, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      errorBorder: OutlineInputBorder(
        borderSide: const BorderSide(color: Colors.redAccent),
        borderRadius: BorderRadius.circular(12),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderSide: const BorderSide(color: Colors.redAccent),
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }

  Widget _memberInput({
    required TextEditingController controller,
    required String label,
    required String? Function(String?) validator,
    TextDirection? textDirection,
  }) {
    return TextFormField(
      controller: controller,
      textDirection: textDirection,
      decoration: _memberDecoration(label),
      validator: validator,
    );
  }

  void _showMemberMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  PopupMenuItem<String> _menuItem(String value, IconData icon, String title,
      {Color color = Colors.white}) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(width: 10),
          Text(title, style: TextStyle(color: color)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: dark,
        foregroundColor: gold,
        title: const Text(
          'اعضای ارکستر',
          style: TextStyle(color: gold, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'بروزرسانی',
            onPressed: isLoading || isBusy ? null : _loadMembers,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: isBusy ? null : _showCreateMemberDialog,
        backgroundColor: gold,
        foregroundColor: Colors.black,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('افزودن عضو'),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: MusicDecoration()),
          if (isLoading && members.isEmpty)
            const Center(child: CircularProgressIndicator(color: gold))
          else if (loadError != null && members.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, color: gold, size: 44),
                    const SizedBox(height: 12),
                    Text(loadError!, textAlign: TextAlign.center),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: _loadMembers,
                      icon: const Icon(Icons.refresh),
                      label: const Text('تلاش دوباره'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: Colors.black,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            RefreshIndicator(
              color: gold,
              onRefresh: _loadMembers,
              child: members.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 150),
                        Icon(Icons.groups_outlined, color: gold, size: 56),
                        SizedBox(height: 14),
                        Center(child: Text('هنوز عضوی ثبت نشده است')),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                      itemCount: members.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final member = members[index];
                        final active = _isActive(member);
                        return Container(
                          padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 10),
                          decoration: BoxDecoration(
                            color: panel.withOpacity(0.95),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: gold.withOpacity(active ? 0.65 : 0.25),
                            ),
                          ),
                          child: Row(
                            children: [
                              ProfilePhotoView(
                                imageUrl: member['profile_image_url']?.toString(),
                                radius: 23,
                                fallbackColor: active ? gold : Colors.grey.shade700,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      member['full_name']?.toString() ?? 'بدون نام',
                                      style: TextStyle(
                                        color: active ? gold : Colors.white60,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'نام کاربری: ${member['username'] ?? '-'}',
                                      style: const TextStyle(color: Colors.white70),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      active ? 'وضعیت: فعال' : 'وضعیت: غیرفعال',
                                      style: TextStyle(
                                        color: active ? Colors.greenAccent : Colors.redAccent,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                enabled: !isBusy,
                                color: panel,
                                icon: const Icon(Icons.more_vert, color: gold),
                                onSelected: (value) {
                                  switch (value) {
                                    case 'edit':
                                      _showEditMemberDialog(member);
                                      break;
                                    case 'password':
                                      _showPasswordDialog(member);
                                      break;
                                    case 'delete':
                                      _confirmDeleteMember(member);
                                      break;
                                    case 'activate':
                                      _activateMember(member);
                                      break;
                                  }
                                },
                                itemBuilder: (context) => [
                                  _menuItem('edit', Icons.edit, 'ویرایش اطلاعات'),
                                  _menuItem('password', Icons.lock_reset, 'تغییر رمز عبور'),
                                  if (active)
                                    _menuItem(
                                      'delete',
                                      Icons.person_remove_alt_1,
                                      'حذف عضو',
                                      color: Colors.redAccent,
                                    )
                                  else ...[
                                    _menuItem(
                                      'activate',
                                      Icons.person_add_alt,
                                      'فعال‌سازی مجدد',
                                      color: Colors.greenAccent,
                                    ),
                                    _menuItem(
                                      'delete',
                                      Icons.delete_forever,
                                      'حذف عضو',
                                      color: Colors.redAccent,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          if (isBusy)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(
                minHeight: 2,
                color: gold,
                backgroundColor: panel,
              ),
            ),
        ],
      ),
    );
  }
}

// Shared API helper for reservations, reports, calendar, and account settings.
Future<Map<String, dynamic>> _appApiRequest({
  required String path,
  required String method,
  required String token,
  Map<String, dynamic>? body,
}) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15);
  try {
    final uri = Uri.parse('$apiBaseUrl/$path');
    final request = method.toUpperCase() == 'GET'
        ? await client.getUrl(uri).timeout(const Duration(seconds: 20))
        : await client.postUrl(uri).timeout(const Duration(seconds: 20));
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close().timeout(
      const Duration(seconds: 25),
    );
    final responseText = await utf8.decoder.bind(response).join();
    final decoded = jsonDecode(responseText);
    if (decoded is! Map) {
      throw const FormatException('پاسخ سرور معتبر نیست.');
    }
    final data = Map<String, dynamic>.from(decoded);
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        data['success'] != true) {
      throw Exception(data['message']?.toString() ?? 'درخواست انجام نشد.');
    }
    return data;
  } finally {
    client.close(force: true);
  }
}

Future<Map<String, dynamic>> _sendProfilePhotoRequest({
  required String token,
  required String action,
  XFile? image,
}) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 20);
  try {
    final boundary = 'AvayeKavir${DateTime.now().microsecondsSinceEpoch}';
    final request = await client
        .postUrl(Uri.parse('$apiBaseUrl/profile.php'))
        .timeout(const Duration(seconds: 25));
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    request.headers.set(
      HttpHeaders.contentTypeHeader,
      'multipart/form-data; boundary=$boundary',
    );

    final body = <int>[];
    void addText(String value) => body.addAll(utf8.encode(value));

    addText('--$boundary\r\n');
    addText('Content-Disposition: form-data; name="action"\r\n\r\n');
    addText('$action\r\n');

    if (image != null) {
      final bytes = await image.readAsBytes();
      addText('--$boundary\r\n');
      addText('Content-Disposition: form-data; name="photo"; filename="profile_image"\r\n');
      addText('Content-Type: application/octet-stream\r\n\r\n');
      body.addAll(bytes);
      addText('\r\n');
    }

    addText('--$boundary--\r\n');
    request.contentLength = body.length;
    request.add(body);

    final response = await request.close().timeout(const Duration(seconds: 35));
    final responseText = await utf8.decoder.bind(response).join();
    final decoded = jsonDecode(responseText);
    if (decoded is! Map) {
      throw const FormatException('پاسخ سرور معتبر نیست.');
    }
    final data = Map<String, dynamic>.from(decoded);
    if (response.statusCode < 200 || response.statusCode >= 300 || data['success'] != true) {
      throw Exception(data['message']?.toString() ?? 'بارگذاری عکس ناموفق بود.');
    }
    return data;
  } finally {
    client.close(force: true);
  }
}

class ProfilePhotoView extends StatelessWidget {
  final String? imageUrl;
  final double radius;
  final Color? fallbackColor;

  const ProfilePhotoView({
    super.key,
    required this.imageUrl,
    required this.radius,
    this.fallbackColor,
  });

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    return Container(
      width: radius * 2,
      height: radius * 2,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(colors: [goldLight, gold, Color(0xFF8A5A18)]),
        boxShadow: [
          BoxShadow(color: gold.withOpacity(0.18), blurRadius: 9, spreadRadius: 1),
        ],
      ),
      child: ClipOval(
        child: url != null && url.isNotEmpty
            ? Image.network(
                url,
                width: radius * 2 - 4,
                height: radius * 2 - 4,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _fallback(),
              )
            : _fallback(),
      ),
    );
  }

  Widget _fallback() => Container(
        color: fallbackColor ?? const Color(0xFF302316),
        alignment: Alignment.center,
        child: Icon(Icons.person, color: Colors.white.withOpacity(0.9), size: radius * 1.05),
      );
}

class ProfilePhotoControl extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;
  final double radius;

  const ProfilePhotoControl({
    super.key,
    required this.token,
    required this.user,
    this.radius = 28,
  });

  @override
  State<ProfilePhotoControl> createState() => _ProfilePhotoControlState();
}

class _ProfilePhotoControlState extends State<ProfilePhotoControl> {
  String? _imageUrl;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _imageUrl = widget.user['profile_image_url']?.toString();
    _loadProfilePhoto();
  }

  Future<void> _loadProfilePhoto() async {
    try {
      final data = await _appApiRequest(
        path: 'profile.php',
        method: 'GET',
        token: widget.token,
      );
      final profile = data['user'];
      if (profile is Map) {
        final url = profile['profile_image_url']?.toString();
        widget.user['profile_image_url'] = url;
        if (mounted) setState(() => _imageUrl = url);
      }
    } catch (_) {
      // Keep locally cached URL (when available) if profile API is offline.
    }
  }

  Future<void> _showPhotoOptions() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 18, 18, 8),
              child: Text('عکس پروفایل', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: gold),
              title: const Text('انتخاب عکس از گالری'),
              onTap: () => Navigator.pop(context, 'pick'),
            ),
            if (_imageUrl != null && _imageUrl!.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
                title: const Text('حذف عکس فعلی'),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (choice == 'pick') await _pickAndUpload();
    if (choice == 'delete') await _deletePhoto();
  }

  Future<void> _pickAndUpload() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 82,
      );
      if (picked == null) return;
      if (mounted) setState(() => _loading = true);
      final result = await _sendProfilePhotoRequest(
        token: widget.token,
        action: 'upload',
        image: picked,
      );
      final profile = result['user'];
      final url = profile is Map ? profile['profile_image_url']?.toString() : null;
      widget.user['profile_image_url'] = url;
      if (mounted) {
        setState(() => _imageUrl = url);
        _showAppMessage(context, result['message']?.toString() ?? 'عکس پروفایل ذخیره شد.');
      }
    } catch (e) {
      if (mounted) _showAppMessage(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _deletePhoto() async {
    setState(() => _loading = true);
    try {
      final result = await _sendProfilePhotoRequest(
        token: widget.token,
        action: 'delete',
      );
      widget.user['profile_image_url'] = null;
      if (mounted) {
        setState(() => _imageUrl = null);
        _showAppMessage(context, result['message']?.toString() ?? 'عکس حذف شد.');
      }
    } catch (e) {
      if (mounted) _showAppMessage(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _loading ? null : _showPhotoOptions,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ProfilePhotoView(imageUrl: _imageUrl, radius: widget.radius),
          Positioned(
            bottom: -1,
            left: -1,
            child: Container(
              width: widget.radius * 0.78,
              height: widget.radius * 0.78,
              decoration: BoxDecoration(
                color: gold,
                shape: BoxShape.circle,
                border: Border.all(color: dark, width: 1.5),
              ),
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.all(5),
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                    )
                  : Icon(Icons.camera_alt, color: Colors.black, size: widget.radius * 0.42),
            ),
          ),
        ],
      ),
    );
  }
}

void _showAppMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );
}

String _faDigits(String value) {
  const english = '0123456789';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  for (var i = 0; i < english.length; i++) {
    value = value.replaceAll(english[i], persian[i]);
  }
  return value;
}

// Persian (Jalali) date conversion. Dates are still sent to the API as
// Gregorian YYYY-MM-DD so existing database records and booking checks remain compatible.
class JalaliDate {
  static const List<String> monthNames = [
    'فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور',
    'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند',
  ];

  static const List<int> _breaks = [
    -61, 9, 38, 199, 426, 686, 756, 818, 1111, 1181,
    1210, 1635, 2060, 2097, 2192, 2262, 2324, 2394, 2456, 3178,
  ];

  final int year;
  final int month;
  final int day;

  const JalaliDate(this.year, this.month, this.day);

  static List<int> _jalaliCalendar(int jalaliYear) {
    if (jalaliYear < _breaks.first || jalaliYear >= _breaks.last) {
      throw RangeError('سال شمسی خارج از محدوده پشتیبانی است.');
    }

    final gregorianYear = jalaliYear + 621;
    var leapJ = -14;
    var previousBreak = _breaks.first;
    var jump = 0;

    for (var i = 1; i < _breaks.length; i++) {
      final nextBreak = _breaks[i];
      jump = nextBreak - previousBreak;
      if (jalaliYear < nextBreak) break;
      leapJ += (jump ~/ 33) * 8 + ((jump % 33) ~/ 4);
      previousBreak = nextBreak;
    }

    final n = jalaliYear - previousBreak;
    leapJ += (n ~/ 33) * 8 + (((n % 33) + 3) ~/ 4);
    if ((jump % 33) == 4 && (jump - n) == 4) {
      leapJ++;
    }

    final leapG = (gregorianYear ~/ 4) -
        ((((gregorianYear ~/ 100) + 1) * 3) ~/ 4) -
        150;
    final marchDay = 20 + leapJ - leapG;
    return [gregorianYear, marchDay];
  }

  factory JalaliDate.fromGregorian(DateTime date) {
    final gy = date.year;
    final gm = date.month;
    final gd = date.day;
    const gregorianMonthDays = [
      0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334,
    ];

    final gy2 = gm > 2 ? gy + 1 : gy;
    var days = 355666 +
        365 * gy +
        ((gy2 + 3) ~/ 4) -
        ((gy2 + 99) ~/ 100) +
        ((gy2 + 399) ~/ 400) +
        gd +
        gregorianMonthDays[gm - 1];

    var jy = -1595 + 33 * (days ~/ 12053);
    days %= 12053;
    jy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      jy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }

    final jm = days < 186 ? 1 + (days ~/ 31) : 7 + ((days - 186) ~/ 30);
    final jd = days < 186 ? 1 + (days % 31) : 1 + ((days - 186) % 30);
    return JalaliDate(jy, jm, jd);
  }

  DateTime toGregorian() {
    final parts = _jalaliCalendar(year);
    final gregorianYear = parts[0];
    final marchDay = parts[1];
    final daysBeforeMonth = month <= 7
        ? (month - 1) * 31
        : 186 + (month - 7) * 30;
    return DateTime(gregorianYear, 3, marchDay)
        .add(Duration(days: daysBeforeMonth + day - 1));
  }

  int get daysInMonth {
    if (month >= 1 && month <= 6) return 31;
    if (month >= 7 && month <= 11) return 30;
    if (month == 12) {
      final firstDay = JalaliDate(year, 12, 1).toGregorian();
      final nextYear = JalaliDate(year + 1, 1, 1).toGregorian();
      return nextYear.difference(firstDay).inDays;
    }
    throw RangeError('ماه شمسی نامعتبر است.');
  }

  JalaliDate copyWith({int? day}) =>
      JalaliDate(year, month, day ?? this.day);

  JalaliDate addMonths(int amount) {
    final serialMonth = year * 12 + month - 1 + amount;
    final newYear = serialMonth ~/ 12;
    final newMonth = serialMonth % 12 + 1;
    final maximumDay = JalaliDate(newYear, newMonth, 1).daysInMonth;
    return JalaliDate(
      newYear,
      newMonth,
      day > maximumDay ? maximumDay : day,
    );
  }

  String toGregorianIso() {
    final date = toGregorian();
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  bool isSameDay(JalaliDate other) =>
      year == other.year && month == other.month && day == other.day;
}

String _displayDate(String value) {
  final datePart = value.length >= 10 ? value.substring(0, 10) : value;
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(datePart);
  if (match == null) return _faDigits(value);
  try {
    final gregorian = DateTime(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
    final jalali = JalaliDate.fromGregorian(gregorian);
    return _faDigits(
      '${jalali.year.toString().padLeft(4, '0')}/'
      '${jalali.month.toString().padLeft(2, '0')}/'
      '${jalali.day.toString().padLeft(2, '0')}',
    );
  } catch (_) {
    return _faDigits(value);
  }
}


DateTime? _reservationDateTime(
  Map<String, dynamic> item, {
  required String timeField,
}) {
  final rawDate = item['event_date']?.toString() ?? '';
  if (rawDate.length < 10) return null;
  final date = rawDate.substring(0, 10);
  var time = item[timeField]?.toString() ?? '';
  if (time.isEmpty) {
    time = timeField == 'end_time' ? '23:59:59' : '00:00:00';
  } else if (time.length == 5) {
    time = '$time:00';
  }
  return DateTime.tryParse('${date}T$time');
}

DateTime? _reservationStartDateTime(Map<String, dynamic> item) =>
    _reservationDateTime(item, timeField: 'start_time');

DateTime? _reservationEndDateTime(Map<String, dynamic> item) =>
    _reservationDateTime(item, timeField: 'end_time');

bool _reservationIsPast(
  Map<String, dynamic> item, {
  DateTime? now,
}) {
  final end = _reservationEndDateTime(item);
  return end != null && end.isBefore(now ?? DateTime.now());
}

Future<JalaliDate?> _showJalaliDatePicker(
  BuildContext context, {
  required JalaliDate initialDate,
}) {
  return showDialog<JalaliDate>(
    context: context,
    builder: (_) => _JalaliDatePickerDialog(initialDate: initialDate),
  );
}

class _JalaliDatePickerDialog extends StatefulWidget {
  final JalaliDate initialDate;

  const _JalaliDatePickerDialog({required this.initialDate});

  @override
  State<_JalaliDatePickerDialog> createState() =>
      _JalaliDatePickerDialogState();
}

class _JalaliDatePickerDialogState extends State<_JalaliDatePickerDialog> {
  late JalaliDate _shownMonth;
  late JalaliDate _selectedDate;

  @override
  void initState() {
    super.initState();
    _shownMonth = widget.initialDate.copyWith(day: 1);
    _selectedDate = widget.initialDate;
  }

  @override
  Widget build(BuildContext context) {
    final firstGregorian = JalaliDate(_shownMonth.year, _shownMonth.month, 1)
        .toGregorian();
    final offset = (firstGregorian.weekday + 1) % 7;
    final dayCount = _shownMonth.daysInMonth;
    final cellCount = ((offset + dayCount + 6) ~/ 7) * 7;
    const weekdays = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];

    return Dialog(
      backgroundColor: panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: gold.withOpacity(0.7)),
      ),
      child: SizedBox(
        width: 360,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'انتخاب تاریخ شمسی',
                style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  IconButton(
                    onPressed: () => setState(() {
                      _shownMonth = _shownMonth.addMonths(-1).copyWith(day: 1);
                      _selectedDate = _shownMonth;
                    }),
                    icon: const Icon(Icons.chevron_right, color: gold),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        '${JalaliDate.monthNames[_shownMonth.month - 1]} ${_faDigits(_shownMonth.year.toString())}',
                        style: const TextStyle(color: goldLight, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() {
                      _shownMonth = _shownMonth.addMonths(1).copyWith(day: 1);
                      _selectedDate = _shownMonth;
                    }),
                    icon: const Icon(Icons.chevron_left, color: gold),
                  ),
                ],
              ),
              Row(
                children: weekdays
                    .map((day) => Expanded(
                          child: Center(
                            child: Text(day, style: const TextStyle(color: goldLight, fontWeight: FontWeight.bold)),
                          ),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 6),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: cellCount,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  childAspectRatio: 1.15,
                ),
                itemBuilder: (context, index) {
                  final day = index - offset + 1;
                  if (day < 1 || day > dayCount) return const SizedBox.shrink();
                  final date = JalaliDate(_shownMonth.year, _shownMonth.month, day);
                  final selected = date.isSameDay(_selectedDate);
                  return InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () => setState(() => _selectedDate = date),
                    child: Container(
                      decoration: BoxDecoration(
                        color: selected ? gold : dark,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: selected ? gold : Colors.white12),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _faDigits(day.toString()),
                        style: TextStyle(
                          color: selected ? Colors.black : Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Text(
                'تاریخ انتخاب‌شده: ${_faDigits('${_selectedDate.year}/${_selectedDate.month.toString().padLeft(2, '0')}/${_selectedDate.day.toString().padLeft(2, '0')}')}',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('انصراف', style: TextStyle(color: Colors.white70)),
                    ),
                  ),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: Colors.black),
                      onPressed: () => Navigator.pop(context, _selectedDate),
                      child: const Text('تأیید'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _normalizeAmountText(String input) {
  const persianDigits = '۰۱۲۳۴۵۶۷۸۹';
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  final buffer = StringBuffer();
  var decimalUsed = false;

  for (final rune in input.runes) {
    final char = String.fromCharCode(rune);
    final persianIndex = persianDigits.indexOf(char);
    final arabicIndex = arabicDigits.indexOf(char);

    if (persianIndex >= 0) {
      buffer.write(persianIndex);
    } else if (arabicIndex >= 0) {
      buffer.write(arabicIndex);
    } else if (char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57) {
      buffer.write(char);
    } else if ((char == '.' || char == '٫') && !decimalUsed) {
      buffer.write('.');
      decimalUsed = true;
    }
    // Thousands separators, spaces, currency labels and other characters
    // are intentionally omitted from the numeric value.
  }
  return buffer.toString();
}

String _groupAmountText(String input) {
  final normalized = _normalizeAmountText(input);
  if (normalized.isEmpty) return '';

  final hasDecimal = normalized.contains('.');
  final parts = normalized.split('.');
  final integerPart = parts.first;
  final decimalPart = parts.length > 1 ? parts[1] : '';
  final chars = integerPart.split('').reversed.toList();
  final groups = <String>[];

  for (var i = 0; i < chars.length; i += 3) {
    groups.add(chars.skip(i).take(3).toList().reversed.join());
  }

  final groupedInteger = groups.reversed.join(',');
  return hasDecimal ? '$groupedInteger.$decimalPart' : groupedInteger;
}

class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  const ThousandsSeparatorInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final rawText = newValue.text;
    final safeOffset = newValue.selection.extentOffset
        .clamp(0, rawText.length)
        .toInt();
    final normalized = _normalizeAmountText(rawText);
    final normalizedPrefix = _normalizeAmountText(
      rawText.substring(0, safeOffset),
    );
    final formatted = _faDigits(_groupAmountText(normalized));
    final formattedPrefix = _faDigits(_groupAmountText(normalizedPrefix));
    final cursor = formattedPrefix.length.clamp(0, formatted.length).toInt();

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursor),
      composing: TextRange.empty,
    );
  }
}

String _displayMoney(dynamic value) {
  final normalized = _normalizeAmountText(value?.toString() ?? '0');
  final number = double.tryParse(normalized) ?? 0;
  final rounded = number.toStringAsFixed(0);
  return _faDigits(_groupAmountText(rounded));
}

InputDecoration _appFieldDecoration(String label, {String? hint}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: const TextStyle(color: Colors.white70),
    hintStyle: const TextStyle(color: Colors.white38),
    filled: true,
    fillColor: dark,
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: gold.withOpacity(0.5)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: gold, width: 1.5),
    ),
  );
}

class ReservationFormScreen extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;
  final Map<String, dynamic>? reservation;

  const ReservationFormScreen({
    super.key,
    required this.token,
    required this.user,
    this.reservation,
  });

  @override
  State<ReservationFormScreen> createState() => _ReservationFormScreenState();
}

class _ReservationFormScreenState extends State<ReservationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _venueController;
  late final TextEditingController _startController;
  late final TextEditingController _endController;
  late final TextEditingController _contractController;
  late final TextEditingController _depositController;
  late final TextEditingController _descriptionController;
  late DateTime _eventDate;
  bool _saving = false;

  bool get _editing => widget.reservation != null;

  @override
  void initState() {
    super.initState();
    final item = widget.reservation;
    final rawDate = item?['event_date']?.toString();
    _eventDate = rawDate != null
        ? (DateTime.tryParse(rawDate) ?? DateTime.now())
        : DateTime.now();
    _titleController = TextEditingController(
      text: item?['event_title']?.toString() ?? '',
    );
    _venueController = TextEditingController(
      text: item?['venue']?.toString() ?? '',
    );
    _startController = TextEditingController(
      text: item?['start_time']?.toString() ?? '18:00',
    );
    _endController = TextEditingController(
      text: item?['end_time']?.toString() ?? '20:00',
    );
    _contractController = TextEditingController(
      text: _groupAmountText(item?['contract_amount']?.toString() ?? '0'),
    );
    _depositController = TextEditingController(
      text: _groupAmountText(item?['deposit_amount']?.toString() ?? '0'),
    );
    _descriptionController = TextEditingController(
      text: item?['description']?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _venueController.dispose();
    _startController.dispose();
    _endController.dispose();
    _contractController.dispose();
    _depositController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final picked = await _showJalaliDatePicker(
      context,
      initialDate: JalaliDate.fromGregorian(_eventDate),
    );
    if (picked != null && mounted) {
      setState(() => _eventDate = picked.toGregorian());
    }
  }

  Future<void> _chooseTime(TextEditingController controller) async {
    final parts = controller.text.split(':');
    final initial = TimeOfDay(
      hour: parts.isNotEmpty ? int.tryParse(parts[0]) ?? 18 : 18,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'انتخاب ساعت',
      cancelText: 'انصراف',
      confirmText: 'تأیید',
      builder: (context, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: const ColorScheme.dark(
            primary: gold,
            onPrimary: Colors.black,
            surface: panel,
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        controller.text =
            '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      });
    }
  }

  String _dateIso() =>
      '${_eventDate.year.toString().padLeft(4, '0')}-${_eventDate.month.toString().padLeft(2, '0')}-${_eventDate.day.toString().padLeft(2, '0')}';

  String? _requiredValue(String? value) =>
      value == null || value.trim().isEmpty ? 'این قسمت الزامی است' : null;

  String? _validateAmount(String? value) {
    final parsed = double.tryParse(_normalizeAmountText(value ?? ''));
    if (parsed == null || parsed < 0) return 'مبلغ معتبر وارد کنید';
    return null;
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final start = _startController.text.trim();
    final end = _endController.text.trim();
    final timePattern = RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$');
    if (!timePattern.hasMatch(start) || !timePattern.hasMatch(end)) {
      _showAppMessage(context, 'ساعت را از انتخاب‌گر ساعت وارد کنید.');
      return;
    }
    if (start.compareTo(end) >= 0) {
      _showAppMessage(context, 'ساعت پایان باید بعد از ساعت شروع باشد.');
      return;
    }
    final contract = double.tryParse(
          _normalizeAmountText(_contractController.text),
        ) ??
        0;
    final deposit = double.tryParse(
          _normalizeAmountText(_depositController.text),
        ) ??
        0;
    if (deposit > contract) {
      _showAppMessage(context, 'بیعانه نمی‌تواند از مبلغ قرارداد بیشتر باشد.');
      return;
    }

    setState(() => _saving = true);
    try {
      final payload = <String, dynamic>{
        'action': _editing ? 'update' : 'create',
        'event_title': _titleController.text.trim(),
        'event_date': _dateIso(),
        'start_time': start,
        'end_time': end,
        'venue': _venueController.text.trim(),
        'contract_amount': contract.toStringAsFixed(2),
        'deposit_amount': deposit.toStringAsFixed(2),
        'description': _descriptionController.text.trim(),
      };
      if (_editing) {
        payload['id'] = int.tryParse(widget.reservation!['id'].toString());
      }
      final result = await _appApiRequest(
        path: 'reservations.php',
        method: 'POST',
        token: widget.token,
        body: payload,
      );
      if (!mounted) return;
      _showAppMessage(context, result['message']?.toString() ?? 'ذخیره شد.');
      Navigator.pop(context, true);
    } on TimeoutException {
      if (mounted) _showAppMessage(context, 'زمان اتصال به سرور تمام شد.');
    } on SocketException {
      if (mounted) _showAppMessage(context, 'اتصال اینترنت را بررسی کنید.');
    } catch (e) {
      if (mounted) {
        _showAppMessage(
          context,
          e.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _textField(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    final isAmountField = identical(controller, _contractController) ||
        identical(controller, _depositController);

    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: isAmountField
          ? const [ThousandsSeparatorInputFormatter()]
          : null,
      maxLines: maxLines,
      validator: validator,
      style: const TextStyle(color: Colors.white),
      decoration: _appFieldDecoration(label).copyWith(
        helperText: isAmountField ? 'مبلغ به‌صورت سه‌رقم‌سه‌رقم جدا می‌شود.' : null,
        helperStyle: const TextStyle(color: goldLight, fontSize: 11),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: dark,
        foregroundColor: gold,
        title: Text(_editing ? 'ویرایش رزرو' : 'ثبت رزرو جدید'),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: MusicDecoration()),
          Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
              children: [
                _textField(
                  _titleController,
                  'عنوان مراسم',
                  validator: _requiredValue,
                ),
                const SizedBox(height: 13),
                _textField(
                  _venueController,
                  'محل برگزاری',
                  validator: _requiredValue,
                ),
                const SizedBox(height: 13),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: gold,
                    side: BorderSide(color: gold.withOpacity(0.7)),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  onPressed: _chooseDate,
                  icon: const Icon(Icons.calendar_month),
                  label: Text('تاریخ مراسم: ${_displayDate(_dateIso())}'),
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _chooseTime(_startController),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: gold,
                          side: BorderSide(color: gold.withOpacity(0.7)),
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        icon: const Icon(Icons.login),
                        label: Text('شروع: ${_faDigits(_startController.text)}'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _chooseTime(_endController),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: gold,
                          side: BorderSide(color: gold.withOpacity(0.7)),
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        icon: const Icon(Icons.logout),
                        label: Text('پایان: ${_faDigits(_endController.text)}'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                _textField(
                  _contractController,
                  'مبلغ کل قرارداد (تومان)',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  validator: _validateAmount,
                ),
                const SizedBox(height: 13),
                _textField(
                  _depositController,
                  'مبلغ بیعانه (تومان)',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  validator: _validateAmount,
                ),
                const SizedBox(height: 13),
                _textField(
                  _descriptionController,
                  'توضیحات (اختیاری)',
                  maxLines: 3,
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: gold,
                      foregroundColor: Colors.black,
                    ),
                    icon: _saving
                        ? const SizedBox(
                            height: 19,
                            width: 19,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          )
                        : const Icon(Icons.save),
                    label: Text(_editing ? 'ذخیره تغییرات' : 'ثبت رزرو'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum ReservationListFilter { all, reserved, past }

class ReservationsScreen extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;
  final ReservationListFilter filter;

  const ReservationsScreen({
    super.key,
    required this.token,
    required this.user,
    this.filter = ReservationListFilter.all,
  });

  @override
  State<ReservationsScreen> createState() => _ReservationsScreenState();
}

class _ReservationsScreenState extends State<ReservationsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  bool _canManage(Map<String, dynamic> item) {
    final isAdmin = widget.user['role']?.toString() == 'admin';
    final ownerId = int.tryParse(item['user_id']?.toString() ?? '');
    final currentId = int.tryParse(widget.user['id']?.toString() ?? '');
    return isAdmin || (ownerId != null && ownerId == currentId);
  }


  List<Map<String, dynamic>> get _filteredItems {
    final now = DateTime.now();
    final result = _items.where((item) {
      if (widget.filter == ReservationListFilter.all) return true;
      if (item['status']?.toString() != 'confirmed') return false;
      final isPast = _reservationIsPast(item, now: now);
      return widget.filter == ReservationListFilter.past ? isPast : !isPast;
    }).toList();

    result.sort((a, b) {
      final aDate = _reservationStartDateTime(a) ?? DateTime(1970);
      final bDate = _reservationStartDateTime(b) ?? DateTime(1970);
      return widget.filter == ReservationListFilter.past
          ? bDate.compareTo(aDate)
          : aDate.compareTo(bDate);
    });
    return result;
  }

  String get _pageTitle {
    switch (widget.filter) {
      case ReservationListFilter.reserved:
        return 'مراسمات رزروشده';
      case ReservationListFilter.past:
        return 'مراسمات گذشته';
      case ReservationListFilter.all:
        return 'همه رزروها';
    }
  }

  String get _emptyMessage {
    switch (widget.filter) {
      case ReservationListFilter.reserved:
        return 'در حال حاضر مراسم رزروشده‌ای برای آینده وجود ندارد.';
      case ReservationListFilter.past:
        return 'هنوز مراسم گذشته‌ای ثبت نشده است.';
      case ReservationListFilter.all:
        return 'هنوز رزروی ثبت نشده است.';
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _appApiRequest(
        path: 'reservations.php',
        method: 'GET',
        token: widget.token,
      );
      final raw = data['reservations'];
      if (raw is! List) throw const FormatException('فهرست رزروها معتبر نیست.');
      final fetched = raw
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (!mounted) return;
      setState(() {
        _items = fetched;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _openForm([Map<String, dynamic>? item]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ReservationFormScreen(
          token: widget.token,
          user: widget.user,
          reservation: item,
        ),
      ),
    );
    if (saved == true) await _load();
  }

  Future<void> _cancel(Map<String, dynamic> item) async {
    final id = int.tryParse(item['id']?.toString() ?? '');
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text('لغو رزرو', style: TextStyle(color: gold)),
        content: Text(
          'رزرو «${item['event_title'] ?? ''}» لغو شود؟ سابقه آن حذف نخواهد شد.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('لغو رزرو'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final result = await _appApiRequest(
        path: 'reservations.php',
        method: 'POST',
        token: widget.token,
        body: {'action': 'cancel', 'id': id},
      );
      if (mounted) _showAppMessage(context, result['message'].toString());
      await _load();
    } catch (e) {
      if (mounted) _showAppMessage(context, e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    if (widget.user['role']?.toString() != 'admin') return;
    final id = int.tryParse(item['id']?.toString() ?? '');
    if (id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text('حذف قطعی رزرو', style: TextStyle(color: Colors.redAccent)),
        content: Text(
          'رزرو «${item['event_title'] ?? ''}» برای همیشه از سوابق حذف شود؟ این کار برگشت‌پذیر نیست.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف قطعی'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final result = await _appApiRequest(
        path: 'reservations.php',
        method: 'POST',
        token: widget.token,
        body: {'action': 'delete', 'id': id},
      );
      if (!mounted) return;
      _showAppMessage(context, result['message']?.toString() ?? 'رزرو حذف شد.');
      await _load();
    } catch (e) {
      if (mounted) {
        _showAppMessage(context, e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Widget _moneyLine(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Text('$label: ', style: const TextStyle(color: Colors.white60, fontSize: 12)),
          Expanded(
            child: Text(
              '${_displayMoney(value)} تومان',
              textAlign: TextAlign.left,
              style: const TextStyle(color: goldLight, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredItems = _filteredItems;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: dark,
        foregroundColor: gold,
        title: Text(_pageTitle),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: widget.filter == ReservationListFilter.past
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openForm(),
              backgroundColor: gold,
              foregroundColor: Colors.black,
              icon: const Icon(Icons.add),
              label: const Text('ثبت رزرو'),
            ),
      body: Stack(
        children: [
          const Positioned.fill(child: MusicDecoration()),
          if (_loading && _items.isEmpty)
            const Center(child: CircularProgressIndicator(color: gold))
          else if (_error != null && _items.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    ElevatedButton(onPressed: _load, child: const Text('تلاش دوباره')),
                  ],
                ),
              ),
            )
          else
            RefreshIndicator(
              color: gold,
              onRefresh: _load,
              child: filteredItems.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 170),
                        const Icon(Icons.event_busy, color: gold, size: 54),
                        const SizedBox(height: 12),
                        Center(
                          child: Text(
                            _emptyMessage,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 100),
                      itemCount: filteredItems.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 11),
                      itemBuilder: (context, index) {
                        final item = filteredItems[index];
                        final confirmed = item['status']?.toString() == 'confirmed';
                        final isAdmin = widget.user['role']?.toString() == 'admin';
                        final canManage = _canManage(item) && confirmed;
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: panel.withOpacity(0.96),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: gold.withOpacity(0.55)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.event, color: gold),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      item['event_title']?.toString() ?? 'بدون عنوان',
                                      style: const TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 16),
                                    ),
                                  ),
                                  Chip(
                                    label: Text(confirmed ? 'تأییدشده' : 'لغوشده'),
                                    backgroundColor: confirmed ? Colors.green.shade900 : Colors.red.shade900,
                                    labelStyle: const TextStyle(color: Colors.white, fontSize: 11),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              Text('تاریخ: ${_displayDate(item['event_date']?.toString() ?? '')}  |  ساعت: ${_faDigits('${item['start_time'] ?? ''} تا ${item['end_time'] ?? ''}')}', style: const TextStyle(color: Colors.white70)),
                              const SizedBox(height: 5),
                              Text('محل اجرا: ${item['venue'] ?? '-'}', style: const TextStyle(color: Colors.white70)),
                              Row(
                                children: [
                                  ProfilePhotoView(
                                    imageUrl: item['created_by_profile_image_url']?.toString(),
                                    radius: 13,
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      'ثبت‌کننده: ${item['created_by_name'] ?? '-'}',
                                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(color: Colors.white24, height: 18),
                              _moneyLine('مبلغ قرارداد', item['contract_amount']),
                              _moneyLine('بیعانه', item['deposit_amount']),
                              _moneyLine(
                                'مانده قرارداد',
                                ((double.tryParse(item['contract_amount']?.toString() ?? '') ?? 0) -
                                    (double.tryParse(item['deposit_amount']?.toString() ?? '') ?? 0)),
                              ),
                              if ((item['description']?.toString() ?? '').trim().isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text('توضیحات: ${item['description']}', style: const TextStyle(color: Colors.white70)),
                              ],
                              if (canManage || isAdmin) ...[
                                const Divider(color: Colors.white24, height: 18),
                                Wrap(
                                  alignment: WrapAlignment.end,
                                  spacing: 4,
                                  children: [
                                    if (canManage)
                                      TextButton.icon(
                                        onPressed: () => _openForm(item),
                                        icon: const Icon(Icons.edit, size: 18),
                                        label: const Text('ویرایش'),
                                        style: TextButton.styleFrom(foregroundColor: gold),
                                      ),
                                    if (canManage)
                                      TextButton.icon(
                                        onPressed: () => _cancel(item),
                                        icon: const Icon(Icons.cancel_outlined, size: 18),
                                        label: const Text('لغو رزرو'),
                                        style: TextButton.styleFrom(foregroundColor: Colors.orangeAccent),
                                      ),
                                    if (isAdmin)
                                      TextButton.icon(
                                        onPressed: () => _delete(item),
                                        icon: const Icon(Icons.delete_forever, size: 18),
                                        label: const Text('حذف قطعی'),
                                        style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
          if (_loading && _items.isNotEmpty)
            const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator(color: gold)),
        ],
      ),
    );
  }
}

class CalendarScreen extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;

  const CalendarScreen({super.key, required this.token, required this.user});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  JalaliDate _month = JalaliDate.fromGregorian(DateTime.now()).copyWith(day: 1);
  JalaliDate _selected = JalaliDate.fromGregorian(DateTime.now());
  List<Map<String, dynamic>> _reservations = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _appApiRequest(
        path: 'reservations.php',
        method: 'GET',
        token: widget.token,
      );
      final raw = data['reservations'];
      if (raw is! List) throw const FormatException('فهرست رزروها معتبر نیست.');
      if (!mounted) return;
      setState(() {
        _reservations = raw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  String _key(JalaliDate date) => date.toGregorianIso();

  List<Map<String, dynamic>> _forDate(JalaliDate date) => _reservations
      .where((r) =>
          r['event_date']?.toString() == _key(date) &&
          r['status']?.toString() == 'confirmed')
      .toList();

  @override
  Widget build(BuildContext context) {
    final firstGregorian = JalaliDate(_month.year, _month.month, 1).toGregorian();
    final days = _month.daysInMonth;
    final offset = (firstGregorian.weekday + 1) % 7; // Saturday first.
    final cells = ((offset + days + 6) ~/ 7) * 7;
    final selectedItems = _forDate(_selected);
    const weekdays = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: dark,
        foregroundColor: gold,
        title: const Text('تقویم شمسی اجراها'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: MusicDecoration()),
          ListView(
            padding: const EdgeInsets.all(14),
            children: [
              if (_error != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(12)),
                  child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: gold.withOpacity(0.6)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          onPressed: () => setState(() {
                            _month = _month.addMonths(-1).copyWith(day: 1);
                          }),
                          icon: const Icon(Icons.chevron_right, color: gold),
                        ),
                        Text(
                          '${JalaliDate.monthNames[_month.month - 1]} ${_faDigits(_month.year.toString())}',
                          style: const TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          onPressed: () => setState(() {
                            _month = _month.addMonths(1).copyWith(day: 1);
                          }),
                          icon: const Icon(Icons.chevron_left, color: gold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    GridView.count(
                      crossAxisCount: 7,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      children: weekdays
                          .map((day) => Center(
                                child: Text(day, style: const TextStyle(color: goldLight, fontWeight: FontWeight.bold)),
                              ))
                          .toList(),
                    ),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: cells,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        mainAxisSpacing: 5,
                        crossAxisSpacing: 5,
                        childAspectRatio: 0.95,
                      ),
                      itemBuilder: (context, index) {
                        final day = index - offset + 1;
                        if (day < 1 || day > days) return const SizedBox.shrink();
                        final date = JalaliDate(_month.year, _month.month, day);
                        final count = _forDate(date).length;
                        final selected = date.isSameDay(_selected);
                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => setState(() => _selected = date),
                          child: Container(
                            decoration: BoxDecoration(
                              color: selected ? gold.withOpacity(0.22) : dark,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: selected ? gold : Colors.white12),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(_faDigits(day.toString()), style: TextStyle(color: selected ? gold : Colors.white, fontWeight: FontWeight.bold)),
                                if (count > 0) ...[
                                  const SizedBox(height: 3),
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(color: gold, shape: BoxShape.circle),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'اجراهای ${JalaliDate.monthNames[_selected.month - 1]} ${_faDigits(_selected.day.toString())} ${_faDigits(_selected.year.toString())}',
                style: const TextStyle(color: gold, fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (_loading && _reservations.isEmpty)
                const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(color: gold)))
              else if (selectedItems.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text('برای این روز اجرایی ثبت نشده است.', style: TextStyle(color: Colors.white70))),
                )
              else
                ...selectedItems.map((item) => Card(
                      color: panel,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: gold.withOpacity(0.5))),
                      child: ListTile(
                        leading: ProfilePhotoView(
                          imageUrl: item['created_by_profile_image_url']?.toString(),
                          radius: 21,
                        ),
                        title: Text(item['event_title']?.toString() ?? '', style: const TextStyle(color: gold)),
                        subtitle: Text(
                          '${_faDigits('${item['start_time'] ?? ''} تا ${item['end_time'] ?? ''}')}  |  ${item['venue'] ?? ''}\nثبت‌کننده: ${item['created_by_name'] ?? '-'}',
                          style: const TextStyle(color: Colors.white70),
                        ),
                        isThreeLine: true,
                      ),
                    )),
            ],
          ),
        ],
      ),
    );
  }
}

class ReportsScreen extends StatefulWidget {
  final String token;
  const ReportsScreen({super.key, required this.token});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _appApiRequest(path: 'reservations.php', method: 'GET', token: widget.token);
      final raw = data['reservations'];
      if (raw is! List) throw const FormatException('فهرست رزروها معتبر نیست.');
      if (!mounted) return;
      setState(() {
        _items = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Widget _reportCard(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gold.withOpacity(0.65)),
      ),
      child: Row(
        children: [
          CircleAvatar(backgroundColor: gold.withOpacity(0.16), child: Icon(icon, color: gold)),
          const SizedBox(width: 13),
          Expanded(child: Text(title, style: const TextStyle(color: Colors.white70))),
          Text(value, style: const TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final confirmed = _items.where((e) => e['status']?.toString() == 'confirmed').toList();
    final cancelled = _items.where((e) => e['status']?.toString() == 'cancelled').length;
    double sum(String key) => confirmed.fold<double>(
      0,
      (total, item) => total + (double.tryParse(item[key]?.toString() ?? '') ?? 0.0),
    );
    final contract = sum('contract_amount');
    final deposit = sum('deposit_amount');
    final remaining = contract - deposit;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: dark,
        foregroundColor: gold,
        title: const Text('گزارش‌ها'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: MusicDecoration()),
          if (_loading && _items.isEmpty)
            const Center(child: CircularProgressIndicator(color: gold))
          else if (_error != null && _items.isEmpty)
            Center(child: Padding(padding: const EdgeInsets.all(22), child: Text(_error!, textAlign: TextAlign.center)))
          else
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _reportCard('تعداد رزروهای تأییدشده', _faDigits(confirmed.length.toString()), Icons.event_available),
                const SizedBox(height: 11),
                _reportCard('تعداد رزروهای لغوشده', _faDigits(cancelled.toString()), Icons.event_busy),
                const SizedBox(height: 11),
                _reportCard('جمع مبلغ قراردادها', '${_displayMoney(contract)} تومان', Icons.payments),
                const SizedBox(height: 11),
                _reportCard('جمع بیعانه‌ها', '${_displayMoney(deposit)} تومان', Icons.account_balance_wallet),
                const SizedBox(height: 11),
                _reportCard('مانده قابل دریافت', '${_displayMoney(remaining)} تومان', Icons.calculate),
                const SizedBox(height: 12),
                const Text('گزارش مالی بر اساس رزروهای تأییدشده محاسبه می‌شود.', style: TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
        ],
      ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;

  const SettingsScreen({super.key, required this.token, required this.user});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _saving = false;
  bool _obscure = true;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _changePassword() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    if (_newController.text != _confirmController.text) {
      _showAppMessage(context, 'تکرار رمز جدید با رمز واردشده یکسان نیست.');
      return;
    }
    setState(() => _saving = true);
    try {
      final result = await _appApiRequest(
        path: 'account.php',
        method: 'POST',
        token: widget.token,
        body: {
          'current_password': _currentController.text,
          'new_password': _newController.text,
        },
      );
      if (!mounted) return;
      _currentController.clear();
      _newController.clear();
      _confirmController.clear();
      _showAppMessage(context, result['message']?.toString() ?? 'رمز تغییر کرد.');
    } catch (e) {
      if (mounted) _showAppMessage(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _passwordField(TextEditingController controller, String label) {
    return TextFormField(
      controller: controller,
      obscureText: _obscure,
      textDirection: TextDirection.ltr,
      decoration: _appFieldDecoration(label).copyWith(
        suffixIcon: IconButton(
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off, color: gold),
        ),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) return 'این قسمت الزامی است';
        if (identical(controller, _newController) && value.length < 8) {
          return 'رمز جدید باید حداقل ۸ کاراکتر باشد';
        }
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.user['full_name']?.toString() ?? 'کاربر';
    final username = widget.user['username']?.toString() ?? '';
    final role = widget.user['role']?.toString() == 'admin' ? 'مدیر اصلی' : 'عضو ارکستر';
    return Scaffold(
      appBar: AppBar(backgroundColor: dark, foregroundColor: gold, title: const Text('تنظیمات حساب')),
      body: Stack(
        children: [
          const Positioned.fill(child: MusicDecoration()),
          ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: gold.withOpacity(0.6))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(child: ProfilePhotoControl(token: widget.token, user: widget.user, radius: 42)),
                    const SizedBox(height: 8),
                    Text(name, style: const TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    Text('نام کاربری: $username', style: const TextStyle(color: Colors.white70)),
                    Text('سطح دسترسی: $role', style: const TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const Text('تغییر رمز عبور', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
              const SizedBox(height: 12),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    _passwordField(_currentController, 'رمز عبور فعلی'),
                    const SizedBox(height: 12),
                    _passwordField(_newController, 'رمز جدید (حداقل ۸ کاراکتر)'),
                    const SizedBox(height: 12),
                    _passwordField(_confirmController, 'تکرار رمز جدید'),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _saving ? null : _changePassword,
                        style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: Colors.black),
                        icon: _saving
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                            : const Icon(Icons.lock_reset),
                        label: const Text('تغییر رمز عبور'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text('اطلاعات و گزارش‌ها از سرور دریافت می‌شوند. برای استفاده از امکانات آنلاین، اتصال اینترنت لازم است.', style: TextStyle(color: Colors.white54, height: 1.5)),
            ],
          ),
        ],
      ),
    );
  }
}

class DashboardReservationCounters extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;

  const DashboardReservationCounters({
    super.key,
    required this.token,
    required this.user,
  });

  @override
  State<DashboardReservationCounters> createState() =>
      _DashboardReservationCountersState();
}

class _DashboardReservationCountersState
    extends State<DashboardReservationCounters> {
  bool _loading = true;
  String? _error;
  int _reservedCount = 0;
  int _pastCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await _appApiRequest(
        path: 'reservations.php',
        method: 'GET',
        token: widget.token,
      );
      final raw = data['reservations'];
      if (raw is! List) throw const FormatException('فهرست رزروها معتبر نیست.');

      final now = DateTime.now();
      var reserved = 0;
      var past = 0;
      for (final value in raw) {
        if (value is! Map) continue;
        final item = Map<String, dynamic>.from(value);
        if (item['status']?.toString() != 'confirmed') continue;
        if (_reservationIsPast(item, now: now)) {
          past++;
        } else {
          reserved++;
        }
      }
      if (!mounted) return;
      setState(() {
        _reservedCount = reserved;
        _pastCount = past;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _openReservations(
    BuildContext context,
    ReservationListFilter filter,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReservationsScreen(
          token: widget.token,
          user: widget.user,
          filter: filter,
        ),
      ),
    );
  }

  Widget _counterCard(
    BuildContext context,
    String title,
    int value,
    IconData icon,
    ReservationListFilter filter,
  ) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openReservations(context, filter),
        child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            decoration: BoxDecoration(
              color: panel.withOpacity(0.96),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: gold.withOpacity(0.65)),
            ),
            child: Column(
              children: [
                Icon(icon, color: gold, size: 25),
                const SizedBox(height: 6),
                Text(
                  _loading ? '—' : _faDigits(value.toString()),
                  style: const TextStyle(
                    color: gold,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 3),
                const Icon(Icons.touch_app, color: Colors.white30, size: 14),
              ],
            ),
          ),
        ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            _counterCard(
              context,
              'مراسمات رزروشده',
              _reservedCount,
              Icons.event_available,
              ReservationListFilter.reserved,
            ),
            const SizedBox(width: 10),
            _counterCard(
              context,
              'مراسمات گذشته',
              _pastCount,
              Icons.history,
              ReservationListFilter.past,
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 5),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('به‌روزرسانی شمارنده‌ها'),
              style: TextButton.styleFrom(foregroundColor: gold),
            ),
          ),
        ] else ...[
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: 'به‌روزرسانی آمار',
              onPressed: _load,
              icon: const Icon(Icons.refresh, color: Colors.white54, size: 18),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ],
    );
  }
}

class LatestReservationsPreview extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;

  const LatestReservationsPreview({
    super.key,
    required this.token,
    required this.user,
  });

  @override
  State<LatestReservationsPreview> createState() =>
      _LatestReservationsPreviewState();
}

class _LatestReservationsPreviewState extends State<LatestReservationsPreview> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  DateTime _now = DateTime.now();
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await _appApiRequest(
        path: 'reservations.php',
        method: 'GET',
        token: widget.token,
      );
      final raw = data['reservations'];
      if (raw is! List) {
        throw const FormatException('فهرست رزروها معتبر نیست.');
      }
      final fetched = raw
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .where((item) => item['status']?.toString() == 'confirmed')
          .toList();
      if (!mounted) return;
      setState(() {
        _items = fetched;
        _loading = false;
        _now = DateTime.now();
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic>? get _nextReservation {
    final upcoming = _items.where((item) {
      final start = _reservationStartDateTime(item);
      return start != null && start.isAfter(_now);
    }).toList();

    upcoming.sort((a, b) {
      return _reservationStartDateTime(a)!
          .compareTo(_reservationStartDateTime(b)!);
    });

    return upcoming.isEmpty ? null : upcoming.first;
  }

  String _twoDigits(int value) => value.toString().padLeft(2, '0');

  Widget _countdownUnit(String number, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
        margin: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: dark.withOpacity(0.8),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: gold.withOpacity(0.35)),
        ),
        child: Column(
          children: [
            Text(
              _faDigits(number),
              style: const TextStyle(
                color: gold,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10)),
          ],
        ),
      ),
    );
  }

  Widget _nextEventCard() {
    final next = _nextReservation;
    if (next == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: dark.withOpacity(0.65),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: gold.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.event_available, color: gold, size: 22),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                _loading
                    ? 'در حال بررسی مراسم بعدی...'
                    : 'در حال حاضر مراسم آینده‌ای ثبت نشده است.',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    final startsAt = _reservationStartDateTime(next)!;
    var remaining = startsAt.difference(_now);
    if (remaining.isNegative) remaining = Duration.zero;

    final days = remaining.inDays;
    final hours = remaining.inHours % 24;
    final minutes = remaining.inMinutes % 60;
    final seconds = remaining.inSeconds % 60;
    final eventTime = next['start_time']?.toString() ?? '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark.withOpacity(0.72),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: gold.withOpacity(0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.hourglass_top, color: gold, size: 19),
              SizedBox(width: 7),
              Text(
                'مراسم بعدی',
                style: TextStyle(color: gold, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            next['event_title']?.toString() ?? 'بدون عنوان',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${_displayDate(next['event_date']?.toString() ?? '')}  ·  ساعت ${_faDigits(eventTime)}',
            style: const TextStyle(color: goldLight, fontSize: 12),
          ),
          if ((next['venue']?.toString() ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              'محل اجرا: ${next['venue']}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white60, fontSize: 11),
            ),
          ],
          const SizedBox(height: 11),
          const Text(
            'زمان باقی‌مانده تا شروع مراسم',
            style: TextStyle(color: Colors.white60, fontSize: 11),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              _countdownUnit(_twoDigits(days), 'روز'),
              _countdownUnit(_twoDigits(hours), 'ساعت'),
              _countdownUnit(_twoDigits(minutes), 'دقیقه'),
              _countdownUnit(_twoDigits(seconds), 'ثانیه'),
            ],
          ),
        ],
      ),
    );
  }

  void _openReserved() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReservationsScreen(
          token: widget.token,
          user: widget.user,
          filter: ReservationListFilter.reserved,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final latestItems = _items.take(3).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF302316), Color(0xFF17120D)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gold.withOpacity(0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: _openReserved,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  const Icon(Icons.music_note, color: gold, size: 22),
                  const SizedBox(width: 7),
                  const Expanded(
                    child: Text(
                      'آخرین رزروها',
                      style: TextStyle(
                        color: gold,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const Text(
                    'مشاهده',
                    style: TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                  const SizedBox(width: 3),
                  const Icon(Icons.chevron_left, color: gold),
                ],
              ),
            ),
          ),
          const Divider(color: Colors.white24),
          _nextEventCard(),
          const SizedBox(height: 11),
          const Text(
            'فهرست رزروهای اخیر',
            style: TextStyle(color: goldLight, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 5),
          if (_loading && latestItems.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: gold),
                ),
              ),
            )
          else if (latestItems.isEmpty)
            const Text(
              'هنوز رزرو تأییدشده‌ای ثبت نشده است',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            )
          else
            ...latestItems.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    const Icon(Icons.event_available, color: gold, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${item['event_title'] ?? 'بدون عنوان'} · ${_displayDate(item['event_date']?.toString() ?? '')} · ${_faDigits(item['start_time']?.toString() ?? '')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: 'به‌روزرسانی رزروها',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh, color: Colors.white54, size: 18),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
    );
  }
}
