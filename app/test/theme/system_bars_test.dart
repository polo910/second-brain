import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/main.dart';
import 'package:second_brain/theme/app_theme.dart';
import 'package:second_brain/theme/tokens.dart';

void main() {
  // WCAG 1.4.11 non-text contrast for the bar icons.
  for (final entry in themeTokens.entries) {
    test('${entry.key.name}: bar icons contrast with the background', () {
      final t = entry.value;
      final style = systemBarsStyle(t);
      for (final brightness in [
        style.statusBarIconBrightness!,
        style.systemNavigationBarIconBrightness!,
      ]) {
        final ratio = contrastRatio(systemBarIconColor(brightness), t.bg);
        expect(ratio, greaterThanOrEqualTo(3), reason: entry.key.name);
      }
      expect(style.statusBarColor, const Color(0x00000000));
      expect(style.systemNavigationBarColor, const Color(0x00000000));
    });
  }

  testWidgets('app annotates bars with the current theme style', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SecondBrainApp(home: SizedBox()),
      ),
    );
    SystemUiOverlayStyle current() => tester
        .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
        )
        .value;

    expect(current().statusBarIconBrightness, Brightness.dark);
    container
        .read(themeChoiceProvider.notifier)
        .select(const FixedTheme(AppThemeId.dark));
    await tester.pumpAndSettle();
    expect(current().statusBarIconBrightness, Brightness.light);
  });
}
