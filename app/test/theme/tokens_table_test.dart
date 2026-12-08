import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/theme/tokens.dart';

/// The token table from spec 6, column order: Pudrowy, Chłodny, Ciepły,
/// Cute, Ciemny. A change of a token must change the spec table too.
final specTable = <String, (Color Function(ThemeTokens), List<int>)>{
  'bg': (
    (ThemeTokens t) => t.bg,
    [0xFFFBF7F4, 0xFFF4F7FA, 0xFFFAF4EC, 0xFFFFF5F8, 0xFF1E1B24],
  ),
  'surface': (
    (ThemeTokens t) => t.surface,
    [0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFBF5, 0xFFFFFFFF, 0xFF2A2631],
  ),
  'text': (
    (ThemeTokens t) => t.text,
    [0xFF4A4252, 0xFF3C4655, 0xFF4E3B2E, 0xFF5A3A4D, 0xFFEEE8F2],
  ),
  'textMuted': (
    (ThemeTokens t) => t.textMuted,
    [0xFF685F6F, 0xFF5B6674, 0xFF6C5B4C, 0xFF775768, 0xFFB8B1BF],
  ),
  'accent': (
    (ThemeTokens t) => t.accent,
    [0xFFB79CD9, 0xFF7FA7D1, 0xFFD98E5A, 0xFFE05FA2, 0xFFC4A8EC],
  ),
  'onAccent': (
    (ThemeTokens t) => t.onAccent,
    [0xFF1E1B24, 0xFF1E1B24, 0xFF1E1B24, 0xFF1E1B24, 0xFF1E1B24],
  ),
  'accentStrong': (
    (ThemeTokens t) => t.accentStrong,
    [0xFF7B49B9, 0xFF38689B, 0xFF8E4D21, 0xFFB2226D, 0xFFC4A8EC],
  ),
  'tint.blush': (
    (ThemeTokens t) => t.tint(TileTint.blush),
    [0xFFF6DCE0, 0xFFE3E9F0, 0xFFF5D9C6, 0xFFFFD9E6, 0xFF4A3540],
  ),
  'tint.lavender': (
    (ThemeTokens t) => t.tint(TileTint.lavender),
    [0xFFE6DDF5, 0xFFE2E5F3, 0xFFEBDCCB, 0xFFF5D6F0, 0xFF3E3652],
  ),
  'tint.sky': (
    (ThemeTokens t) => t.tint(TileTint.sky),
    [0xFFDCE9F7, 0xFFD8E8F6, 0xFFF0E2C8, 0xFFFBE0EE, 0xFF33405A],
  ),
  'tint.sand': (
    (ThemeTokens t) => t.tint(TileTint.sand),
    [0xFFF2E6D8, 0xFFE8ECEF, 0xFFEBD7BC, 0xFFFFE6E0, 0xFF4A4034],
  ),
  'tint.mint': (
    (ThemeTokens t) => t.tint(TileTint.mint),
    [0xFFDDEFE6, 0xFFDCEDEE, 0xFFE3E0C4, 0xFFF9D3E3, 0xFF2F4A40],
  ),
  'tint.cloud': (
    (ThemeTokens t) => t.tint(TileTint.cloud),
    [0xFFF1EFF3, 0xFFEEF1F4, 0xFFF3EADF, 0xFFFCEEF4, 0xFF34303B],
  ),
  'positive': (
    (ThemeTokens t) => t.positive,
    [0xFF9FCFB3, 0xFF8FC1C9, 0xFFB9B36E, 0xFFF29CC4, 0xFF7FB89A],
  ),
  'gentle': (
    (ThemeTokens t) => t.gentle,
    [0xFFF0C9A0, 0xFFC9D3DE, 0xFFE8A87C, 0xFFF7A8C8, 0xFFC89A6E],
  ),
};

void main() {
  const order = [
    AppThemeId.powder,
    AppThemeId.cool,
    AppThemeId.warm,
    AppThemeId.cute,
    AppThemeId.dark,
  ];

  test('the table covers every token', () {
    expect(specTable, hasLength(9 + TileTint.values.length));
  });

  for (final MapEntry(key: name, value: (read, values)) in specTable.entries) {
    test('$name equals the spec table in all 5 themes', () {
      for (final (i, id) in order.indexed) {
        expect(
          read(themeTokens[id]!).toARGB32(),
          values[i],
          reason: '${id.name}.$name',
        );
      }
    });
  }
}
