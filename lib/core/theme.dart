import 'package:material_ui/material_ui.dart';

/// Graphite with a cool tint, one brass accent, and hairlines instead of glow.
class AppColors {
  const AppColors._();

  static const Color bg = Color(0xFF0A0C0E);
  static const Color surface = Color(0xFF111519);
  static const Color surfaceAlt = Color(0xFF171C21);
  static const Color line = Color(0xFF232A31);
  static const Color accent = Color(0xFFB99C6B);
  static const Color mint = Color(0xFF6FAF92);
  static const Color cyan = accent;
  static const Color violet = Color(0xFF8E8E96);
  static const Color amber = Color(0xFFC79A5B);
  static const Color danger = Color(0xFFC96F6C);
  static const Color text = Color(0xFFE7ECF1);
  static const Color muted = Color(0xFF8B98A5);
  static const Color faint = Color(0xFF5B6672);

  static const LinearGradient sendGradient = LinearGradient(
    colors: [surfaceAlt, surface],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient receiveGradient = LinearGradient(
    colors: [surfaceAlt, surface],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.text,
    onPrimary: AppColors.bg,
    secondary: AppColors.accent,
    onSecondary: Color(0xFF1A1408),
    tertiary: AppColors.mint,
    error: AppColors.danger,
    onError: Color(0xFF1A0808),
    surface: AppColors.bg,
    onSurface: AppColors.text,
    surfaceContainerHighest: AppColors.surfaceAlt,
    outline: AppColors.line,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
  );

  return base.copyWith(
    textTheme: base.textTheme
        .apply(bodyColor: AppColors.text, displayColor: AppColors.text)
        .copyWith(
          headlineSmall: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.2,
            color: AppColors.text,
          ),
          titleMedium: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.text,
          ),
          bodyMedium: const TextStyle(fontSize: 13, height: 1.5, color: AppColors.text),
          bodySmall: const TextStyle(fontSize: 12, height: 1.5, color: AppColors.muted),
          labelLarge: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    dividerColor: AppColors.line,
    iconTheme: const IconThemeData(color: AppColors.muted, size: 18),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFFE7ECF1),
        foregroundColor: const Color(0xFF0A0C0E),
        minimumSize: const Size(0, 48),
        textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        minimumSize: const Size(0, 48),
        side: const BorderSide(color: AppColors.line),
        textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.text,
        textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF0C0F12),
      indicatorColor: AppColors.surfaceAlt,
      surfaceTintColor: Colors.transparent,
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: states.contains(WidgetState.selected) ? AppColors.text : AppColors.faint,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 18,
          color: states.contains(WidgetState.selected) ? AppColors.text : AppColors.faint,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: const TextStyle(color: AppColors.faint),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.accent),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surfaceAlt,
      contentTextStyle: const TextStyle(color: AppColors.text, fontSize: 13),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.accent,
      linearTrackColor: AppColors.surfaceAlt,
    ),
  );
}

TextStyle monoStyle({
  double size = 28,
  Color color = AppColors.text,
  FontWeight weight = FontWeight.w500,
}) =>
    TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: 6,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
