// Performance guards (stage 29): build counters while the dashboard scrolls,
// a tile panel opens, a tile is pressed or dragged, a row is ticked, the
// energy slider is dragged.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/dashboard/grid_layout.dart';
import 'package:second_brain/features/dashboard/sample_tiles.dart';
import 'package:second_brain/data/tile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:second_brain/features/tile_detail/tile_detail_sheet.dart';
import 'package:second_brain/tiles/blocks.dart' show DropCheckbox;

import '../../helpers/app_fonts.dart';
import '../../helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<DashboardScreenState> pumpDashboard(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
      ],
    );
    await tester.pump(const Duration(seconds: 2));
    return tester.state<DashboardScreenState>(find.byType(DashboardScreen));
  }

  testWidgets('scrolling the dashboard rebuilds neither it nor the tiles', (
    tester,
  ) async {
    final state = await pumpDashboard(tester);
    final list = find.byType(ListView);
    final builds = state.buildCount;
    debugTileBuilds.clear();
    for (var i = 0; i < 6; i++) {
      await tester.drag(list, const Offset(0, -150));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(state.scroll.offset, greaterThan(300), reason: 'list scrolled');
    for (var i = 0; i < 6; i++) {
      await tester.drag(list, const Offset(0, 150));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(state.scroll.offset, 0);
    expect(state.buildCount, builds, reason: 'dashboard not rebuilt');
    expect(debugTileBuilds, isEmpty, reason: 'tiles not rebuilt');
  });

  testWidgets(
    'opening and closing a tile panel rebuilds neither dashboard nor tiles',
    (tester) async {
      final state = await pumpDashboard(tester);
      final builds = state.buildCount;
      debugTileBuilds.clear();
      unawaited(
        openTileDetail(
          tester.element(find.byType(DashboardScreen)),
          'sample-gym',
        ),
      );
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(TileDetailSheet), findsOneWidget);
      Navigator.of(tester.element(find.byType(TileDetailSheet))).pop();
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(TileDetailSheet), findsNothing);
      // The panel is a route of its own: the dashboard and its tiles stay as
      // they are underneath (the sheet animation repaints only the route).
      expect(state.buildCount, builds, reason: 'dashboard not rebuilt');
      expect(debugTileBuilds, isEmpty, reason: 'tiles not rebuilt');
    },
  );

  testWidgets('pressing a tile animates only it and its neighbors', (
    tester,
  ) async {
    final state = await pumpDashboard(tester);
    final layout = state.layout!;
    final ids = [for (final p in layout.placements) p.tile.id];
    const touched = 'sample-today'; // first tile, on screen
    final near = {touched, ...neighborsOf(layout, touched)};
    expect(near.length, lessThan(ids.length), reason: 'some tiles are far');
    final ticks = {for (final id in ids) id: 0};
    for (final id in ids) {
      state.simulator
          .handleFor(id)
          .addListener(() => ticks[id] = ticks[id]! + 1);
    }
    final builds = state.buildCount;
    debugTileBuilds.clear();

    final gesture = await tester.startGesture(
      // Title bar, away from the checklist rows (a tap there checks one).
      tester.getTopLeft(find.byKey(const ValueKey(touched))) +
          const Offset(60, 18),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    for (var i = 0; i < 180; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(ticks[touched], greaterThan(0), reason: 'touched tile animates');
    for (final id in ids.where((id) => !near.contains(id))) {
      expect(ticks[id], 0, reason: '$id is far and stays a plain rect');
    }
    expect(state.buildCount, builds, reason: 'press does not rebuild');
    expect(debugTileBuilds, isEmpty, reason: 'tiles repaint, not rebuild');
    expect(state.simulator.isTicking, isFalse, reason: 'back at rest');
  });

  testWidgets('dragging rebuilds the dashboard once per frame, not every '
      'tile', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
      ],
    );
    await tester.pump(const Duration(seconds: 1));
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    const id = 'sample-gym';
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Siłownia')),
    );
    await tester.pump(dragDelay + const Duration(milliseconds: 50));
    expect(state.draggingId, id);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    final builds = state.buildCount;
    final layouts = state.layoutCount;
    debugTileBuilds.clear();
    const frames = 40;
    for (var i = 0; i < frames; i++) {
      // Several move events per frame, as on Android.
      for (var k = 0; k < 3; k++) {
        await gesture.moveBy(const Offset(0, 8));
      }
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.buildCount - builds, lessThanOrEqualTo(frames));
    // The grid is laid out again only when the order changes (29.5).
    expect(state.layoutCount - layouts, greaterThan(0), reason: 'reordered');
    expect(state.layoutCount - layouts, lessThan(frames ~/ 4));
    // Tiles are rebuilt only when their place changes (a few reorders on
    // the way), not on every frame of the drag.
    for (final e in debugTileBuilds.entries) {
      expect(e.value, lessThan(frames ~/ 4), reason: e.key);
    }
    await gesture.up();
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the grid layout is reused until tiles, width or text scale '
      'change', (tester) async {
    final state = await pumpDashboard(tester);
    final layouts = state.layoutCount;
    // A rebuild with nothing new keeps the layout.
    final builds = state.buildCount;
    tester.element(find.byType(DashboardScreen)).markNeedsBuild();
    await tester.pump();
    expect(state.buildCount, builds + 1);
    expect(state.layoutCount, layouts);
    // Wider screen: laid out again.
    tester.view.physicalSize = const Size(420, 600);
    await tester.pump();
    expect(state.layoutCount, layouts + 1);
    // Bigger text: laid out again.
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pump();
    expect(state.layoutCount, layouts + 2);
  });

  testWidgets('after a drag and a new tile the physics stops and no frames '
      'are scheduled', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Calm tiles: nudge and urgent animate on purpose (5.2 pkt 6).
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
        dashboardTilesProvider.overrideWith(
          () => _Tiles([
            for (final t in sampleTiles)
              if (t.id != 'sample-energy')
                t.copyWith(attention: TileAttention.calm),
          ]),
        ),
      ],
    );
    await tester.pump(const Duration(seconds: 3));
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'calm start');

    // Drag "Siłownia" down past a tile and drop it.
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Siłownia')),
    );
    await tester.pump(dragDelay + const Duration(milliseconds: 50));
    expect(state.draggingId, 'sample-gym');
    for (var i = 0; i < 30; i++) {
      await gesture.moveBy(const Offset(0, 12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    for (var i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.simulator.isTicking, isFalse, reason: 'drop settled');
    expect(state.simulator.activeIds, isEmpty);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'after drop');

    // A tile comes back (grows from a drop) and settles too.
    final notifier = ProviderScope.containerOf(
      tester.element(find.byType(DashboardScreen)),
    ).read(dashboardTilesProvider.notifier) as _Tiles;
    notifier.put([
      ...notifier.current,
      sampleTiles
          .firstWhere((t) => t.id == 'sample-energy')
          .copyWith(attention: TileAttention.calm),
    ]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.simulator.isTicking, isTrue, reason: 'new tile wobbles');
    for (var i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.simulator.isTicking, isFalse, reason: 'new tile settled');
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'after appear');
  });

  testWidgets('ticking a row rebuilds only tiles showing that data', (
    tester,
  ) async {
    final state = await pumpDashboard(tester);
    final tile = find.byKey(const ValueKey('sample-today'));
    final row = find
        .descendant(of: tile, matching: find.byType(DropCheckbox))
        .first;
    final builds = state.buildCount;
    debugTileBuilds.clear();
    await tester.tap(row);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.buildCount, builds, reason: 'dashboard not rebuilt');
    expect(debugTileBuilds['sample-today'], 1, reason: 'ticked tile once');
    for (final other in ['sample-gym', 'sample-energy', 'sample-fridge']) {
      expect(debugTileBuilds[other], isNull, reason: other);
    }
  });

  testWidgets('a new status on one tile (sync, refresh) rebuilds only it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tiles = _Tiles(sampleTiles);
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
        dashboardTilesProvider.overrideWith(() => tiles),
      ],
    );
    await tester.pump(const Duration(seconds: 2));
    debugTileBuilds.clear();

    // The synced list is new, every tile a new object; only gym changed.
    tiles.put([
      for (final t in tiles.current)
        Tile.fromJson({
          ...t.toJson(),
          if (t.id == 'sample-gym') 'status_text': 'Dziś trening nóg',
        }),
    ]);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Dziś trening nóg'), findsOneWidget);
    expect(debugTileBuilds['sample-gym'], 1, reason: 'changed tile once');
    for (final other in ['sample-today', 'sample-energy', 'sample-fridge']) {
      expect(debugTileBuilds[other], isNull, reason: other);
    }
  });

  testWidgets('dragging the energy slider rebuilds only its tile, once', (
    tester,
  ) async {
    final state = await pumpDashboard(tester);
    final tile = find.byKey(const ValueKey('sample-energy'));
    final slider = find.descendant(of: tile, matching: find.byType(Slider));
    await tester.ensureVisible(slider);
    await tester.pump(const Duration(seconds: 1));
    final before = tester.widget<Slider>(slider).value;
    final builds = state.buildCount;
    debugTileBuilds.clear();

    final gesture = await tester.startGesture(tester.getCenter(slider));
    for (var i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(8, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    // While dragging only the slider itself moves: no tile rebuilds.
    expect(debugTileBuilds, isEmpty, reason: 'no tile rebuilt mid-drag');
    expect(tester.widget<Slider>(slider).value, isNot(before));
    await gesture.up();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.buildCount, builds, reason: 'dashboard not rebuilt');
    expect(
      debugTileBuilds['sample-energy'] ?? 0,
      lessThanOrEqualTo(1),
      reason: 'the saved value rebuilds the energy tile at most once',
    );
    for (final other in ['sample-today', 'sample-gym', 'sample-fridge']) {
      expect(debugTileBuilds[other], isNull, reason: other);
    }
  });

  testWidgets('the 30 s clock check rebuilds nothing until the part of the '
      'day changes, then the dashboard once (75.1, 76.1)', (tester) async {
    tester.view.physicalSize = const Size(390, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var now = DateTime(2026, 11, 24, 9);
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    await tester.pump(const Duration(seconds: 2));
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    final builds = state.buildCount;
    debugTileBuilds.clear();
    for (var i = 0; i < 10; i++) {
      now = now.add(const Duration(minutes: 7));
      await tester.pump(const Duration(seconds: 30));
    }
    expect(state.buildCount, builds, reason: 'same day, same greeting');
    expect(debugTileBuilds, isEmpty);

    now = DateTime(2026, 11, 24, 12);
    await tester.pump(const Duration(seconds: 30));
    expect(state.buildCount, builds + 1);
    await tester.pumpWidget(const SizedBox());
  });
}

/// Demo tiles with a way to add one (a tile the AI just created).
class _Tiles extends DashboardTiles {
  _Tiles(super.initial);

  List<Tile> get current => state;

  void put(List<Tile> tiles) => state = tiles;
}
