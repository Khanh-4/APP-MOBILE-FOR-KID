import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Theme chung (người phụ trách: Trân). Hai biến thể theo bản mẫu:
/// [parent] cho phía phụ huynh, [child] cho các màn hình trên máy con.
/// Màn hình lấy màu, chữ từ `Theme.of(context)` hoặc [AppColors].
abstract final class AppTheme {
  static const fontFamily = 'BeVietnamPro';
  static const radiusCard = 24.0;
  static const radiusButton = 18.0;

  static ThemeData parent() => _build(
    primary: AppColors.primary,
    onPrimary: AppColors.surface,
    container: AppColors.primarySoft,
    onContainer: AppColors.primaryDeep,
    background: AppColors.background,
    text: AppColors.text,
    muted: AppColors.textMuted,
  );

  static ThemeData child() => _build(
    primary: AppColors.accent,
    onPrimary: AppColors.childText,
    container: AppColors.accentSoft,
    onContainer: AppColors.accentDeep,
    background: AppColors.childBackground,
    text: AppColors.childText,
    muted: AppColors.childTextMuted,
  );

  static ThemeData _build({
    required Color primary,
    required Color onPrimary,
    required Color container,
    required Color onContainer,
    required Color background,
    required Color text,
    required Color muted,
  }) {
    final scheme = ColorScheme.fromSeed(seedColor: primary).copyWith(
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: container,
      onPrimaryContainer: onContainer,
      surface: background,
      onSurface: text,
      onSurfaceVariant: muted,
      outline: AppColors.border,
      outlineVariant: AppColors.track,
      error: AppColors.danger,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: background,
    );
    final textTheme = base.textTheme
        .apply(bodyColor: text, displayColor: text)
        .copyWith(
          headlineMedium: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: text,
          ),
          titleLarge: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: text,
          ),
          titleMedium: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: text,
          ),
          bodyMedium: TextStyle(fontSize: 14, color: text),
          bodySmall: TextStyle(fontSize: 13, color: muted),
        )
        // copyWith thay hẳn các style trên, nên phải gắn lại font cho cả bộ.
        .apply(fontFamily: fontFamily);
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusButton),
    );
    const buttonText = TextStyle(
      fontFamily: fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: buttonShape,
          side: const BorderSide(color: AppColors.border),
          foregroundColor: text,
          textStyle: buttonText,
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
