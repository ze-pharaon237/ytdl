import 'package:flutter/material.dart';
import 'package:yt_downloader/theme/app_colors.dart';

/// Fonts of the app (assets/fonts, declared in pubspec.yaml). They are
/// variable fonts: the weight is given as a font variation too.
class AppFonts {
  static const title = 'SpaceGrotesk';
  static const body = 'Inter';
  static const mono = 'JetBrainsMono';
}

/// Corner radii of LOT2 (4 bis).
class AppRadius {
  static const field = 14.0;
  static const card = 18.0;
  static const chip = 12.0;
  static const sheet = 24.0;
}

/// Text styles that the Material text theme has no slot for.
class AppText {
  static TextStyle font(String family, double size, FontWeight weight, Color color, {double? height}) => TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: weight,
        fontVariations: [FontVariation.weight(weight.value.toDouble())],
        color: color,
        height: height,
      );

  /// Upper-case spaced label ("VIDEO LINK").
  static TextStyle label(BuildContext context) =>
      font(AppFonts.body, 12, FontWeight.w700, AppColors.of(context).textMuted).copyWith(letterSpacing: 1.2);

  /// Fixed-width figures: a percentage does not jump while it changes.
  static TextStyle mono(BuildContext context, {double size = 13, Color? color, FontWeight weight = FontWeight.w500}) =>
      font(AppFonts.mono, size, weight, color ?? AppColors.of(context).text);

  static TextStyle muted(BuildContext context, {double size = 13}) =>
      font(AppFonts.body, size, FontWeight.w400, AppColors.of(context).textMuted);
}

class AppTheme {
  static ThemeData build(AppColors c, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.onAccent,
      secondary: c.tiktok,
      onSecondary: c.onAccent,
      error: c.error,
      onError: c.background,
      surface: c.background,
      onSurface: c.text,
      onSurfaceVariant: c.textMuted,
      surfaceContainerLowest: c.background,
      surfaceContainerLow: c.card,
      surfaceContainer: c.surface,
      surfaceContainerHigh: c.surface,
      surfaceContainerHighest: c.surface,
      outline: c.line,
      outlineVariant: c.lineFaint,
    );

    TextStyle f(String family, double size, FontWeight w, [Color? color]) =>
        AppText.font(family, size, w, color ?? c.text);

    final textTheme = TextTheme(
      headlineMedium: f(AppFonts.title, 28, FontWeight.w600),
      headlineSmall: f(AppFonts.title, 22, FontWeight.w600),
      titleLarge: f(AppFonts.title, 18, FontWeight.w600),
      titleMedium: f(AppFonts.body, 15, FontWeight.w600),
      titleSmall: f(AppFonts.body, 14, FontWeight.w600),
      bodyLarge: f(AppFonts.body, 15, FontWeight.w400),
      bodyMedium: f(AppFonts.body, 14, FontWeight.w400),
      bodySmall: f(AppFonts.body, 12, FontWeight.w400, c.textMuted),
      labelLarge: f(AppFonts.body, 14, FontWeight.w600),
      labelMedium: f(AppFonts.body, 12, FontWeight.w600),
      labelSmall: f(AppFonts.body, 11, FontWeight.w600, c.textMuted),
    );

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.field),
      borderSide: BorderSide(color: c.line),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      fontFamily: AppFonts.body,
      textTheme: textTheme,
      extensions: [c],
      dividerTheme: DividerThemeData(color: c.lineFaint, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: c.text),
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: textTheme.titleLarge,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        hintStyle: TextStyle(color: c.textMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: fieldBorder.copyWith(borderSide: BorderSide(color: c.accent, width: 1.4)),
        errorBorder: fieldBorder.copyWith(borderSide: BorderSide(color: c.error)),
        focusedErrorBorder: fieldBorder.copyWith(borderSide: BorderSide(color: c.error, width: 1.4)),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.accent,
        selectionColor: c.accent.withValues(alpha: 0.3),
        selectionHandleColor: c.accent,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.onAccent,
          minimumSize: const Size(0, 48),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.field)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.text,
          side: BorderSide(color: c.line),
          minimumSize: const Size(0, 44),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.field)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accent,
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.chip)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.accent.withValues(alpha: 0.16),
        side: BorderSide(color: c.line),
        labelStyle: textTheme.labelMedium,
        showCheckmark: false,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.chip)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          visualDensity: VisualDensity.compact,
          textStyle: WidgetStatePropertyAll(textTheme.labelMedium),
          side: WidgetStatePropertyAll(BorderSide(color: c.line)),
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? c.accent.withValues(alpha: 0.16) : c.surface),
          foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? c.accent : c.textMuted),
          shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.chip))),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? c.onAccent : c.textMuted),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? c.accent : c.surface),
        trackOutlineColor: WidgetStatePropertyAll(c.line),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.accent,
        linearTrackColor: c.lineFaint,
        circularTrackColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: c.line,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        ),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
        titleTextStyle: textTheme.titleLarge,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.card,
        contentTextStyle: textTheme.bodyMedium,
        actionTextColor: c.accent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          side: BorderSide(color: c.line),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.textMuted,
        textColor: c.text,
        subtitleTextStyle: textTheme.bodySmall,
      ),
      popupMenuTheme: PopupMenuThemeData(color: c.card, surfaceTintColor: Colors.transparent),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.accent : null),
        checkColor: WidgetStatePropertyAll(c.onAccent),
      ),
    );
  }
}
