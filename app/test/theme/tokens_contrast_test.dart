import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/theme/tokens.dart';

void main() {
  const minTextContrast = 4.5; // WCAG 2.2 AA, normal text

  group('contrastRatio', () {
    test('black on white is 21:1', () {
      expect(
        contrastRatio(const Color(0xFF000000), const Color(0xFFFFFFFF)),
        closeTo(21, 0.001),
      );
    });

    test('same color is 1:1', () {
      expect(
        contrastRatio(const Color(0xFF777777), const Color(0xFF777777)),
        closeTo(1, 0.001),
      );
    });
  });

  test('every theme defines all tile tints', () {
    expect(themeTokens.keys, unorderedEquals(AppThemeId.values));
    for (final tokens in themeTokens.values) {
      expect(tokens.tints.keys, unorderedEquals(TileTint.values));
    }
  });

  for (final entry in themeTokens.entries) {
    final name = entry.key.name;
    final t = entry.value;

    test('$name: text and textMuted reach 4.5:1 on every background', () {
      for (final fg in [t.text, t.textMuted]) {
        for (final bg in t.textBackgrounds) {
          final ratio = contrastRatio(fg, bg);
          expect(
            ratio,
            greaterThanOrEqualTo(minTextContrast),
            reason:
                '$name: ${_hex(fg)} on ${_hex(bg)} is '
                '${ratio.toStringAsFixed(2)}:1',
          );
        }
      }
    });

    test('$name: onAccent on accent reaches 4.5:1', () {
      expect(
        contrastRatio(t.onAccent, t.accent),
        greaterThanOrEqualTo(minTextContrast),
      );
    });
  }

  // Chips and the next-up box put a translucent surface over the tile tint
  // (blocks.dart): surface at 60% (light) / 12% (dark) for chips, 55% / 12%
  // for next-up. Text on them must still reach 4.5:1.
  for (final entry in themeTokens.entries) {
    final t = entry.value;
    test('${entry.key.name}: text on chip and next-up backgrounds', () {
      for (final alpha in t.isDark ? [0.12] : [0.6, 0.55]) {
        for (final tint in t.tints.values) {
          final bg = Color.alphaBlend(t.surface.withValues(alpha: alpha), tint);
          for (final fg in [t.text, t.textMuted]) {
            expect(
              contrastRatio(fg, bg),
              greaterThanOrEqualTo(minTextContrast),
              reason: '${_hex(fg)} on ${_hex(bg)}',
            );
          }
        }
      }
    });
  }
  // WCAG 1.4.11: tint swatches on the tile panel (surface) need an outline
  // with at least 3:1 against it, also for the neutral swatch.
  for (final entry in themeTokens.entries) {
    final t = entry.value;
    test('${entry.key.name}: tint swatch outlines reach 3:1 on the panel', () {
      for (final selected in [false, true]) {
        final outline = t.swatchOutline(selected: selected);
        expect(
          contrastRatio(outline, t.surface),
          greaterThanOrEqualTo(3),
          reason: '${_hex(outline)} on ${_hex(t.surface)}',
        );
      }
    });
  }
}

String _hex(Color c) =>
    '#${c.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
