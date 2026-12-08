import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/settings/motion.dart';
import 'package:second_brain/theme/tile_colors.dart';
import 'package:second_brain/theme/tokens.dart';

import '../helpers/pump_app.dart';

/// Spec 5.4: attention is shown by a dot, not by color or animation alone.
void main() {
  const minNonText = 3.0; // WCAG 1.4.11, graphical objects

  for (final MapEntry(key: id, value: t) in themeTokens.entries) {
    test('${id.name}: dot reaches 3:1 on every tile tint', () {
      for (final tint in TileTint.values) {
        final base = t.tint(tint);
        // The tile gradient (top 4% lighter) and the stronger urgent tint.
        final backgrounds = [
          base,
          shiftLightness(base, 0.04),
          shiftLightness(base, t.isDark ? 0.05 : -0.05),
        ];
        for (final bg in backgrounds) {
          expect(
            contrastRatio(t.accentStrong, bg),
            greaterThanOrEqualTo(minNonText),
            reason: '${id.name} ${tint.name} $bg',
          );
        }
      }
    });
  }

  testWidgets('dot stays with reduced motion (no pulse to rely on)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
        reduceMotionSettingProvider.overrideWith(_On.new),
      ],
    );
    await settle(tester, frames: 40);
    // Lodówka asks for attention in the demo data.
    expect(find.byKey(const Key('attention-dot')), findsOneWidget);
    final dot = tester.getSize(find.byKey(const Key('attention-dot')));
    expect(dot.width, greaterThanOrEqualTo(8));
  });
}

class _On extends ReduceMotionSetting {
  @override
  bool build() => true;
}
