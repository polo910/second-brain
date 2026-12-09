import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/main.dart';
import 'package:second_brain/theme/app_theme.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/soft_tile.dart';
import 'package:second_brain/tiles/soft_tile_painter.dart';

class _Probe extends StatelessWidget {
  const _Probe();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: AppColors.of(context).bg, key: const Key('probe'));
  }
}

Color _probeColor(WidgetTester tester) =>
    tester.widget<ColoredBox>(find.byKey(const Key('probe'))).color;

Future<ProviderContainer> _pumpApp(WidgetTester tester) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const SecondBrainApp(home: _Probe()),
    ),
  );
  return container;
}

void main() {
  final powder = themeTokens[AppThemeId.powder]!;
  final dark = themeTokens[AppThemeId.dark]!;
  final cool = themeTokens[AppThemeId.cool]!;

  testWidgets('default theme is Powder', (tester) async {
    await _pumpApp(tester);
    expect(_probeColor(tester), powder.bg);
  });

  testWidgets('switching theme cross-fades colors over ~400 ms', (
    tester,
  ) async {
    final container = await _pumpApp(tester);

    container
        .read(themeChoiceProvider.notifier)
        .select(const FixedTheme(AppThemeId.cool));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final mid = _probeColor(tester);
    expect(mid, isNot(powder.bg));
    expect(mid, isNot(cool.bg));

    await tester.pump(const Duration(milliseconds: 250));
    expect(_probeColor(tester), cool.bg);
  });

  testWidgets('painted tiles cross-fade with the theme too (33.1)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SecondBrainApp(home: DashboardScreen()),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    SoftTilePainter gymPainter() => tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.ancestor(
              of: find.text('Siłownia'),
              matching: find.byType(SoftTile),
            ),
            matching: find.byType(CustomPaint),
          ),
        )
        .map((p) => p.painter)
        .whereType<SoftTilePainter>()
        .single;
    Color title() => tester
        .renderObject<RenderParagraph>(find.text('Siłownia'))
        .text
        .style!
        .color!;

    expect(gymPainter().tint, powder.tint(TileTint.sky));
    container
        .read(themeChoiceProvider.notifier)
        .select(const FixedTheme(AppThemeId.cool));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final mid = gymPainter().tint;
    expect(mid, isNot(powder.tint(TileTint.sky)));
    expect(mid, isNot(cool.tint(TileTint.sky)));
    expect(title(), isNot(powder.text));
    expect(title(), isNot(cool.text));

    await tester.pump(const Duration(milliseconds: 250));
    expect(gymPainter().tint, cool.tint(TileTint.sky));
    expect(title(), cool.text);
  });

  testWidgets('follow system picks Powder in light and Dark in dark mode', (
    tester,
  ) async {
    final container = await _pumpApp(tester);
    container.read(themeChoiceProvider.notifier).select(const FollowSystem());
    await tester.pumpAndSettle();
    expect(_probeColor(tester), powder.bg);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpAndSettle();
    expect(_probeColor(tester), dark.bg);
  });

  testWidgets('a fixed theme ignores system dark mode', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await _pumpApp(tester);
    await tester.pumpAndSettle();
    expect(_probeColor(tester), powder.bg);
  });
}
