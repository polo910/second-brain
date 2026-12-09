// 41.6: a dashboard with 40 tiles of mixed sizes scrolls to the last one
// without overflow, and tapping the last tile opens its panel.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/dashboard/sample_tiles.dart';
import 'package:second_brain/features/tile_detail/tile_detail_sheet.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('40 tiles: scrolls to the last, no overflow, last one opens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const sizes = [TileSize.small, TileSize.medium, TileSize.large];
    final tiles = <Tile>[
      for (var i = 0; i < 40; i++)
        Tile.fromJson({
          ...sampleTiles[i % sampleTiles.length].toJson(),
          'id': 'tile-$i',
          'key': 'tile-$i',
        }).copyWith(
          title: 'Kafelek nr $i',
          position: i,
          size: sizes[(i * 7) % 3],
          pinned: TilePinned.none,
          state: TileState.active,
          attention: TileAttention.calm,
        ),
    ];
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
        dashboardTilesProvider.overrideWith(() => DashboardTiles(tiles)),
      ],
    );
    await settle(tester, frames: 40);
    expect(tester.takeException(), isNull);

    final last = find.text('Kafelek nr 39');
    await tester.scrollUntilVisible(
      last,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester, frames: 20);
    expect(tester.takeException(), isNull);
    expect(last, findsOneWidget);

    await tester.tap(last);
    await settle(tester, frames: 40);
    expect(tester.takeException(), isNull);
    expect(
      find.descendant(
        of: find.byType(TileDetailSheet),
        matching: find.text('Kafelek nr 39'),
      ),
      findsOneWidget,
    );
  });
}
