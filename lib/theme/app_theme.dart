import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  static const Color background = Color(0xFF0B0F1A);
  static const Color panel = Color(0xCC121A2E);
  static const Color panelStroke = Color(0x66FFFFFF);
  static const Color accent = Color(0xFF00E5FF);
  static const Color accentSecondary = Color(0xFFFF3DFF);
  static const Color textPrimary = Colors.white;
  static const Color textMuted = Color(0xB3FFFFFF);

  static ThemeData buildTheme() {
    final ThemeData base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: background,
      colorScheme: base.colorScheme.copyWith(
        primary: accent,
        secondary: accentSecondary,
        surface: panel,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: textPrimary,
        displayColor: textPrimary,
        fontFamily: 'Roboto',
      ),
      iconTheme: const IconThemeData(color: textPrimary),
    );
  }
}

class NeonShadow {
  NeonShadow._();

  static List<BoxShadow> glow(Color color, {double blur = 24, double spread = 1}) {
    return <BoxShadow>[
      BoxShadow(
        color: color.withValues(alpha: 0.55),
        blurRadius: blur,
        spreadRadius: spread,
      ),
      BoxShadow(
        color: color.withValues(alpha: 0.25),
        blurRadius: blur * 2,
        spreadRadius: spread,
      ),
    ];
  }
}
