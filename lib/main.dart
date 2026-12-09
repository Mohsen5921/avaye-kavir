import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

void main() {
  runApp(const AvayeKavirApp());
}

const Color gold = Color(0xFFFFC247);
const Color goldLight = Color(0xFFFFD77A);
const Color dark = Color(0xFF080808);
const Color panel = Color(0xFF191613);
const String apiBaseUrl = 'https://avakv.ir/avaye-kavir-api';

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
        child: child!,
      ),
      home: const LoginScreen(),
    );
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
    {'title': 'ثبت رزرو جدید', 'icon': Icons.add_box_outlined},
    {'title': 'تقویم اجراها', 'icon': Icons.calendar_month},
    {'title': 'مشاهده رزروها', 'icon': Icons.receipt_long},
    {'title': 'اعضای ارکستر', 'icon': Icons.groups},
    {'title': 'گزارش‌ها', 'icon': Icons.bar_chart},
    {'title': 'تنظیمات', 'icon': Icons.settings},
  ];

  Future<void> _logout(BuildContext context) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client
          .postUrl(Uri.parse('$apiBaseUrl/logout.php'))
          .timeout(const Duration(seconds: 20));
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(
            const Duration(seconds: 20),
          );
      final responseText = await utf8.decoder.bind(response).join();
      final data = jsonDecode(responseText);
      if (response.statusCode == 200 &&
          data is Map &&
          data['success'] == true) {
        if (!context.mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('خروج از حساب انجام نشد')),
        );
      }
    } on TimeoutException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('زمان اتصال به سرور تمام شد')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ارتباط با سرور برقرار نشد')),
        );
      }
    } finally {
      client.close(force: true);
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
                        const CircleAvatar(
                          radius: 22,
                          backgroundColor: gold,
                          child: Icon(Icons.person, color: Colors.black, size: 27),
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
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: visibleItems.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.55,
                    ),
                    itemBuilder: (context, index) {
                      final item = visibleItems[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(19),
                        onTap: () {
                          if (item['title'] == 'اعضای ارکستر') {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MembersScreen(token: token),
                              ),
                            );
                            return;
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${item['title']} در مرحله بعد فعال می‌شود',
                              ),
                            ),
                          );
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                              colors: [
                                Color(0xFF29221A),
                                Color(0xFF151311),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(19),
                            border: Border.all(color: gold.withOpacity(0.8)),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                item['icon'] as IconData,
                                color: gold,
                                size: 34,
                              ),
                              const SizedBox(height: 7),
                              Text(
                                item['title'] as String,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF302316), Color(0xFF17120D)],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: gold.withOpacity(0.8)),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.music_note, color: gold, size: 22),
                            SizedBox(width: 7),
                            Text(
                              'آخرین رزروها',
                              style: TextStyle(
                                color: gold,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Spacer(),
                            Icon(Icons.chevron_left, color: gold),
                          ],
                        ),
                        Divider(color: Colors.white24),
                        Text(
                          'هنوز رزروی ثبت نشده است',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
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
                    decoration: _memberDecoration('رمز عبور (حداقل ۱۲ کاراکتر)').copyWith(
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
                    validator: (value) => (value ?? '').length < 12
                        ? 'رمز باید حداقل ۱۲ کاراکتر باشد'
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
              decoration: _memberDecoration('رمز جدید (حداقل ۱۲ کاراکتر)').copyWith(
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
              validator: (value) => (value ?? '').length < 12
                  ? 'رمز باید حداقل ۱۲ کاراکتر باشد'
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
                              CircleAvatar(
                                backgroundColor: active ? gold : Colors.grey.shade700,
                                child: Icon(
                                  Icons.person,
                                  color: active ? Colors.black : Colors.white70,
                                ),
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
