
import 'package:flutter/material.dart';

void main() {
  runApp(const AvayeKavirApp());
}

const Color gold = Color(0xFFFFC247);
const Color goldLight = Color(0xFFFFD77A);
const Color dark = Color(0xFF080808);
const Color panel = Color(0xFF191613);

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
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        );
      },
      home: const LoginScreen(),
    );
  }
}

// لوگوی اصلی برنامه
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
        errorBuilder: (context, error, stackTrace) {
          return Icon(
            Icons.music_note,
            color: gold,
            size: size * 0.55,
          );
        },
      ),
    );
  }
}

// پس زمینه تزئینی موسیقی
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

    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
    );

    final notes = ['♫', '♪', '♬', '♪', '♫'];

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

    // خطوط افق و کویر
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

// صفحه ورود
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

  void login() {
    if (usernameController.text.trim().isEmpty ||
        passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('نام کاربری و رمز عبور را وارد کنید'),
        ),
      );
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const HomeScreen(),
      ),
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
          const Positioned.fill(
            child: MusicDecoration(),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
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
                            style: TextStyle(
                              color: goldLight,
                              fontSize: 15,
                            ),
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
                              onPressed: () {
                                setState(() {
                                  hidePassword = !hidePassword;
                                });
                              },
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
                                onChanged: (value) {
                                  setState(() {
                                    rememberMe = value ?? false;
                                  });
                                },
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
                              onPressed: login,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: gold,
                                foregroundColor: Colors.black,
                                elevation: 8,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                              ),
                              child: const Row(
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
                );
              },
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
          borderSide: BorderSide(
            color: gold.withOpacity(0.75),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(35),
          borderSide: const BorderSide(
            color: gold,
            width: 2,
          ),
        ),
      ),
    );
  }
}

// صفحه اصلی
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  final List<Map<String, dynamic>> items = const [
    {
      'title': 'ثبت رزرو جدید',
      'icon': Icons.add_box_outlined,
    },
    {
      'title': 'تقویم اجراها',
      'icon': Icons.calendar_month,
    },
    {
      'title': 'مشاهده رزروها',
      'icon': Icons.receipt_long,
    },
    {
      'title': 'اعضای ارکستر',
      'icon': Icons.groups,
    },
    {
      'title': 'گزارش‌ها',
      'icon': Icons.bar_chart,
    },
    {
      'title': 'تنظیمات',
      'icon': Icons.settings,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: dark,
        elevation: 0,
        title: const Text(
          'مراسمات آوای کویر',
          style: TextStyle(
            color: gold,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: gold),
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => const LoginScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          const Positioned.fill(
            child: MusicDecoration(),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
              child: Column(
                children: [
                  const LogoView(size: 145),

                  const SizedBox(height: 5),

                  const Text(
                    'مراسمات آوای کویر',
                    style: TextStyle(
                      color: gold,
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'سامانه مدیریت اجراها و رزرو مراسم',
                    style: TextStyle(
                      color: goldLight,
                      fontSize: 15,
                    ),
                  ),

                  const SizedBox(height: 22),

                  // کارت خوشامدگویی عضو
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF302316),
                          Color(0xFF17120D),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: gold.withOpacity(0.8),
                      ),
                    ),
                    child: const Row(
                      children: [
                        CircleAvatar(
                          radius: 27,
                          backgroundColor: gold,
                          child: Icon(
                            Icons.person,
                            color: Colors.black,
                            size: 32,
                          ),
                        ),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'خوش آمدید',
                                style: TextStyle(
                                  color: gold,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 5),
                              Text(
                                'عضو ارکستر آوای کویر',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_left,
                          color: gold,
                          size: 30,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // منوی اصلی
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 1.12,
                    ),
                    itemBuilder: (context, index) {
                      final item = items[index];

                      return InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${item['title']} به زودی فعال می‌شود',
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
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: gold.withOpacity(0.8),
                              width: 1.1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: gold.withOpacity(0.08),
                                blurRadius: 12,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                item['icon'] as IconData,
                                color: gold,
                                size: 43,
                              ),
                              const SizedBox(height: 15),
                              Text(
                                item['title'] as String,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 24),

                  // آخرین رزرو
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF302316),
                          Color(0xFF17120D),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: gold.withOpacity(0.75),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.music_note,
                              color: gold,
                              size: 25,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'آخرین رزروها',
                              style: TextStyle(
                                color: gold,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Spacer(),
                            Icon(
                              Icons.chevron_left,
                              color: gold,
                            ),
                          ],
                        ),

                        const Divider(color: Colors.white24),

                        const Text(
                          'هنوز رزروی ثبت نشده است',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),

                        const SizedBox(height: 12),

                        const Text(
                          'پس از اتصال سامانه رزرو، آخرین مراسم‌ها و مبالغ اینجا نمایش داده می‌شوند.',
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  const Text(
                    'مراسمات آوای کویر',
                    style: TextStyle(
                      color: gold,
                      fontSize: 13,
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
