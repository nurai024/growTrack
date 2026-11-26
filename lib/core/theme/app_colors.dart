import 'package:flutter/material.dart';

/// Brand palette. All widgets read colours from the [ThemeData] or from the
/// [GrowTrackColors] theme extension, never from literals in screen files.
abstract final class AppPalette {
  static const Color purple = Color(0xFF8B5CF6);
  static const Color purpleDeep = Color(0xFF6D3BE0);
  static const Color blue = Color(0xFF4D7CFE);
  static const Color cyan = Color(0xFF22D3EE);

  static const Color navy = Color(0xFF0B1020);
  static const Color charcoal = Color(0xFF121722);
  static const Color slate = Color(0xFF1B2233);

  static const Color lightBackground = Color(0xFFF6F5FB);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightOutline = Color(0xFFE2DFF0);

  static const Color success = Color(0xFF2ED573);
  static const Color warning = Color(0xFFFFB020);
  static const Color danger = Color(0xFFFF5C7A);

  static const Color moodHappy = Color(0xFF33D69F);
  static const Color moodNormal = Color(0xFF5B8DEF);
  static const Color moodSad = Color(0xFF8E9AAF);
  static const Color moodTired = Color(0xFFB39DFF);
  static const Color moodAngry = Color(0xFFFF6B6B);
}

/// Extra semantic colours that Material 3's [ColorScheme] does not model.
///
/// Exposed through [ThemeExtension] so both themes can supply their own values
/// and widgets can animate between them.
@immutable
class GrowTrackColors extends ThemeExtension<GrowTrackColors> {
  const GrowTrackColors({
    required this.accentGradient,
    required this.heroGradient,
    required this.glassFill,
    required this.glassBorder,
    required this.success,
    required this.warning,
    required this.danger,
    required this.moodColors,
    required this.chartGrid,
  });

  final List<Color> accentGradient;
  final List<Color> heroGradient;
  final Color glassFill;
  final Color glassBorder;
  final Color success;
  final Color warning;
  final Color danger;
  final Map<int, Color> moodColors;
  final Color chartGrid;

  static const dark = GrowTrackColors(
    accentGradient: [AppPalette.purple, AppPalette.blue],
    heroGradient: [Color(0xFF2B1B5A), Color(0xFF13203F), Color(0xFF10141F)],
    glassFill: Color(0x14FFFFFF),
    glassBorder: Color(0x22FFFFFF),
    success: AppPalette.success,
    warning: AppPalette.warning,
    danger: AppPalette.danger,
    moodColors: {
      0: AppPalette.moodHappy,
      1: AppPalette.moodNormal,
      2: AppPalette.moodSad,
      3: AppPalette.moodTired,
      4: AppPalette.moodAngry,
    },
    chartGrid: Color(0x1FFFFFFF),
  );

  static const light = GrowTrackColors(
    accentGradient: [AppPalette.purpleDeep, AppPalette.blue],
    heroGradient: [Color(0xFFEDE7FF), Color(0xFFE6EEFF), Color(0xFFF6F5FB)],
    glassFill: Color(0xB3FFFFFF),
    glassBorder: AppPalette.lightOutline,
    success: Color(0xFF17A55A),
    warning: Color(0xFFE08A00),
    danger: Color(0xFFE0335A),
    moodColors: {
      0: Color(0xFF17A55A),
      1: AppPalette.moodNormal,
      2: Color(0xFF6B7789),
      3: Color(0xFF7C5CFF),
      4: Color(0xFFE0335A),
    },
    chartGrid: Color(0x14000000),
  );

  @override
  GrowTrackColors copyWith({
    List<Color>? accentGradient,
    List<Color>? heroGradient,
    Color? glassFill,
    Color? glassBorder,
    Color? success,
    Color? warning,
    Color? danger,
    Map<int, Color>? moodColors,
    Color? chartGrid,
  }) {
    return GrowTrackColors(
      accentGradient: accentGradient ?? this.accentGradient,
      heroGradient: heroGradient ?? this.heroGradient,
      glassFill: glassFill ?? this.glassFill,
      glassBorder: glassBorder ?? this.glassBorder,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      moodColors: moodColors ?? this.moodColors,
      chartGrid: chartGrid ?? this.chartGrid,
    );
  }

  @override
  GrowTrackColors lerp(GrowTrackColors? other, double t) {
    if (other == null) return this;
    return GrowTrackColors(
      accentGradient:
          _lerpList(accentGradient, other.accentGradient, t),
      heroGradient: _lerpList(heroGradient, other.heroGradient, t),
      glassFill: Color.lerp(glassFill, other.glassFill, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      moodColors: {
        for (final key in moodColors.keys)
          key: Color.lerp(moodColors[key], other.moodColors[key], t)!,
      },
      chartGrid: Color.lerp(chartGrid, other.chartGrid, t)!,
    );
  }

  static List<Color> _lerpList(List<Color> a, List<Color> b, double t) {
    return List<Color>.generate(
      a.length,
      (index) => Color.lerp(a[index], b[index], t)!,
    );
  }
}

/// Convenience accessor: `context.gtColors.accentGradient`.
extension GrowTrackThemeX on BuildContext {
  GrowTrackColors get gtColors =>
      Theme.of(this).extension<GrowTrackColors>() ?? GrowTrackColors.dark;
}
