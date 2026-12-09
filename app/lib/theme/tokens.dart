import 'dart:math' as math;
import 'dart:ui' show Color;

/// The five app themes (spec section 6). Powder is the default.
enum AppThemeId { powder, cool, warm, cute, dark }

/// Tile tints from the tile contract (spec 4.2). Same names in every theme.
enum TileTint { blush, lavender, sky, sand, mint, cloud }

/// Color tokens of one theme. Every theme defines the same tokens.
class ThemeTokens {
  const ThemeTokens({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.text,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.accentStrong,
    required this.tints,
    required this.positive,
    required this.gentle,
    double? darkness,
  }) : darkness = darkness ?? (isDark ? 1.0 : 0.0);

  final bool isDark;

  /// 0 for light themes, 1 for Ciemny; in between only while the theme
  /// changes, so tile shadows fade into the dark glow instead of switching
  /// halfway through the transition.
  final double darkness;

  /// Screen background.
  final Color bg;

  /// Panels, chat.
  final Color surface;
  final Color text;
  final Color textMuted;

  /// Button fills and active elements.
  final Color accent;

  /// Text and icons on [accent].
  final Color onAccent;

  /// Accent used as text, thin icon or focus outline.
  final Color accentStrong;
  final Map<TileTint, Color> tints;

  /// Fill for completed things (never a background under text).
  final Color positive;

  /// Fill used instead of warnings (never a background under text).
  final Color gentle;

  Color tint(TileTint t) => tints[t]!;

  /// Outline of a tint swatch on the tile panel (surface): textMuted keeps
  /// at least 3:1 with the surface (WCAG 1.4.11), so even the neutral
  /// swatch stands out; the chosen one uses the strong accent.
  Color swatchOutline({required bool selected}) =>
      selected ? accentStrong : textMuted;

  /// Backgrounds that text may sit on: bg, surface and every tile tint.
  List<Color> get textBackgrounds => [bg, surface, ...tints.values];
}

/// Theme → token → color. Add a new theme with one entry here.
const Map<AppThemeId, ThemeTokens> themeTokens = {
  AppThemeId.powder: ThemeTokens(
    isDark: false,
    bg: Color(0xFFFBF7F4),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF4A4252),
    textMuted: Color(0xFF685F6F),
    accent: Color(0xFFB79CD9),
    onAccent: Color(0xFF1E1B24),
    accentStrong: Color(0xFF7B49B9),
    tints: {
      TileTint.blush: Color(0xFFF6DCE0),
      TileTint.lavender: Color(0xFFE6DDF5),
      TileTint.sky: Color(0xFFDCE9F7),
      TileTint.sand: Color(0xFFF2E6D8),
      TileTint.mint: Color(0xFFDDEFE6),
      TileTint.cloud: Color(0xFFF1EFF3),
    },
    positive: Color(0xFF9FCFB3),
    gentle: Color(0xFFF0C9A0),
  ),
  AppThemeId.cool: ThemeTokens(
    isDark: false,
    bg: Color(0xFFF4F7FA),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF3C4655),
    textMuted: Color(0xFF5B6674),
    accent: Color(0xFF7FA7D1),
    onAccent: Color(0xFF1E1B24),
    accentStrong: Color(0xFF38689B),
    tints: {
      TileTint.blush: Color(0xFFE3E9F0),
      TileTint.lavender: Color(0xFFE2E5F3),
      TileTint.sky: Color(0xFFD8E8F6),
      TileTint.sand: Color(0xFFE8ECEF),
      TileTint.mint: Color(0xFFDCEDEE),
      TileTint.cloud: Color(0xFFEEF1F4),
    },
    positive: Color(0xFF8FC1C9),
    gentle: Color(0xFFC9D3DE),
  ),
  AppThemeId.warm: ThemeTokens(
    isDark: false,
    bg: Color(0xFFFAF4EC),
    surface: Color(0xFFFFFBF5),
    text: Color(0xFF4E3B2E),
    textMuted: Color(0xFF6C5B4C),
    accent: Color(0xFFD98E5A),
    onAccent: Color(0xFF1E1B24),
    accentStrong: Color(0xFF8E4D21),
    tints: {
      TileTint.blush: Color(0xFFF5D9C6),
      TileTint.lavender: Color(0xFFEBDCCB),
      TileTint.sky: Color(0xFFF0E2C8),
      TileTint.sand: Color(0xFFEBD7BC),
      TileTint.mint: Color(0xFFE3E0C4),
      TileTint.cloud: Color(0xFFF3EADF),
    },
    positive: Color(0xFFB9B36E),
    gentle: Color(0xFFE8A87C),
  ),
  AppThemeId.cute: ThemeTokens(
    isDark: false,
    bg: Color(0xFFFFF5F8),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF5A3A4D),
    textMuted: Color(0xFF775768),
    accent: Color(0xFFE05FA2),
    onAccent: Color(0xFF1E1B24),
    accentStrong: Color(0xFFB2226D),
    tints: {
      TileTint.blush: Color(0xFFFFD9E6),
      TileTint.lavender: Color(0xFFF5D6F0),
      TileTint.sky: Color(0xFFFBE0EE),
      TileTint.sand: Color(0xFFFFE6E0),
      TileTint.mint: Color(0xFFF9D3E3),
      TileTint.cloud: Color(0xFFFCEEF4),
    },
    positive: Color(0xFFF29CC4),
    gentle: Color(0xFFF7A8C8),
  ),
  AppThemeId.dark: ThemeTokens(
    isDark: true,
    bg: Color(0xFF1E1B24),
    surface: Color(0xFF2A2631),
    text: Color(0xFFEEE8F2),
    textMuted: Color(0xFFB8B1BF),
    accent: Color(0xFFC4A8EC),
    onAccent: Color(0xFF1E1B24),
    accentStrong: Color(0xFFC4A8EC),
    tints: {
      TileTint.blush: Color(0xFF4A3540),
      TileTint.lavender: Color(0xFF3E3652),
      TileTint.sky: Color(0xFF33405A),
      TileTint.sand: Color(0xFF4A4034),
      TileTint.mint: Color(0xFF2F4A40),
      TileTint.cloud: Color(0xFF34303B),
    },
    positive: Color(0xFF7FB89A),
    gentle: Color(0xFFC89A6E),
  ),
};

/// WCAG 2.x relative luminance.
double relativeLuminance(Color c) {
  double channel(double v) =>
      v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

/// WCAG 2.x contrast ratio between two opaque colors (1..21).
double contrastRatio(Color a, Color b) {
  final la = relativeLuminance(a);
  final lb = relativeLuminance(b);
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
