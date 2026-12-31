import 'package:material_ui/material_ui.dart';

/// Palette for the AMOLED, wine and graphite look.
class AppColors {
  static const Color voidBlack = Color(0xFF000000);
  static const Color ink = Color(0xFF07070A);
  static const Color surface = Color(0xFF0F0F14);
  static const Color surfaceHigh = Color(0xFF17171E);
  static const Color surfaceTop = Color(0xFF202029);
  static const Color outline = Color(0xFF2B2B36);
  static const Color wine = Color(0xFFD42A5C);
  static const Color wineBright = Color(0xFFFF5C8A);
  static const Color wineDeep = Color(0xFF7A1434);
  static const Color rose = Color(0xFFFFB3C8);
  static const Color text = Color(0xFFF5F1F3);
  static const Color muted = Color(0xFF918E9B);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.wine,
    brightness: Brightness.dark,
  ).copyWith(
    primary: AppColors.wine,
    onPrimary: Colors.white,
    primaryContainer: AppColors.wineDeep,
    onPrimaryContainer: AppColors.rose,
    secondary: AppColors.wineBright,
    onSecondary: AppColors.ink,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    onSurfaceVariant: AppColors.muted,
    outline: AppColors.outline,
    outlineVariant: AppColors.outline,
    surfaceContainerLowest: AppColors.voidBlack,
    surfaceContainerLow: AppColors.ink,
    surfaceContainer: AppColors.surface,
    surfaceContainerHigh: AppColors.surfaceHigh,
    surfaceContainerHighest: AppColors.surfaceTop,
    error: Color(0xFFFF6B6B),
    onError: AppColors.ink,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.ink,
    fontFamily: 'SpaceGrotesk',
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'SpaceGrotesk',
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surfaceTop,
      contentTextStyle: const TextStyle(
        fontFamily: 'SpaceGrotesk',
        color: AppColors.text,
        fontSize: 13,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dividerColor: AppColors.outline,
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.surfaceTop,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: const TextStyle(
        fontFamily: 'SpaceGrotesk',
        fontSize: 12,
        color: AppColors.text,
      ),
    ),
  );
}
