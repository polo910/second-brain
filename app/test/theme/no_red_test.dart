import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/theme/app_theme.dart';
import 'package:second_brain/theme/tokens.dart';

import '../helpers/pump_app.dart';

/// Spec 6: red never appears in the UI; errors use `gentle`.
/// "Red": a vivid color with a hue within 15° of pure red.
bool isRed(Color c) {
  final hsl = HSLColor.fromColor(c);
  final nearRed = hsl.hue <= 15 || hsl.hue >= 345;
  return c.a > 0 &&
      nearRed &&
      hsl.saturation > 0.5 &&
      hsl.lightness > 0.2 &&
      hsl.lightness < 0.7;
}

void main() {
  test('the check recognizes Material red and lets the tokens pass', () {
    expect(isRed(Colors.red), isTrue);
    expect(isRed(const Color(0xFFB3261E)), isTrue); // Material 3 error
    expect(isRed(themeTokens[AppThemeId.powder]!.gentle), isFalse);
  });

  for (final MapEntry(key: id, value: t) in themeTokens.entries) {
    test('${id.name}: no red in the color scheme', () {
      final s = buildTheme(t).colorScheme;
      final colors = <String, Color>{
        'primary': s.primary,
        'secondary': s.secondary,
        'tertiary': s.tertiary,
        'error': s.error,
        'onError': s.onError,
        'errorContainer': s.errorContainer,
        'onErrorContainer': s.onErrorContainer,
        'surface': s.surface,
        'onSurface': s.onSurface,
        'outline': s.outline,
        'inversePrimary': s.inversePrimary,
      };
      for (final MapEntry(key: name, value: c) in colors.entries) {
        expect(isRed(c), isFalse, reason: '$name $c');
      }
      expect(s.error, t.gentle);
    });

    testWidgets('${id.name}: a text field error is not red', (tester) async {
      await pumpThemed(
        tester,
        const Scaffold(
          body: TextField(decoration: InputDecoration(errorText: 'Za długie')),
        ),
        theme: id,
      );
      final text = tester.widget<Text>(find.text('Za długie'));
      final style = DefaultTextStyle.of(tester.element(find.text('Za długie')))
          .style
          .merge(text.style);
      final color =
          tester
              .renderObject<RenderParagraph>(find.text('Za długie'))
              .text
              .style
              ?.color ??
          style.color!;
      expect(isRed(color), isFalse, reason: '$color');
      // Readable: `gentle` is only for fills and borders.
      expect(contrastRatio(color, t.surface), greaterThanOrEqualTo(4.5));
    });
  }
}
