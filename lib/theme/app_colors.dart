import 'package:flutter/material.dart';

/// Colors of the "dark neon" style (LOT2, 4 bis), dark and light.
/// Read with `AppColors.of(context)`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color background;
  /// Fields, chips.
  final Color surface;
  final Color card;
  final Color line;
  final Color lineFaint;
  final Color text;
  final Color textMuted;
  /// Video descriptions.
  final Color textDescription;
  final Color accent;
  final Color onAccent;
  final Color success;
  final Color successBackground;
  /// The "Saved" button.
  final Color successButton;
  final Color error;
  final Color errorBackground;
  final Color youtube;
  final Color tiktok;

  const AppColors({
    required this.background,
    required this.surface,
    required this.card,
    required this.line,
    required this.lineFaint,
    required this.text,
    required this.textMuted,
    required this.textDescription,
    required this.accent,
    required this.onAccent,
    required this.success,
    required this.successBackground,
    required this.successButton,
    required this.error,
    required this.errorBackground,
    required this.youtube,
    required this.tiktok,
  });

  static const dark = AppColors(
    background: Color(0xFF070B10),
    surface: Color(0xFF0E151D),
    card: Color(0xFF0C131A),
    line: Color(0xFF243444),
    lineFaint: Color(0xFF1A2633),
    text: Color(0xFFE6F1F7),
    textMuted: Color(0xFF8FA3B3),
    textDescription: Color(0xFFB4C4D0),
    accent: Color(0xFF4FD6FF),
    onAccent: Color(0xFF041016),
    success: Color(0xFF5BE4A8),
    successBackground: Color(0xFF102018),
    successButton: Color(0xFF1F8F5A),
    error: Color(0xFFFF8A80),
    errorBackground: Color(0xFF22100F),
    youtube: Color(0xFFFF9A9A),
    tiktok: Color(0xFF7EE8E0),
  );

  static const light = AppColors(
    background: Color(0xFFEEF3F7),
    surface: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    line: Color(0xFFCFDBE4),
    lineFaint: Color(0xFFDDE6ED),
    text: Color(0xFF0B1720),
    textMuted: Color(0xFF4D6475),
    textDescription: Color(0xFF34495A),
    accent: Color(0xFF0A86B8),
    onAccent: Color(0xFFFFFFFF),
    success: Color(0xFF138A55),
    successBackground: Color(0xFFE2F4EA),
    successButton: Color(0xFF138A55),
    error: Color(0xFFC0392B),
    errorBackground: Color(0xFFFBE7E5),
    youtube: Color(0xFFD64545),
    tiktok: Color(0xFF138F87),
  );

  static AppColors of(BuildContext context) => Theme.of(context).extension<AppColors>()!;

  /// The same colors with another accent (taken from the header image).
  AppColors withAccent(Color accent) => copyWith(
        accent: accent,
        onAccent: ThemeData.estimateBrightnessForColor(accent) == Brightness.dark ? Colors.white : const Color(0xFF041016),
      );

  /// The same colors with the backgrounds, cards, lines and secondary texts
  /// in the hue of [color] (the header image): same lightness and saturation,
  /// only the hue changes. The main text, the accent and the status colors stay.
  AppColors tintedWith(Color color) {
    final hue = HSLColor.fromColor(color).hue;
    Color t(Color c) => HSLColor.fromColor(c).withHue(hue).toColor();
    return AppColors(
      background: t(background),
      surface: t(surface),
      card: t(card),
      line: t(line),
      lineFaint: t(lineFaint),
      text: text,
      textMuted: t(textMuted),
      textDescription: t(textDescription),
      accent: accent,
      onAccent: onAccent,
      success: success,
      successBackground: successBackground,
      successButton: successButton,
      error: error,
      errorBackground: errorBackground,
      youtube: youtube,
      tiktok: tiktok,
    );
  }

  /// Soft light around what is active (focused field, ready button, chosen chip).
  List<BoxShadow> glow([Color? color]) => [
        BoxShadow(color: (color ?? accent).withValues(alpha: 0.35), blurRadius: 20),
      ];

  @override
  AppColors copyWith({Color? accent, Color? onAccent}) => AppColors(
        background: background,
        surface: surface,
        card: card,
        line: line,
        lineFaint: lineFaint,
        text: text,
        textMuted: textMuted,
        textDescription: textDescription,
        accent: accent ?? this.accent,
        onAccent: onAccent ?? this.onAccent,
        success: success,
        successBackground: successBackground,
        successButton: successButton,
        error: error,
        errorBackground: errorBackground,
        youtube: youtube,
        tiktok: tiktok,
      );

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      background: l(background, other.background),
      surface: l(surface, other.surface),
      card: l(card, other.card),
      line: l(line, other.line),
      lineFaint: l(lineFaint, other.lineFaint),
      text: l(text, other.text),
      textMuted: l(textMuted, other.textMuted),
      textDescription: l(textDescription, other.textDescription),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      success: l(success, other.success),
      successBackground: l(successBackground, other.successBackground),
      successButton: l(successButton, other.successButton),
      error: l(error, other.error),
      errorBackground: l(errorBackground, other.errorBackground),
      youtube: l(youtube, other.youtube),
      tiktok: l(tiktok, other.tiktok),
    );
  }
}
