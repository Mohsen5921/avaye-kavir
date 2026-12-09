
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
          return const Icon(
            Icons.music_note,
            color: Color(0xFFFFC247),
            size: 70,
          );
        },
      ),
    );
  }
}
