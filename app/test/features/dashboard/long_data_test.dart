// Robustness (stage 30): very long titles, emoji and long lists do not
// break the dashboard or the tile panel.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/dashboard/sample_tiles.dart';
import 'package:second_brain/features/tile_detail/tile_detail_sheet.dart';
import 'package:second_brain/features/dashboard/block_values.dart';
import 'package:second_brain/tiles/block_data.dart';
import 'package:second_brain/tiles/blocks.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/pump_app.dart';

final longTitle = '${'Bardzodługitytułbezspacji' * 7}🏋️‍♀️👨‍👩‍👧🇵🇱';

Future<void> pumpTiles(
  WidgetTester tester,
  List<Tile> tiles, {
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
      dashboardTilesProvider.overrideWith(() => DashboardTiles(tiles)),
      ...overrides,
    ],
  );
  await settle(tester, frames: 40);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a 200-character title fits every tile size and the panel', (
    tester,
  ) async {
    expect(longTitle.length, greaterThan(180));
    const sizes = [
      TileSize.small,
      TileSize.small,
      TileSize.medium,
      TileSize.large,
    ];
    final ids = [for (final t in sampleTiles.take(4)) t.id];
    await pumpTiles(tester, [
      for (final (i, t) in sampleTiles.take(4).indexed)
        t.copyWith(
          title: longTitle,
          size: sizes[i],
          attention: TileAttention.calm,
        ),
    ]);
    expect(tester.takeException(), isNull);
    final titles = tester.widgetList<Text>(find.text(longTitle));
    expect(titles, hasLength(4));
    for (final t in titles) {
      expect(t.maxLines, isNotNull, reason: 'title is cut, not unbounded');
      expect(t.overflow, TextOverflow.ellipsis);
    }

    unawaited(
      openTileDetail(tester.element(find.byType(DashboardScreen)), ids.last),
    );
    await settle(tester, frames: 40);
    expect(tester.takeException(), isNull);
    final header = tester.widget<Text>(
      find.descendant(
        of: find.byType(TileDetailSheet),
        matching: find.text(longTitle),
      ),
    );
    expect(header.maxLines, isNotNull, reason: 'panel title is cut');
    expect(header.overflow, TextOverflow.ellipsis);
  });

  testWidgets('100 entries: the tile shows what fits and "+N więcej", the '
      'panel all of them', (tester) async {
    final entries = [
      for (var i = 0; i < 100; i++)
        ListEntry(id: 'e$i', label: 'Zadanie $i 🧺', done: i.isEven),
    ];
    await pumpTiles(
      tester,
      [sampleTiles.first],
      overrides: [
        blockDataProvider.overrideWithValue({
          'sample-today': [
            const ProgressData(done: 50, total: 100),
            null,
            EntriesData(entries),
          ],
        }),
      ],
    );
    expect(tester.takeException(), isNull);
    final tile = find.byKey(const ValueKey('sample-today'));
    final rows = find
        .descendant(of: tile, matching: find.byType(ChecklistRow))
        .hitTestable()
        .evaluate()
        .length;
    expect(rows, inInclusiveRange(1, 99));
    expect(
      find.descendant(of: tile, matching: find.text('+${100 - rows} więcej')),
      findsOneWidget,
    );

    unawaited(
      openTileDetail(
        tester.element(find.byType(DashboardScreen)),
        'sample-today',
      ),
    );
    await settle(tester, frames: 40);
    expect(tester.takeException(), isNull);
    final sheet = find.byType(TileDetailSheet);
    await tester.scrollUntilVisible(
      find.descendant(of: sheet, matching: find.text('Zadanie 99 🧺')),
      300,
      scrollable: find
          .descendant(of: sheet, matching: find.byType(Scrollable))
          .first,
    );
    expect(tester.takeException(), isNull);
  });
}
