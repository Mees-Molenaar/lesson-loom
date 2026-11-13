import 'package:flutter/material.dart';

import 'loom_tokens.dart';

/// The Lesson Loom Material 3 theme ("Quiet Practice").
///
/// One seeded palette ("loom teal", seed [seed]) with the exact target color
/// roles, type scale, and component shapes from
/// `docs/design-system/tokens.json` applied centrally. [light] and [dark]
/// share the same identity; the system theme mode decides which is active.
abstract final class LoomTheme {
  /// The seed of the loom palette: a deep, calm teal.
  static const Color seed = Color(0xFF0F766E);

  /// The light theme.
  static ThemeData light() => build(Brightness.light);

  /// The dark theme.
  static ThemeData dark() => build(Brightness.dark);

  static ThemeData build(Brightness brightness) {
    final scheme = _colorScheme(brightness);
    final baseText = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
    ).textTheme;
    final textTheme = baseText.copyWith(
      headlineSmall: baseText.headlineSmall?.copyWith(
        fontSize: 24,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      ),
      titleLarge: baseText.titleLarge?.copyWith(
        fontSize: 22,
        height: 1.27,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
      ),
      titleMedium: baseText.titleMedium?.copyWith(
        fontSize: 16,
        height: 1.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.15,
      ),
      titleSmall: baseText.titleSmall?.copyWith(
        fontSize: 14,
        height: 1.43,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      ),
      bodyLarge: baseText.bodyLarge?.copyWith(
        fontSize: 16,
        height: 1.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.15,
      ),
      bodyMedium: baseText.bodyMedium?.copyWith(
        fontSize: 14,
        height: 1.43,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.25,
      ),
      bodySmall: baseText.bodySmall?.copyWith(
        fontSize: 12,
        height: 1.33,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.4,
      ),
      labelLarge: baseText.labelLarge?.copyWith(
        fontSize: 14,
        height: 1.43,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      ),
      labelMedium: baseText.labelMedium?.copyWith(
        fontSize: 12,
        height: 1.33,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
      ),
      labelSmall: baseText.labelSmall?.copyWith(
        fontSize: 11,
        height: 1.45,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
      ),
    );

    final pill = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Loom.radiusPill),
    );
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Loom.radiusLarge),
      side: BorderSide(color: scheme.outlineVariant),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      textTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarThemeData(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: Loom.cardGap),
        color: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: cardShape,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.secondaryContainer,
        height: Loom.navigationBarMinHeight,
        labelTextStyle: WidgetStatePropertyAll(textTheme.labelMedium),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Loom.radiusDialog),
        ),
        constraints: const BoxConstraints(maxWidth: Loom.dialogMaxWidth),
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
        contentTextStyle: textTheme.bodyLarge?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: _fieldBorder(scheme.outline),
        enabledBorder: _fieldBorder(scheme.outline),
        focusedBorder: _fieldBorder(scheme.primary, width: 2),
        errorBorder: _fieldBorder(scheme.error),
        focusedErrorBorder: _fieldBorder(scheme.error, width: 2),
        labelStyle: textTheme.labelLarge?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        hintStyle: textTheme.bodyLarge?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: pill,
          minimumSize: const Size(64, Loom.minimumTapTarget),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: textTheme.labelLarge,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: pill,
          minimumSize: const Size(64, Loom.minimumTapTarget),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: textTheme.labelLarge,
          side: BorderSide(color: scheme.outline),
          foregroundColor: scheme.primary,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: pill,
          minimumSize: const Size(Loom.minimumTapTarget, Loom.minimumTapTarget),
          textStyle: textTheme.labelLarge,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Loom.radiusMedium),
        ),
        contentTextStyle: textTheme.bodyMedium,
      ),
      chipTheme: ChipThemeData(
        shape: pill,
        side: BorderSide(color: scheme.outlineVariant),
        backgroundColor: scheme.surfaceContainerLow,
        labelStyle: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
        padding: const EdgeInsets.symmetric(
          horizontal: Loom.space8,
          vertical: Loom.space4,
        ),
        showCheckmark: false,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Loom.radiusMedium),
        ),
        textStyle: textTheme.bodyLarge?.copyWith(color: scheme.onSurface),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStatePropertyAll(scheme.primary),
        checkColor: WidgetStatePropertyAll(scheme.onPrimary),
        side: BorderSide(color: scheme.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        titleTextStyle: textTheme.titleSmall?.copyWith(color: scheme.onSurface),
        subtitleTextStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.primaryContainer.withValues(alpha: 0.4),
        circularTrackColor: scheme.primaryContainer.withValues(alpha: 0.4),
      ),
    );
  }

  /// An outlined-input border using the shared field radius in every state.
  static OutlineInputBorder _fieldBorder(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderSide: BorderSide(color: color, width: width),
        borderRadius: BorderRadius.circular(Loom.radiusMedium),
      );

  /// The seeded [ColorScheme] with every target role from
  /// `tokens.json` overridden, so the palette is exact in both modes.
  static ColorScheme _colorScheme(Brightness brightness) {
    final seeded = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    if (brightness == Brightness.light) {
      return seeded.copyWith(
        surface: const Color(0xFFF8F7F2),
        surfaceContainerLowest: const Color(0xFFFFFDF8),
        surfaceContainerLow: const Color(0xFFF1F1E8),
        surfaceContainer: const Color(0xFFEDEFE5),
        surfaceContainerHigh: const Color(0xFFE9ECE3),
        surfaceContainerHighest: const Color(0xFFE7ECE1),
        onSurface: const Color(0xFF202C29),
        onSurfaceVariant: const Color(0xFF53635D),
        primary: const Color(0xFF0F766E),
        onPrimary: const Color(0xFFFFFFFF),
        primaryContainer: const Color(0xFFD9EDE6),
        onPrimaryContainer: const Color(0xFF153F38),
        secondary: const Color(0xFF626B48),
        onSecondary: const Color(0xFFFFFFFF),
        secondaryContainer: const Color(0xFFE8ECD9),
        onSecondaryContainer: const Color(0xFF343D25),
        tertiary: const Color(0xFF855C38),
        onTertiary: const Color(0xFFFFFFFF),
        tertiaryContainer: const Color(0xFFF5E6D4),
        onTertiaryContainer: const Color(0xFF51361F),
        outline: const Color(0xFF748079),
        outlineVariant: const Color(0xFFD7DED4),
        error: const Color(0xFFA63832),
        onError: const Color(0xFFFFFFFF),
        errorContainer: const Color(0xFFFBE5E0),
        onErrorContainer: const Color(0xFF6C241F),
        inverseSurface: const Color(0xFF293832),
        onInverseSurface: const Color(0xFFF1F4ED),
        inversePrimary: const Color(0xFF8CD5C3),
      );
    }
    return seeded.copyWith(
      surface: const Color(0xFF131C19),
      surfaceContainerLowest: const Color(0xFF101814),
      surfaceContainerLow: const Color(0xFF1E2B25),
      surfaceContainer: const Color(0xFF243129),
      surfaceContainerHigh: const Color(0xFF29372F),
      surfaceContainerHighest: const Color(0xFF334339),
      onSurface: const Color(0xFFE5EBE3),
      onSurfaceVariant: const Color(0xFFB6C4BA),
      primary: const Color(0xFF8CD5C3),
      onPrimary: const Color(0xFF00382F),
      primaryContainer: const Color(0xFF245046),
      onPrimaryContainer: const Color(0xFFB5EBDD),
      secondary: const Color(0xFFC4CDA6),
      onSecondary: const Color(0xFF2D361D),
      secondaryContainer: const Color(0xFF414A30),
      onSecondaryContainer: const Color(0xFFE2E9CC),
      tertiary: const Color(0xFFE6BD98),
      onTertiary: const Color(0xFF452B15),
      tertiaryContainer: const Color(0xFF5D4027),
      onTertiaryContainer: const Color(0xFFFFDCBD),
      outline: const Color(0xFF8B9C90),
      outlineVariant: const Color(0xFF3D5044),
      error: const Color(0xFFFFB4A9),
      onError: const Color(0xFF5F1411),
      errorContainer: const Color(0xFF76302A),
      onErrorContainer: const Color(0xFFFFDAD3),
      inverseSurface: const Color(0xFFE5EBE3),
      onInverseSurface: const Color(0xFF202C29),
      inversePrimary: const Color(0xFF0F766E),
    );
  }
}
