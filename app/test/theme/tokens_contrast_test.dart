import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/theme/app_theme.dart';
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

    test('$name: snack bar text and action reach 4.5:1 (D2)', () {
      final bar = buildTheme(t).snackBarTheme;
      final bg = bar.backgroundColor!;
      for (final fg in [bar.contentTextStyle!.color!, bar.actionTextColor!]) {
        expect(
          contrastRatio(fg, bg),
          greaterThanOrEqualTo(minTextContrast),
          reason: '$name: ${_hex(fg)} on ${_hex(bg)}',
        );
      }
    });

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
  group('Material widgets use the strong accent for text and controls', () {
    for (final MapEntry(key: id, value: t) in themeTokens.entries) {
      test(id.name, () {
        final theme = buildTheme(t);
        Color fg(ButtonStyle? s) => s!.foregroundColor!.resolve({})!;
        for (final bg in [t.surface, t.bg]) {
          expect(
            contrastRatio(fg(theme.textButtonTheme.style), bg),
            greaterThanOrEqualTo(4.5),
            reason: 'TextButton text',
          );
          expect(
            contrastRatio(fg(theme.outlinedButtonTheme.style), bg),
            greaterThanOrEqualTo(4.5),
            reason: 'OutlinedButton text',
          );
          // Selected radio: a control, WCAG 1.4.11 asks for 3:1.
          expect(
            contrastRatio(
              theme.radioTheme.fillColor!.resolve({WidgetState.selected})!,
              bg,
            ),
            greaterThanOrEqualTo(3),
            reason: 'selected radio',
          );
        }
      });
    }
  });
}

String _hex(Color c) =>
    '#${c.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
