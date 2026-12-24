import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/main.dart';
import 'package:second_brain/theme/app_theme.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/soft_tile.dart';
import 'package:second_brain/tiles/soft_tile_painter.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  // The lock setting is read first (main.dart has it ready).
  await tester.pump();
  return container;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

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
        child: const SecondBrainApp(),
      ),
    );
    // The lock setting is read first (main.dart has it ready).
    await tester.pump();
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

  testWidgets('light → Ciemny: tile shadow fades into the glow, no jump '
      'halfway (33.1)', (tester) async {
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
        child: const SecondBrainApp(),
      ),
    );
    // The lock setting is read first (main.dart has it ready).
    await tester.pump();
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
    // Glow = the one shadow without an offset; drop shadows have one.
    double glow() => gymPainter()
        .shadows()
        .where((s) => s.offset == Offset.zero)
        .fold(0.0, (a, s) => a + s.color.a);
    double drop() => gymPainter()
        .shadows()
        .where((s) => s.offset != Offset.zero)
        .fold(0.0, (a, s) => a + s.color.a);

    final lightDrop = drop();
    expect(glow(), 0);
    expect(lightDrop, greaterThan(0));
    container
        .read(themeChoiceProvider.notifier)
        .select(const FixedTheme(AppThemeId.dark));
    await tester.pump();
    var lastGlow = 0.0;
    var lastDrop = lightDrop;
    for (var i = 0; i < 9; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final g = glow();
      final d = drop();
      // Each 50 ms step changes the glow and shadow by a small amount only.
      expect((g - lastGlow).abs(), lessThan(0.08), reason: 'step $i glow');
      expect((d - lastDrop).abs(), lessThan(0.12), reason: 'step $i shadow');
      if (i == 3) {
        expect(g, greaterThan(0), reason: 'halfway: some glow');
        expect(d, greaterThan(0), reason: 'halfway: some shadow');
      }
      lastGlow = g;
      lastDrop = d;
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(drop(), 0);
    expect(glow(), closeTo(0.22, 0.01));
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
