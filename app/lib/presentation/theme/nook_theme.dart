import 'package:material_ui/material_ui.dart';

abstract final class NookColors {
  static const Color stageBgTop = Color(0xFF0A101B);
  static const Color stageBgMid = Color(0xFF101929);
  static const Color stageBgBottom = Color(0xFF090E17);

  static const Color surfaceCard = Color(0xFF151F30);
  static const Color surfaceElevated = Color(0xFF1D2940);
  static const Color borderSubtle = Color(0x26FFFFFF);

  static const Color warmAmber = Color(0xFFF6A96D);
  static const Color listeningTeal = Color(0xFF2FD3BD);
  static const Color thinkingViolet = Color(0xFF8C75F8);
  static const Color speakingCoral = Color(0xFFFF7A6B);
  static const Color dangerRed = Color(0xFFE55353);

  // Paper / editorial magazine tone for Daily Notes
  static const Color paperBg = Color(0xFFF9F5EE);
  static const Color paperCard = Color(0xFFFFFDF9);
  static const Color paperInk = Color(0xFF221E1A);
  static const Color paperMutedInk = Color(0xFF6E655C);
  static const Color paperBorder = Color(0xFFE8DFD3);
}

class NookTheme {
  static ThemeData buildDarkTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: NookColors.listeningTeal,
      brightness: Brightness.dark,
      surface: NookColors.stageBgMid,
      primary: NookColors.listeningTeal,
      secondary: NookColors.warmAmber,
      error: NookColors.dangerRed,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: NookColors.stageBgTop,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: NookColors.surfaceCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: NookColors.borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: NookColors.surfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: NookColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: NookColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: NookColors.listeningTeal,
            width: 1.5,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: NookColors.surfaceElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
