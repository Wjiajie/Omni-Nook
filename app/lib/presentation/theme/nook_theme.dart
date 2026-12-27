import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Legacy static accent/surface constants kept for shaders, avatars, and tests.
abstract final class NookColors {
  static const Color stageBgTop = Color(0xFF0A101B);
  static const Color stageBgMid = Color(0xFF101929);
  static const Color stageBgBottom = Color(0xFF090E17);

  static const Color surfaceCard = Color(0xFF151F30);
  static const Color surfaceElevated = Color(0xFF1D2940);
  static const Color borderSubtle = Color(0x33FFFFFF);

  static const Color warmAmber = Color(0xFFF6A96D);
  static const Color listeningTeal = Color(0xFF2FD3BD);
  static const Color thinkingViolet = Color(0xFF8C75F8);
  static const Color speakingCoral = Color(0xFFFF7A6B);
  static const Color dangerRed = Color(0xFFE55353);

  // Paper / editorial magazine tone for Daily Notes
  static const Color paperBg = Color(0xFFEFE6D6);
  static const Color paperCard = Color(0xFFFFFBF2);
  static const Color paperInk = Color(0xFF1F1913);
  static const Color paperMutedInk = Color(0xFF5A4E42);
  static const Color paperBorder = Color(0xFFD8CBB5);
}

/// High-contrast semantic palette injected via [ThemeExtension] for System / Light / Dark.
/// Text contrast targets >= 4.8:1 for all primary, secondary, and hint copy.
@immutable
class NookPalette extends ThemeExtension<NookPalette> {
  const NookPalette({
    required this.isDark,
    required this.stageBgTop,
    required this.stageBgMid,
    required this.stageBgBottom,
    required this.surfaceCard,
    required this.surfaceElevated,
    required this.glassSurface,
    required this.borderSubtle,
    required this.divider,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accentPrimary,
    required this.onAccentPrimary,
    required this.accentWarm,
    required this.accentViolet,
    required this.accentCoral,
    required this.danger,
    required this.notebookDeskBg,
    required this.notebookLeatherSpine,
    required this.notebookPaper,
    required this.notebookPaperAlt,
    required this.notebookRuledLine,
    required this.notebookMarginLine,
    required this.notebookRingMetal,
    required this.notebookInk,
    required this.notebookInkSecondary,
    required this.notebookInkMuted,
    required this.notebookBookmarkRed,
    required this.notebookStampAccent,
    required this.notebookQuoteBg,
    required this.notebookShadow,
  });

  final bool isDark;

  final Color stageBgTop;
  final Color stageBgMid;
  final Color stageBgBottom;
  final Color surfaceCard;
  final Color surfaceElevated;
  final Color glassSurface;
  final Color borderSubtle;
  final Color divider;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accentPrimary;
  final Color onAccentPrimary;
  final Color accentWarm;
  final Color accentViolet;
  final Color accentCoral;
  final Color danger;

  // Skeuomorphic physical notebook tokens
  final Color notebookDeskBg;
  final Color notebookLeatherSpine;
  final Color notebookPaper;
  final Color notebookPaperAlt;
  final Color notebookRuledLine;
  final Color notebookMarginLine;
  final Color notebookRingMetal;
  final Color notebookInk;
  final Color notebookInkSecondary;
  final Color notebookInkMuted;
  final Color notebookBookmarkRed;
  final Color notebookStampAccent;
  final Color notebookQuoteBg;
  final Color notebookShadow;

  static const NookPalette dark = NookPalette(
    isDark: true,
    stageBgTop: Color(0xFF0A101B),
    stageBgMid: Color(0xFF101929),
    stageBgBottom: Color(0xFF090E17),
    surfaceCard: Color(0xFF151F30),
    surfaceElevated: Color(0xFF1E2B42),
    glassSurface: Color(0x1FFFFFFF),
    borderSubtle: Color(0x38FFFFFF),
    divider: Color(0x2BFFFFFF),
    textPrimary: Color(0xFFF5F7FB),
    textSecondary: Color(0xFFD0D8E6),
    textMuted: Color(0xFFAAB5C7),
    accentPrimary: Color(0xFF2FD3BD),
    onAccentPrimary: Color(0xFF04171A),
    accentWarm: Color(0xFFF6AE72),
    accentViolet: Color(0xFF9C88FF),
    accentCoral: Color(0xFFFF8274),
    danger: Color(0xFFFF6B6B),
    notebookDeskBg: Color(0xFF1E1916),
    notebookLeatherSpine: Color(0xFF6B4C3E),
    notebookPaper: Color(0xFF2B241F),
    notebookPaperAlt: Color(0xFF352C26),
    notebookRuledLine: Color(0x2CF3DEC2),
    notebookMarginLine: Color(0x4DE59088),
    notebookRingMetal: Color(0xFFB3A596),
    notebookInk: Color(0xFFF9F1E4),
    notebookInkSecondary: Color(0xFFDDCDB8),
    notebookInkMuted: Color(0xFFBAA792),
    notebookBookmarkRed: Color(0xFFD97270),
    notebookStampAccent: Color(0xFFF0B07B),
    notebookQuoteBg: Color(0x29F0B07B),
    notebookShadow: Color(0x80000000),
  );

  static const NookPalette light = NookPalette(
    isDark: false,
    stageBgTop: Color(0xFFF5F2EC),
    stageBgMid: Color(0xFFEDE8DE),
    stageBgBottom: Color(0xFFE3DDD1),
    surfaceCard: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFF4F1EB),
    glassSurface: Color(0xD9FFFFFF),
    borderSubtle: Color(0x261E242E),
    divider: Color(0x211E242E),
    textPrimary: Color(0xFF151922),
    textSecondary: Color(0xFF374151),
    textMuted: Color(0xFF525D6E),
    accentPrimary: Color(0xFF0D7D70),
    onAccentPrimary: Color(0xFFFFFFFF),
    accentWarm: Color(0xFFB55D1C),
    accentViolet: Color(0xFF5D46D4),
    accentCoral: Color(0xFFC94B3E),
    danger: Color(0xFFC62828),
    notebookDeskBg: Color(0xFFF2E6D8),
    notebookLeatherSpine: Color(0xFFA86F5B),
    notebookPaper: Color(0xFFFFFDF7),
    notebookPaperAlt: Color(0xFFFBF2E4),
    notebookRuledLine: Color(0xFFE5D4BE),
    notebookMarginLine: Color(0x99E59A93),
    notebookRingMetal: Color(0xFFBDA99A),
    notebookInk: Color(0xFF3B2D24),
    notebookInkSecondary: Color(0xFF5D483B),
    notebookInkMuted: Color(0xFF7B6353),
    notebookBookmarkRed: Color(0xFFE07A7A),
    notebookStampAccent: Color(0xFFC8744B),
    notebookQuoteBg: Color(0x22EFA97E),
    notebookShadow: Color(0x266A4A33),
  );

  @override
  NookPalette copyWith({
    bool? isDark,
    Color? stageBgTop,
    Color? stageBgMid,
    Color? stageBgBottom,
    Color? surfaceCard,
    Color? surfaceElevated,
    Color? glassSurface,
    Color? borderSubtle,
    Color? divider,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accentPrimary,
    Color? onAccentPrimary,
    Color? accentWarm,
    Color? accentViolet,
    Color? accentCoral,
    Color? danger,
    Color? notebookDeskBg,
    Color? notebookLeatherSpine,
    Color? notebookPaper,
    Color? notebookPaperAlt,
    Color? notebookRuledLine,
    Color? notebookMarginLine,
    Color? notebookRingMetal,
    Color? notebookInk,
    Color? notebookInkSecondary,
    Color? notebookInkMuted,
    Color? notebookBookmarkRed,
    Color? notebookStampAccent,
    Color? notebookQuoteBg,
    Color? notebookShadow,
  }) {
    return NookPalette(
      isDark: isDark ?? this.isDark,
      stageBgTop: stageBgTop ?? this.stageBgTop,
      stageBgMid: stageBgMid ?? this.stageBgMid,
      stageBgBottom: stageBgBottom ?? this.stageBgBottom,
      surfaceCard: surfaceCard ?? this.surfaceCard,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      glassSurface: glassSurface ?? this.glassSurface,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      divider: divider ?? this.divider,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accentPrimary: accentPrimary ?? this.accentPrimary,
      onAccentPrimary: onAccentPrimary ?? this.onAccentPrimary,
      accentWarm: accentWarm ?? this.accentWarm,
      accentViolet: accentViolet ?? this.accentViolet,
      accentCoral: accentCoral ?? this.accentCoral,
      danger: danger ?? this.danger,
      notebookDeskBg: notebookDeskBg ?? this.notebookDeskBg,
      notebookLeatherSpine: notebookLeatherSpine ?? this.notebookLeatherSpine,
      notebookPaper: notebookPaper ?? this.notebookPaper,
      notebookPaperAlt: notebookPaperAlt ?? this.notebookPaperAlt,
      notebookRuledLine: notebookRuledLine ?? this.notebookRuledLine,
      notebookMarginLine: notebookMarginLine ?? this.notebookMarginLine,
      notebookRingMetal: notebookRingMetal ?? this.notebookRingMetal,
      notebookInk: notebookInk ?? this.notebookInk,
      notebookInkSecondary: notebookInkSecondary ?? this.notebookInkSecondary,
      notebookInkMuted: notebookInkMuted ?? this.notebookInkMuted,
      notebookBookmarkRed: notebookBookmarkRed ?? this.notebookBookmarkRed,
      notebookStampAccent: notebookStampAccent ?? this.notebookStampAccent,
      notebookQuoteBg: notebookQuoteBg ?? this.notebookQuoteBg,
      notebookShadow: notebookShadow ?? this.notebookShadow,
    );
  }

  @override
  NookPalette lerp(covariant ThemeExtension<NookPalette>? other, double t) {
    if (other is! NookPalette) return this;
    return t < 0.5 ? this : other;
  }
}

extension NookPaletteX on BuildContext {
  NookPalette get nookPalette {
    final theme = Theme.of(this);
    return theme.extension<NookPalette>() ??
        (theme.brightness == Brightness.dark
            ? NookPalette.dark
            : NookPalette.light);
  }
}

class NookTheme {
  static ThemeData buildDarkTheme() =>
      _build(brightness: Brightness.dark, palette: NookPalette.dark);

  static ThemeData buildLightTheme() =>
      _build(brightness: Brightness.light, palette: NookPalette.light);

  static ThemeData _build({
    required Brightness brightness,
    required NookPalette palette,
  }) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: palette.accentPrimary,
      brightness: brightness,
      surface: palette.surfaceCard,
      onSurface: palette.textPrimary,
      primary: palette.accentPrimary,
      onPrimary: palette.onAccentPrimary,
      secondary: palette.accentWarm,
      error: palette.danger,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.stageBgTop,
      extensions: <ThemeExtension<dynamic>>[palette],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: palette.textPrimary,
        systemOverlayStyle: brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: palette.surfaceCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.borderSubtle),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surfaceCard,
        titleTextStyle: TextStyle(
          color: palette.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(
          color: palette.textSecondary,
          fontSize: 14,
          height: 1.5,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: palette.borderSubtle),
        ),
      ),
      dividerTheme: DividerThemeData(color: palette.divider),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceElevated,
        labelStyle: TextStyle(color: palette.textSecondary, fontSize: 13.5),
        floatingLabelStyle: TextStyle(
          color: palette.accentPrimary,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: TextStyle(color: palette.textMuted, fontSize: 13.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.accentPrimary, width: 1.6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: brightness == Brightness.dark
            ? palette.surfaceElevated
            : const Color(0xFF1F242D),
        contentTextStyle: const TextStyle(
          color: Color(0xFFF6F8FA),
          fontSize: 13.5,
        ),
        actionTextColor: const Color(0xFF4CE3CE),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      chipTheme: ChipThemeData(
        checkmarkColor: palette.onAccentPrimary,
        labelStyle: TextStyle(
          color: palette.textPrimary,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: TextStyle(
          color: palette.onAccentPrimary,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
        selectedColor: palette.accentPrimary,
        backgroundColor: palette.surfaceElevated,
        side: BorderSide(color: palette.borderSubtle),
      ),
    );
  }
}
