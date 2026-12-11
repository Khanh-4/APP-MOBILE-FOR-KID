import 'package:flutter/material.dart';

/// Theme chung của app (người phụ trách: Trân). Màn hình nào cũng lấy màu,
/// chữ từ `Theme.of(context)`, không tự đặt màu cứng.
abstract final class AppTheme {
  static const _seed = Color(0xFF4F7CFF);

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      cardTheme: const CardThemeData(margin: EdgeInsets.zero),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: scheme.surface,
      ),
    );
  }
}
