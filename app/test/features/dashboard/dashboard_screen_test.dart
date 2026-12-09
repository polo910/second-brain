import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/dashboard/grid_layout.dart';
import 'package:second_brain/features/dashboard/sample_tiles.dart';
import 'package:second_brain/features/tile_detail/tile_detail_sheet.dart';
import 'package:second_brain/l10n/app_localizations_pl.dart';
import 'package:second_brain/tiles/soft_tile.dart';
import 'package:second_brain/tiles/tile_card.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  test('greeting depends on time of day', () {
    final l10n = AppLocalizationsPl();
    String at(int hour) => greetingFor(DateTime(2026, 11, 24, hour), l10n);
    expect(at(4), 'Dzień dobry');
    expect(at(11), 'Dzień dobry');
    expect(at(12), 'Cześć');
    expect(at(18), 'Dobry wieczór');
    expect(at(22), 'Spokojnej nocy');
    expect(at(2), 'Spokojnej nocy');
  });

  Future<void> pumpDashboard(
    WidgetTester tester, {
    List overrides = const [],
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
        ...overrides,
      ],
    );
  }

  testWidgets('shows greeting, quick-add field, tiles and chat button', (
    tester,
  ) async {
    await pumpDashboard(tester);
    expect(find.text('Dzień dobry'), findsOneWidget);
    expect(find.text('Wrzuć coś…'), findsOneWidget);
    expect(find.text('Rozmowa'), findsOneWidget);
    expect(find.byType(TileCard), findsWidgets);
  });

  testWidgets('last tile scrolls fully above the chat button', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    await pumpDashboard(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pump(const Duration(seconds: 1));
    final button = tester.getRect(find.byType(ChatButton));
    final lastBottom = tester
        .widgetList<TileCard>(find.byType(TileCard))
        .map((w) => tester.getRect(find.byWidget(w)).bottom)
        .reduce((a, b) => a > b ? a : b);
    expect(button.height, chatButtonHeight);
    // A visible gap, not just touching.
    expect(lastBottom, lessThanOrEqualTo(button.top - 16));
    expect(button.bottom, lessThanOrEqualTo(844 - 48));
  });

  testWidgets('greeting, field and button are visible with no tiles', (
    tester,
  ) async {
    await pumpDashboard(
      tester,
      overrides: [
        dashboardTilesProvider.overrideWith(() => DashboardTiles(const [])),
      ],
    );
    expect(find.text('Dzień dobry'), findsOneWidget);
    expect(find.text('Wrzuć coś…'), findsOneWidget);
    expect(find.text('Rozmowa'), findsOneWidget);
    expect(find.byType(TileCard), findsNothing);
  });

  testWidgets('checking one entry rebuilds that tile only (8.8)', (
    tester,
  ) async {
    await pumpDashboard(tester);
    await tester.pump(const Duration(milliseconds: 100));
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    final dashboardBuilds = state.buildCount;
    debugTileBuilds.clear();
    await tester.tap(find.text('Pranie'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(state.buildCount, dashboardBuilds, reason: 'dashboard not rebuilt');
    expect(debugTileBuilds.keys, ['sample-today']);
    // Every tile paints in its own layer.
    for (final card in tester.widgetList<TileCard>(find.byType(TileCard))) {
      expect(
        find.descendant(
          of: find.byWidget(card),
          matching: find.byType(RepaintBoundary),
        ),
        findsWidgets,
      );
    }
  });

  testWidgets('golden: dashboard', (tester) async {
    await pumpDashboard(tester);
    await expectLater(
      find.byType(DashboardScreen),
      matchesGoldenFile('goldens/dashboard_powder.png'),
    );
  });

  testWidgets('checking an entry updates the sample progress', (tester) async {
    await pumpDashboard(tester);
    expect(find.text('3 z 5'), findsOneWidget);
    await tester.tap(find.text('Pranie'));
    await tester.pump();
    expect(find.text('4 z 5'), findsOneWidget);
  });

  testWidgets('"Następne" hides once its entry is checked (D4)', (
    tester,
  ) async {
    await pumpDashboard(tester);
    expect(find.text('Następne: pranie, ~10 min'), findsOneWidget);
    await tester.tap(find.text('Pranie'));
    await tester.pump();
    expect(find.textContaining('Następne'), findsNothing);
    // Unchecking brings it back.
    await tester.tap(find.text('Pranie'));
    await tester.pump();
    expect(find.text('Następne: pranie, ~10 min'), findsOneWidget);
  });

  testWidgets('"Energia" is not shown twice in its tile (D5)', (tester) async {
    await pumpDashboard(tester);
    expect(find.text('Energia', skipOffstage: false), findsOneWidget);
  });

  testWidgets('medium metric tile shows its number when the chart does not '
      'fit (D6)', (tester) async {
    await pumpDashboard(
      tester,
      overrides: [
        dashboardTilesProvider.overrideWith(
          () => DashboardTiles([
            for (final t in sampleTiles)
              t.id == 'sample-gym' ? t.copyWith(size: TileSize.medium) : t,
          ]),
        ),
      ],
    );
    final gym = find.byWidgetPredicate(
      (w) => w is TileCard && w.tile.id == 'sample-gym',
    );
    expect(
      find
          .descendant(of: gym, matching: find.textContaining('kg'))
          .hitTestable(),
      findsWidgets,
    );
  });

  testWidgets('a removed tile shrinks and soaks away (11.4)', (tester) async {
    await pumpDashboard(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DashboardScreen)),
    );
    container
        .read(dashboardTilesProvider.notifier)
        .setTileState('sample-gym', TileState.archived);
    await tester.pump();
    final leaving = find.byKey(const ValueKey('leaving-sample-gym'));
    expect(leaving, findsOneWidget);
    await tester.pump(soakDuration * 0.5);
    final fade = tester.widget<Opacity>(
      find.descendant(of: leaving, matching: find.byType(Opacity)).first,
    );
    expect(fade.opacity, inExclusiveRange(0, 1));
    await tester.pump(soakDuration);
    expect(leaving, findsNothing);
    expect(
      find.byWidgetPredicate((w) => w is TileCard && w.tile.id == 'sample-gym'),
      findsNothing,
    );
  });

  testWidgets('undo while soaking brings the tile straight back', (
    tester,
  ) async {
    await pumpDashboard(tester);
    final notifier = ProviderScope.containerOf(
      tester.element(find.byType(DashboardScreen)),
    ).read(dashboardTilesProvider.notifier);
    notifier.setTileState('sample-gym', TileState.archived);
    await tester.pump(soakDuration * 0.3);
    notifier.setTileState('sample-gym', TileState.active);
    await tester.pump();
    expect(find.byKey(const ValueKey('leaving-sample-gym')), findsNothing);
    expect(find.byKey(const ValueKey('sample-gym')), findsOneWidget);
    await tester.pump(soakDuration);
    expect(find.byKey(const ValueKey('sample-gym')), findsOneWidget);
  });

  testWidgets('only the touched tile and its neighbors are simulated', (
    tester,
  ) async {
    await pumpDashboard(tester);
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    final bodies = state.activateAround('sample-gym');
    expect(
      bodies.keys,
      unorderedEquals(['sample-gym', 'sample-today', 'sample-energy']),
    );
    bodies['sample-gym']!.press(const Offset(40, 40));
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.simulator.isTicking, isTrue);
    bodies['sample-gym']!.release();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(seconds: 2));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.simulator.isTicking, isFalse);
    expect(state.simulator.activeIds, isEmpty);
  });

  testWidgets('pressing a tile simulates it and its neighbors', (tester) async {
    await pumpDashboard(tester);
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Siłownia')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(state.simulator.activeIds, contains('sample-gym'));
    expect(state.simulator.activeIds, isNot(contains('sample-bare-minimum')));
    await gesture.up();
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.simulator.activeIds, isEmpty);
  });

  double deformOf(DashboardScreenState state, String id) => state.simulator
      .handleFor(id)
      .body!
      .offsets
      .map((o) => o.distance)
      .reduce((a, b) => a > b ? a : b);

  testWidgets('holding keeps the dent until the finger lifts (2 s)', (
    tester,
  ) async {
    await pumpDashboard(tester);
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Siłownia')),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final early = deformOf(state, 'sample-gym');
    // Past the 400 ms long press (drag pick-up) and on to 2 s.
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 17));
    }
    final body = state.simulator.handleFor('sample-gym').body!;
    final held = deformOf(state, 'sample-gym');
    expect(held, greaterThan(0.8 * early));
    expect(held, greaterThan(0.7 * body.maxDeform * 0.10 / 0.13));
    expect(
      tester
          .state<SoftTileState>(
            find.ancestor(
              of: find.text('Siłownia'),
              matching: find.byType(SoftTile),
            ),
          )
          .pressed,
      isTrue,
    );
    await gesture.up();
    var t = 0.0;
    while (state.simulator.activeIds.contains('sample-gym') && t < 2) {
      await tester.pump(const Duration(milliseconds: 16));
      t += 0.016;
    }
    expect(t, lessThan(0.85), reason: 'rests soon after release');
  });

  testWidgets('the dent follows a finger sliding over the tile', (
    tester,
  ) async {
    await pumpDashboard(tester);
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    final tile = tester.getRect(
      find.ancestor(of: find.text('Siłownia'), matching: find.byType(SoftTile)),
    );
    int deepest() {
      final b = state.simulator.handleFor('sample-gym').body!;
      double inward(int i) =>
          -(b.offsets[i].dx * b.normals[i].dx +
              b.offsets[i].dy * b.normals[i].dy);
      return [for (var i = 0; i < b.count; i++) i]
          .reduce((x, y) => inward(x) >= inward(y) ? x : y);
    }

    final gesture = await tester.startGesture(
      tile.centerLeft + const Offset(30, 0),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final body = state.simulator.handleFor('sample-gym').body!;
    final before = body.rest[deepest()];
    // Sideways, so the list does not scroll.
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(28, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 500));
    final after = body.rest[deepest()];
    expect(before.dx, lessThan(tile.width / 2));
    expect(after.dx, greaterThan(tile.width / 2));
    await gesture.up();
  });

  testWidgets('scrolling the list ends the press', (tester) async {
    await pumpDashboard(tester);
    final soft = find.ancestor(
      of: find.text('Siłownia'),
      matching: find.byType(SoftTile),
    );
    final gesture = await tester.startGesture(tester.getCenter(soft));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.state<SoftTileState>(soft).pressed, isTrue);
    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.state<SoftTileState>(soft).pressed, isFalse);
    await gesture.up();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('bumpBetween dents both tiles', (tester) async {
    await pumpDashboard(tester);
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    state.bumpBetween('sample-today', 'sample-gym');
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    final rects = {for (final p in state.layout!.placements) p.tile.id: p.rect};
    final contact = Offset(
      rects['sample-today']!.center.dx,
      (rects['sample-today']!.bottom + rects['sample-gym']!.top) / 2,
    );
    for (final id in ['sample-today', 'sample-gym']) {
      final body = state.simulator.handleFor(id).body!;
      final local = contact - rects[id]!.topLeft;
      var nearest = 0;
      for (var i = 1; i < body.count; i++) {
        if ((body.rest[i] - local).distance <
            (body.rest[nearest] - local).distance) {
          nearest = i;
        }
      }
      final o = body.offsets[nearest], n = body.normals[nearest];
      expect(o.dx * n.dx + o.dy * n.dy, lessThan(0), reason: '$id dents in');
    }
  });

  List<String> order(WidgetTester tester) {
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DashboardScreen)),
    );
    return [
      for (final t in orderTiles(container.read(dashboardTilesProvider))) t.id,
    ];
  }

  testWidgets('long press lifts the tile; dropping puts it down', (
    tester,
  ) async {
    await pumpDashboard(tester);
    double lift() => tester
        .widget<AnimatedScale>(find.byKey(const Key('lift-sample-gym')))
        .scale;
    expect(lift(), 1);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Siłownia')),
    );
    await tester.pump(dragDelay - const Duration(milliseconds: 100));
    expect(lift(), 1, reason: 'not before the long press');
    await tester.pump(const Duration(milliseconds: 150));
    expect(lift(), greaterThan(1));
    // Follows the finger.
    final before = tester.getTopLeft(find.byKey(const ValueKey('sample-gym')));
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump(const Duration(milliseconds: 16));
    final after = tester.getTopLeft(find.byKey(const ValueKey('sample-gym')));
    expect(after.dy - before.dy, closeTo(30, 0.5));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    expect(lift(), 1);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('haptics when the tile is picked up and dropped', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          calls.add(call.arguments as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpDashboard(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Siłownia')),
    );
    await tester.pump(dragDelay + const Duration(milliseconds: 50));
    expect(calls, contains('HapticFeedbackType.selectionClick'));
    calls.clear();
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    expect(calls, contains('HapticFeedbackType.lightImpact'));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('dragged tile removed by a sync: no crash, drag ends', (
    tester,
  ) async {
    await pumpDashboard(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Siłownia')),
    );
    await tester.pump(dragDelay + const Duration(milliseconds: 50));
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    expect(state.draggingId, 'sample-gym');
    // Meanwhile the tile is archived (e.g. by the AI on another device).
    ProviderScope.containerOf(tester.element(find.byType(DashboardScreen)))
        .read(dashboardTilesProvider.notifier)
        .setTileState('sample-gym', TileState.archived);
    await tester.pump();
    expect(state.draggingId, isNull);
    expect(state.dragOrder, isNull);
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.takeException(), isNull);
    await gesture.up();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('long press and drag reorders tiles locally', (tester) async {
    await pumpDashboard(tester);
    expect(order(tester).take(2), ['sample-today', 'sample-gym']);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Siłownia')),
    );
    await tester.pump(dragDelay + const Duration(milliseconds: 50));
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    expect(state.draggingId, 'sample-gym');

    // Move up over "Na dziś".
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, -25));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.dragOrder!.first, 'sample-gym');
    await gesture.up();
    // Nudge pulses forever, so pump a fixed time instead of settling.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(order(tester).take(2), ['sample-gym', 'sample-today']);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DashboardScreen)),
    );
    final gym = container
        .read(dashboardTilesProvider)
        .firstWhere((t) => t.id == 'sample-gym');
    expect(gym.userPositioned, isTrue);
    expect(state.draggingId, isNull);
  });

  testWidgets('after a drag the tile shows fresh data and a tap opens its '
      'panel (29.4)', (tester) async {
    await pumpDashboard(tester);
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Na dziś')),
    );
    await tester.pump(dragDelay + const Duration(milliseconds: 50));
    expect(state.draggingId, 'sample-today');
    for (var i = 0; i < 14; i++) {
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.draggingId, isNull);
    expect(order(tester).first, isNot('sample-today'), reason: 'moved');

    // The dropped tile is the live one: checking an entry updates it.
    expect(find.text('3 z 5'), findsOneWidget);
    await tester.tap(find.text('Pranie'));
    await tester.pump();
    expect(find.text('4 z 5'), findsOneWidget);

    // A plain tap still opens the panel.
    await tester.tap(find.text('Na dziś'));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byType(TileDetailSheet), findsOneWidget);
  });

  testWidgets('dragging near the bottom edge scrolls the list (autoscroll)', (
    tester,
  ) async {
    await pumpDashboard(tester);
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    expect(state.scroll.position.maxScrollExtent, greaterThan(100));
    expect(state.scroll.offset, 0);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Siłownia')),
    );
    await tester.pump(dragDelay + const Duration(milliseconds: 50));
    expect(state.draggingId, 'sample-gym');

    // In the middle of the screen nothing scrolls.
    await gesture.moveTo(const Offset(200, 420));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.scroll.offset, 0);

    // Held at the bottom edge: the list scrolls and the tile stays under
    // the finger.
    final view = tester.view.physicalSize / tester.view.devicePixelRatio;
    await gesture.moveTo(Offset(200, view.height - 10));
    await tester.pump(const Duration(milliseconds: 16));
    final tileBefore = tester.getTopLeft(
      find.byKey(const ValueKey('sample-gym')),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final scrolled = state.scroll.offset;
    expect(scrolled, greaterThan(50));
    final tileAfter = tester.getTopLeft(
      find.byKey(const ValueKey('sample-gym')),
    );
    expect((tileAfter.dy - tileBefore.dy).abs(), lessThan(1));

    // Back to the middle: scrolling stops; dropping stops it for good.
    await gesture.moveTo(const Offset(200, 420));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final held = state.scroll.offset;
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.scroll.offset, held);
    await gesture.up();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.draggingId, isNull);
  });

  testWidgets('a short press does not start a drag', (tester) async {
    await pumpDashboard(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Siłownia')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pump();
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    expect(state.draggingId, isNull);
    expect(order(tester).take(2), ['sample-today', 'sample-gym']);
  });

  testWidgets('pinned tiles cannot be dragged', (tester) async {
    await pumpDashboard(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump();
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Bare minimum')),
    );
    await tester.pump(dragDelay + const Duration(milliseconds: 50));
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    expect(state.draggingId, isNull);
    await gesture.up();
  });
}
