import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/settings/motion.dart';
import 'package:second_brain/features/settings/settings_screen.dart';
import 'package:second_brain/main.dart';
import 'package:second_brain/theme/app_theme.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/soft_tile.dart';
import 'package:second_brain/tiles/soft_tile_painter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

Tile tile({TileAttention attention = TileAttention.calm}) => Tile(
  id: 't',
  userId: 'u',
  key: 'k',
  title: 'Test',
  icon: 'sparkle',
  tint: TileTint.mint,
  size: TileSize.small,
  position: 0,
  attention: attention,
);

Future<void> pumpTile(WidgetTester tester, SoftTile child) => pumpThemed(
  tester,
  Scaffold(
    body: Center(child: SizedBox(width: 178, height: 160, child: child)),
  ),
);

double scaleOf(WidgetTester tester) =>
    tester.state<SoftTileState>(find.byType(SoftTile)).scale;

Future<void> pumpDashboard(
  WidgetTester tester, {
  bool systemReduce = false,
  bool appReduce = false,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (systemReduce) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  await pumpThemed(
    tester,
    const DashboardScreen(),
    overrides: [
      clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
      if (appReduce) reduceMotionSettingProvider.overrideWith(_ReduceOn.new),
    ],
  );
}

void main() {
  group('SoftTile with reduce motion', () {
    testWidgets('press does not scale', (tester) async {
      var pressed = false;
      await pumpTile(
        tester,
        SoftTile(
          tile: tile(),
          size: TileSize.small,
          reduceMotion: true,
          onPress: (_) => pressed = true,
        ),
      );
      final g = await tester.startGesture(
        tester.getCenter(find.byType(SoftTile)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(scaleOf(tester), 1);
      expect(pressed, isTrue, reason: 'callbacks still work');
      await g.up();
    });

    testWidgets('appear is a short fade, no scaling', (tester) async {
      await pumpTile(
        tester,
        SoftTile(
          tile: tile(),
          size: TileSize.small,
          appear: true,
          reduceMotion: true,
        ),
      );
      expect(find.byType(Opacity), findsOneWidget);
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 0);
      await tester.pump(const Duration(milliseconds: 100));
      expect(scaleOf(tester), 1);
      expect(
        tester.widget<Opacity>(find.byType(Opacity)).opacity,
        inExclusiveRange(0, 1),
      );
      await tester.pump(fadeDuration);
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
    });

    testWidgets('nudge and urgent do not animate', (tester) async {
      for (final a in [TileAttention.nudge, TileAttention.urgent]) {
        await pumpTile(
          tester,
          SoftTile(
            key: ValueKey(a),
            tile: tile(attention: a),
            size: TileSize.small,
            reduceMotion: true,
          ),
        );
        await tester.pump(const Duration(milliseconds: 1250));
        expect(scaleOf(tester), 1);
        final painter = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((c) => c.painter)
            .whereType<SoftTilePainter>()
            .single;
        expect(painter.breath, isNull);
        expect(
          find.byKey(const Key('attention-dot')),
          findsOneWidget,
          reason: 'attention is still shown without motion',
        );
      }
    });
  });

  group('dashboard', () {
    for (final (name, system, app) in [
      ('system setting', true, false),
      ('app setting', false, true),
    ]) {
      testWidgets('$name turns off tile physics', (tester) async {
        await pumpDashboard(tester, systemReduce: system, appReduce: app);
        final state = tester.state<DashboardScreenState>(
          find.byType(DashboardScreen),
        );
        expect(state.reduceMotion, isTrue);
        final g = await tester.startGesture(
          tester.getCenter(find.text('Siłownia')),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(state.simulator.activeIds, isEmpty);
        expect(state.simulator.isTicking, isFalse);
        await g.up();
        state.bumpBetween('sample-gym', 'sample-fridge');
        expect(state.simulator.activeIds, isEmpty);
      });

      testWidgets('$name: dragging works without lift or wobble', (
        tester,
      ) async {
        await pumpDashboard(tester, systemReduce: system, appReduce: app);
        final state = tester.state<DashboardScreenState>(
          find.byType(DashboardScreen),
        );
        // Dragging still works, but without lifting, wobble or bodies.
        final drag = await tester.startGesture(
          tester.getCenter(find.text('Siłownia')),
        );
        await tester.pump(dragDelay + const Duration(milliseconds: 50));
        expect(state.draggingId, 'sample-gym');
        await drag.moveBy(const Offset(0, -60));
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          tester
              .widget<AnimatedScale>(find.byKey(const Key('lift-sample-gym')))
              .scale,
          1,
        );
        expect(state.simulator.activeIds, isEmpty);
        expect(state.simulator.isTicking, isFalse);
        await drag.up();
        await tester.pump(const Duration(milliseconds: 500));
      });
    }

    testWidgets('physics on by default', (tester) async {
      await pumpDashboard(tester);
      final state = tester.state<DashboardScreenState>(
        find.byType(DashboardScreen),
      );
      expect(state.reduceMotion, isFalse);
    });
  });

  group('reduce motion turned on mid-animation (32.3)', () {
    testWidgets('100% hop and bubbles stop at once', (tester) async {
      await pumpTile(tester, SoftTile(tile: tile(), size: TileSize.small));
      await pumpTile(
        tester,
        SoftTile(tile: tile(), size: TileSize.small, complete: true),
      );
      await tester.pump(celebrateDuration * 0.3);
      expect(scaleOf(tester), greaterThan(1.03));
      await pumpTile(
        tester,
        SoftTile(
          tile: tile(),
          size: TileSize.small,
          complete: true,
          reduceMotion: true,
        ),
      );
      final state = tester.state<SoftTileState>(find.byType(SoftTile));
      expect(state.celebration.isAnimating, isFalse);
      expect(scaleOf(tester), 1);
      expect(find.byKey(const Key('bubbles')), findsNothing);
      // Nothing runs longer than a short fade (the hop alone is 900 ms).
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('swelling tiles go back to plain shapes at once', (
      tester,
    ) async {
      await pumpDashboard(tester);
      final state = tester.state<DashboardScreenState>(
        find.byType(DashboardScreen),
      );
      state.activateAround('sample-gym')['sample-gym']!.displaceAll(3);
      await tester.pump(const Duration(milliseconds: 16));
      expect(state.simulator.activeIds, isNotEmpty);
      ProviderScope.containerOf(tester.element(find.byType(DashboardScreen)))
          .read(reduceMotionSettingProvider.notifier)
          .set(true);
      await tester.pump();
      expect(state.simulator.activeIds, isEmpty);
      expect(state.simulator.isTicking, isFalse);
    });
  });

  testWidgets('settings: theme choice and reduce motion switch', (
    tester,
  ) async {
    await pumpDashboard(tester);
    await tester.tap(find.byTooltip('Ustawienia'));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byType(SettingsScreen), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SettingsScreen)),
    );

    await tester.tap(find.text('Ciemny'));
    await tester.pump();
    expect(
      container.read(themeChoiceProvider),
      const FixedTheme(AppThemeId.dark),
    );

    await tester.tap(find.text('Według systemu'));
    await tester.pump();
    expect(container.read(themeChoiceProvider), const FollowSystem());

    await tester.tap(find.text('Ogranicz ruch'));
    await tester.pump();
    expect(container.read(reduceMotionSettingProvider), isTrue);
  });

  testWidgets('app switch turns animations off for every widget', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    Widget probe() => SecondBrainApp(
      home: Builder(
        builder: (context) =>
            Text('${MediaQuery.disableAnimationsOf(context)}'),
      ),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: probe()),
    );
    // The lock setting is read first (main.dart has it ready).
    await tester.pump();
    expect(find.text('false'), findsOneWidget);
    container.read(reduceMotionSettingProvider.notifier).set(true);
    await tester.pump();
    expect(find.text('true'), findsOneWidget);
  });
}

class _ReduceOn extends ReduceMotionSetting {
  @override
  bool build() => true;
}
