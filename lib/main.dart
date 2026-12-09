
import 'package:flutter/material.dart';

void main() {
  runApp(const AvayeKavirApp());
}

const Color gold = Color(0xFFFFC247);
const Color darkGold = Color(0xFFB88624);
const Color black = Color(0xFF080808);

class AvayeKavirApp extends StatelessWidget {
  const AvayeKavirApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'رزرو آوای کویر',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: black,
        colorScheme: const ColorScheme.dark(
          primary: gold,
          secondary: darkGold,
        ),
        fontFamily: 'Roboto',
      ),
      home: const LoginScreen(),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final username = TextEditingController();
  final password = TextEditingController();
  bool hidePassword = true;

  @override
  void dispose() {
    username.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF171108), black, Color(0xFF100C04)],
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  const SizedBox(height: 35),
                  const LogoView(size: 125),
                  const SizedBox(height: 20),
                  const Text(
                    'آوای کویر',
                    style: TextStyle(
                      color: gold,
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'سامانه مدیریت اجراها و رزرو مراسم',
                    style: TextStyle(color: Colors.white70, fontSize: 15),
                  ),
                  const SizedBox(height: 55),
                  inputField(
                    controller: username,
                    hint: 'نام کاربری',
                    icon: Icons.person_outline,
                  ),
                  const SizedBox(height: 20),
                  inputField(
                    controller: password,
                    hint: 'رمز عبور',
                    icon: Icons.lock_outline,
                    obscure: hidePassword,
                    suffix: IconButton(
                      onPressed: () {
                        setState(() => hidePassword = !hidePassword);
                      },
                      icon: Icon(
                        hidePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                        color: gold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 58,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      onPressed: () {
                        if (username.text.trim().isEmpty ||
                            password.text.isEmpty) {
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
                      },
                      child: const Text(
                        'ورود به برنامه',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 35),
                  const Text(
                    'ویژه اعضای ارکستر آوای کویر',
                    style: TextStyle(color: Colors.white54),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget inputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscure = false,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white54),
        prefixIcon: Icon(icon, color: gold),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFF19150D),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: darkGold),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: gold, width: 2),
        ),
      ),
    );
  }
}

class LogoView extends StatelessWidget {
  final double size;

  const LogoView({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: gold, width: 2),
        gradient: const RadialGradient(
          colors: [Color(0xFF49300A), black],
        ),
        boxShadow: [
          BoxShadow(
            color: gold.withOpacity(0.25),
            blurRadius: 22,
          ),
        ],
      ),
      child: const Center(
        child: Text(
          'AK',
          style: TextStyle(
            color: gold,
            fontSize: 53,
            fontWeight: FontWeight.bold,
            fontStyle: FontStyle.italic,
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = [
      {'title': 'ثبت رزرو جدید', 'icon': Icons.add_box_outlined},
      {'title': 'تقویم اجراها', 'icon': Icons.calendar_month},
      {'title': 'مشاهده رزروها', 'icon': Icons.receipt_long},
      {'title': 'اعضای ارکستر', 'icon': Icons.groups},
      {'title': 'گزارش‌ها', 'icon': Icons.analytics},
      {'title': 'تنظیمات', 'icon': Icons.settings},
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: black,
          title: const Text(
            'رزرو آوای کویر',
            style: TextStyle(color: gold, fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              onPressed: () {},
              icon: const Icon(Icons.notifications_none, color: gold),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              const LogoView(size: 100),
              const SizedBox(height: 12),
              const Text(
                'آوای کویر',
                style: TextStyle(
                  color: gold,
                  fontSize: 27,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 25),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF19150D),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: darkGold),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.account_circle, color: gold, size: 45),
                    SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('به سامانه آوای کویر خوش آمدید'),
                        SizedBox(height: 6),
                        Text(
                          'سامانه مدیریت اجراها',
                          style: TextStyle(color: gold, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 1.15,
                ),
                itemBuilder: (context, index) {
                  return InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '${items[index]['title']} در مرحله بعد فعال می‌شود',
                          ),
                        ),
                      );
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF19150D),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: darkGold),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            items[index]['icon'] as IconData,
                            color: gold,
                            size: 42,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            items[index]['title'] as String,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 25),
              const Text(
                'آخرین رزروها',
                style: TextStyle(
                  color: gold,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF19150D),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: darkGold),
                ),
                child: const Text(
                  'هنوز رزروی ثبت نشده است.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
