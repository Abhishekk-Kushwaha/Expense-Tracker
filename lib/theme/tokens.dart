import 'package:flutter/material.dart';

/// App name shown in the header. Change it to your brand.
const kAppName = 'penny';

/// ---------------------------------------------------------------------------
/// COLORS — every color in the app comes from here, in light and dark.
/// Read them anywhere with `context.c.ink`, `context.c.surface`, ...
/// ---------------------------------------------------------------------------
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface,
    required this.surfaceMuted,
    required this.ink,
    required this.inkInverse,
    required this.muted,
    required this.faint,
    required this.hairline,
    required this.accent,
    required this.income,
    required this.expense,
    required this.heroA,
    required this.heroB,
    required this.heroC,
    required this.heroD,
    required this.chart,
  });

  final Color bg; // page background (warm off-white)
  final Color surface; // cards
  final Color surfaceMuted; // pills, inputs, secondary buttons
  final Color ink; // primary text, primary buttons
  final Color inkInverse; // text on ink
  final Color muted; // secondary text
  final Color faint; // tertiary text, empty bars
  final Color hairline; // dividers, borders
  final Color accent; // brand dot
  final Color income;
  final Color expense;
  // Soft "aurora" gradient used by hero cards.
  final Color heroA, heroB, heroC, heroD;
  final Color chart; // net-worth area

  static const light = AppColors(
    bg: Color(0xFFF3F2F0),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFEDECEA),
    ink: Color(0xFF111111),
    inkInverse: Color(0xFFFFFFFF),
    muted: Color(0xFF6F6F6F),
    faint: Color(0xFFB9B8B5),
    hairline: Color(0xFFE6E4E1),
    accent: Color(0xFFF0612E),
    income: Color(0xFF1E9A57),
    expense: Color(0xFFE8552B),
    heroA: Color(0xFFDCD3F7), // lavender
    heroB: Color(0xFFF3EEF8), // milk
    heroC: Color(0xFFF4D9EC), // pink
    heroD: Color(0xFFFBD9C2), // peach
    chart: Color(0xFF7A2E10),
  );

  static const dark = AppColors(
    bg: Color(0xFF0D0D0E),
    surface: Color(0xFF18181A),
    surfaceMuted: Color(0xFF242427),
    ink: Color(0xFFF5F5F4),
    inkInverse: Color(0xFF111111),
    muted: Color(0xFF9C9C9F),
    faint: Color(0xFF4A4A4E),
    hairline: Color(0xFF2A2A2D),
    accent: Color(0xFFFF7444),
    income: Color(0xFF3FCB7E),
    expense: Color(0xFFFF7A50),
    heroA: Color(0xFF2B2346),
    heroB: Color(0xFF1C1A24),
    heroC: Color(0xFF3A2236),
    heroD: Color(0xFF41281C),
    chart: Color(0xFFE0743F),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      surfaceMuted: l(surfaceMuted, other.surfaceMuted),
      ink: l(ink, other.ink),
      inkInverse: l(inkInverse, other.inkInverse),
      muted: l(muted, other.muted),
      faint: l(faint, other.faint),
      hairline: l(hairline, other.hairline),
      accent: l(accent, other.accent),
      income: l(income, other.income),
      expense: l(expense, other.expense),
      heroA: l(heroA, other.heroA),
      heroB: l(heroB, other.heroB),
      heroC: l(heroC, other.heroC),
      heroD: l(heroD, other.heroD),
      chart: l(chart, other.chart),
    );
  }
}

extension AppColorsX on BuildContext {
  AppColors get c => Theme.of(this).extension<AppColors>()!;
}

/// ---------------------------------------------------------------------------
/// SHAPE + SPACING
/// ---------------------------------------------------------------------------
class R {
  static const card = 28.0;
  static const tile = 20.0;
  static const pill = 999.0;
}

class Gap {
  static const page = 20.0; // horizontal page padding
  static const card = 22.0; // inner card padding
  static const between = 14.0; // space between cards
}

/// ---------------------------------------------------------------------------
/// MOTION — one set of durations and curves = an app that feels coherent.
/// ---------------------------------------------------------------------------
class Motion {
  static const fast = Duration(milliseconds: 160);
  static const med = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 650);

  /// Material 3 "emphasized" curve: quick start, long soft landing.
  static const emphasized = Cubic(0.2, 0.0, 0.0, 1.0);
  static const out = Curves.easeOutCubic;
}

/// ---------------------------------------------------------------------------
/// TYPE — Inter for UI, Inter Tight for big numbers (bundled in assets/fonts).
/// ---------------------------------------------------------------------------
class T {
  static TextStyle _s(String family, double size, FontWeight w, Color color,
          {double spacing = 0, double? height, bool tabular = false}) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: w,
        // Variable fonts need the weight axis set explicitly.
        fontVariations: [FontVariation.weight(w.value.toDouble())],
        letterSpacing: spacing,
        height: height,
        color: color,
        fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
      );

  static TextStyle display(Color color, {double size = 64}) =>
      _s('InterTight', size, FontWeight.w700, color,
          spacing: -size * 0.045, height: 1.0, tabular: true);

  static TextStyle number(Color color,
          {double size = 20, FontWeight weight = FontWeight.w700}) =>
      _s('InterTight', size, weight, color, spacing: -0.4, tabular: true);

  static TextStyle title(Color color, {double size = 18}) =>
      _s('Inter', size, FontWeight.w600, color, spacing: -0.3);

  static TextStyle body(Color color,
          {double size = 15, FontWeight weight = FontWeight.w500}) =>
      _s('Inter', size, weight, color, spacing: -0.1, height: 1.35);

  static TextStyle label(Color color, {double size = 13}) =>
      _s('Inter', size, FontWeight.w500, color);
}

extension TextStyleWeight on TextStyle {
  /// Change weight on a variable font (sets fontWeight + the wght axis).
  TextStyle w(FontWeight weight) => copyWith(
        fontWeight: weight,
        fontVariations: [FontVariation.weight(weight.value.toDouble())],
      );
}
