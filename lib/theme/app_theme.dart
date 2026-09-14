import 'package:flutter/material.dart';

/// Colour system for the app.
///
/// The reference design is a near-black canvas with soft grey "pill" chips and
/// vivid glassy car photography doing all the visual work. Accent red is used
/// sparingly — only on the selected chip.
class AppColors {
  const AppColors._();

  /// Page background — slightly lifted from pure black so cards read as
  /// separate surfaces rather than floating in a void.
  static const Color background = Color(0xFF0B0B0D);

  /// Chip / secondary surface.
  static const Color chip = Color(0xFF1C1C20);

  /// Chip surface when pressed.
  static const Color chipPressed = Color(0xFF2A2A30);

  /// Selected chip background (deep wine red from the reference).
  static const Color accent = Color(0xFF6E1B24);

  /// Selected chip border — a brighter red edge for definition.
  static const Color accentBorder = Color(0xFFB33A45);

  /// Card surface behind car imagery.
  static const Color card = Color(0xFF17171A);

  /// Primary text.
  static const Color text = Color(0xFFFFFFFF);

  /// Secondary / metadata text.
  static const Color textMuted = Color(0xFF9A9AA2);

  /// Faint text (captions, footnotes).
  static const Color textFaint = Color(0xFF6C6C75);

  /// Hairline separators.
  static const Color divider = Color(0xFF232329);
}

/// Typography scale, all Vazirmatn so Persian renders correctly.
///
/// Vazirmatn is designed for Persian, so no fallback is needed for the
/// Persian glyphs. Latin model names inside the same string also render from
/// it, which keeps the mixed-script text visually consistent.
class AppText {
  const AppText._();

  static const String family = 'Vazirmatn';

  /// Screen title, e.g. "همه خودروها".
  static const TextStyle h1 = TextStyle(
    fontFamily: family,
    fontSize: 30,
    fontWeight: FontWeight.w800,
    color: AppColors.text,
    height: 1.25,
  );

  /// Section heading.
  static const TextStyle h2 = TextStyle(
    fontFamily: family,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
    height: 1.3,
  );

  /// Car name shown on cards.
  static const TextStyle cardTitle = TextStyle(
    fontFamily: family,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
    height: 1.35,
  );

  /// Chip label.
  static const TextStyle chip = TextStyle(
    fontFamily: family,
    fontSize: 13.5,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  /// Body copy in the detail view.
  static const TextStyle body = TextStyle(
    fontFamily: family,
    fontSize: 14.5,
    fontWeight: FontWeight.w400,
    color: Color(0xFFCFCFD6),
    height: 1.9,
  );

  /// Small meta label.
  static const TextStyle meta = TextStyle(
    fontFamily: family,
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
    height: 1.4,
  );

  /// Tiny uppercase-ish label.
  static const TextStyle label = TextStyle(
    fontFamily: family,
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
    color: AppColors.textFaint,
    height: 1.3,
  );
}

ThemeData buildAppTheme() {
  final base = ThemeData.dark(useMaterial3: true);

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: base.colorScheme.copyWith(
      surface: AppColors.background,
      primary: AppColors.accentBorder,
    ),
    textTheme: base.textTheme.apply(
      fontFamily: AppText.family,
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    ),
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
  );
}
