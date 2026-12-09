// Stage 42 (spec 4.4–4.6): sleeping, pinned and newly synced tiles on the
// dashboard and in the panel.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/dashboard/sample_tiles.dart';
import 'package:second_brain/features/tile_detail/tile_detail_sheet.dart';
import 'package:second_brain/tiles/soft_tile.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/pump_app.dart';

/// Tiles the test can replace, like a sync writing the local database.
class SyncedTiles extends DashboardTiles {
  SyncedTiles(super.initial);
  void sync(List<Tile> tiles) => state = tiles;
}

Tile withState(String id, TileState state) {
  final t = sampleTiles.firstWhere((t) => t.id == id);
  return t.copyWith(state: state);
}

Future<SyncedTiles> pumpTiles(WidgetTester tester, List<Tile> tiles) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final notifier = SyncedTiles(tiles);
  await pumpThemed(
    tester,
    const DashboardScreen(),
    overrides: [
      clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
      dashboardTilesProvider.overrideWith(() => notifier),
    ],
  );
  await settle(tester, frames: 40);
  return notifier;
}

DashboardScreenState screen(WidgetTester tester) =>
    tester.state<DashboardScreenState>(find.byType(DashboardScreen));

Rect rectOf(WidgetTester tester, String id) =>
    tester.getRect(find.byKey(ValueKey(id)));

Future<void> openPanel(WidgetTester tester, String id) async {
  unawaited(openTileDetail(tester.element(find.byType(DashboardScreen)), id));
  await settle(tester, frames: 40);
}

bool enabled(WidgetTester tester, String label) =>
    tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, label))
        .onPressed !=
    null;

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a sleeping tile cannot be dragged; a tap opens it (42.1)', (
    tester,
  ) async {
    await pumpTiles(tester, [
      for (final t in sampleTiles)
        t.id == 'sample-gym' ? withState(t.id, TileState.sleeping) : t,
    ]);
    final gym = find.text('Siłownia');
    await tester.scrollUntilVisible(
      gym,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester, frames: 10);
    final gesture = await tester.startGesture(tester.getCenter(gym));
    await tester.pump(dragDelay + const Duration(milliseconds: 100));
    expect(screen(tester).draggingId, isNull);
    await gesture.moveBy(const Offset(0, -80));
    await tester.pump(const Duration(milliseconds: 16));
    expect(screen(tester).draggingId, isNull);
    await gesture.up();
    await settle(tester, frames: 20);

    await tester.tap(gym);
    await settle(tester, frames: 40);
    expect(find.byType(TileDetailSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('waking a sleeping tile brings back its size and place '
      '(42.2)', (tester) async {
    final awake = await pumpTiles(tester, sampleTiles);
    final before = rectOf(tester, 'sample-gym');

    final asleep = [
      for (final t in sampleTiles)
        t.id == 'sample-gym' ? withState(t.id, TileState.sleeping) : t,
    ];
    awake.sync(asleep);
    await settle(tester, frames: 60);
    final sleeping = rectOf(tester, 'sample-gym');
    expect(sleeping.height, lessThan(before.height), reason: 'drawn small');
    expect(sleeping.top, greaterThan(before.top), reason: 'moved to the end');

    awake.sync([
      for (final t in asleep)
        t.id == 'sample-gym' ? t.copyWith(state: TileState.active) : t,
    ]);
    await settle(tester, frames: 60);
    final after = rectOf(tester, 'sample-gym');
    expect(after.size, before.size);
    expect(after.topLeft.dx, closeTo(before.topLeft.dx, 0.5));
    expect(after.topLeft.dy, closeTo(before.topLeft.dy, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tile arriving from a sync grows from a drop, the others '
      'do not (42.3)', (tester) async {
    final tiles = await pumpTiles(tester, [
      for (final t in sampleTiles)
        if (t.id != 'sample-energy') t,
    ]);
    tiles.sync(sampleTiles);
    await tester.pump();
    final appearing = [
      for (final s in tester.widgetList<SoftTile>(
        find.byType(SoftTile, skipOffstage: false),
      ))
        if (s.appear) s.tile.id,
    ];
    expect(appearing, ['sample-energy']);
    await settle(tester, frames: 60);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pinned and sleeping tiles: no "Przesuń wyżej/niżej" '
      '(42.4, 42.5)', (tester) async {
    await pumpTiles(tester, [
      for (final t in sampleTiles)
        t.id == 'sample-gym' ? withState(t.id, TileState.sleeping) : t,
    ]);
    // "Bare minimum" is pinned to the bottom.
    await openPanel(tester, 'sample-bare-minimum');
    expect(enabled(tester, 'Przesuń wyżej'), isFalse);
    expect(enabled(tester, 'Przesuń niżej'), isFalse);
    Navigator.of(tester.element(find.byType(TileDetailSheet))).pop();
    await settle(tester, frames: 40);

    await openPanel(tester, 'sample-gym');
    expect(enabled(tester, 'Przesuń wyżej'), isFalse);
    expect(enabled(tester, 'Przesuń niżej'), isFalse);
  });
}
