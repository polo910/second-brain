import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/theme/app_theme.dart';
import 'package:second_brain/theme/tokens.dart';

/// Spec 6: focus (keyboard, switch access) is marked with accentStrong,
/// which reaches 3:1 against the screen and panel backgrounds (WCAG 1.4.11).
void main() {
  for (final MapEntry(key: id, value: t) in themeTokens.entries) {
    test('${id.name}: focus color is accentStrong, 3:1 on bg and surface', () {
      final focus = buildTheme(t).focusColor;
      expect(focus.withValues(alpha: 1), t.accentStrong);
      expect(contrastRatio(t.accentStrong, t.bg), greaterThanOrEqualTo(3));
      expect(contrastRatio(t.accentStrong, t.surface), greaterThanOrEqualTo(3));
    });
  }
}
