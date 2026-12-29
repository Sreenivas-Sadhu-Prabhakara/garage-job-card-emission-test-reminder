import 'package:flutter/material.dart';

import '../domain/reminder.dart';

/// The look of the app, built for a garage counter: a phone held in a greasy
/// hand, bright light, a customer waiting. Large type, large tap targets,
/// strong contrast, no decoration that costs legibility.
class AppTheme {
  AppTheme._();

  /// The one brand colour.
  static const Color accent = Color(0xFFC2410C);

  static const double tapTarget = 56;

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    );
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);

    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: base.textTheme.copyWith(
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w700,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 16),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 15),
        labelLarge: base.textTheme.labelLarge?.copyWith(fontSize: 16),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(tapTarget),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(tapTarget),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide.none,
        ),
        labelStyle: TextStyle(fontSize: 15, color: scheme.onSurfaceVariant),
      ),
      listTileTheme: const ListTileThemeData(
        minVerticalPadding: 12,
        horizontalTitleGap: 12,
      ),
      dividerTheme: const DividerThemeData(space: 1, thickness: 1),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        margin: EdgeInsets.zero,
      ),
    );
  }

  /// The colour that marks a due status. Lightened in the dark theme so small
  /// coloured text keeps its contrast.
  static Color statusColor(DueStatus status, ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    switch (status) {
      case DueStatus.overdue:
        return dark ? const Color(0xFFFF8A80) : const Color(0xFFB42318);
      case DueStatus.dueSoon:
        return dark ? const Color(0xFFF0A35A) : const Color(0xFFB45309);
      case DueStatus.ok:
        return dark ? const Color(0xFF7BDCA0) : const Color(0xFF15803D);
      case DueStatus.unknown:
        return scheme.onSurfaceVariant;
    }
  }

  static String statusLabel(DueStatus status) => switch (status) {
    DueStatus.overdue => 'Overdue',
    DueStatus.dueSoon => 'Due soon',
    DueStatus.ok => 'OK',
    DueStatus.unknown => 'Date not entered',
  };
}
