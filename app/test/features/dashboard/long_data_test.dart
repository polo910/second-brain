// Robustness (stage 30): very long titles, emoji and long lists do not
// break the dashboard or the tile panel.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/block_values.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/dashboard/sample_tiles.dart';
import 'package:second_brain/features/tile_detail/tile_detail_sheet.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/block_data.dart';
import 'package:second_brain/tiles/blocks.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/pump_app.dart';

final longTitle = '${'Bardzodługitytułbezspacji' * 7}🏋️‍♀️👨‍👩‍👧🇵🇱';

Future<void> pumpTiles(
  WidgetTester tester,
  List<Tile> tiles, {
  List overrides = const [],
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpThemed(
    tester,
    const DashboardScreen(),
    textScale: textScale,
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

  testWidgets('empty and incomplete data: no errors, no "NaN" or "null"', (
    tester,
  ) async {
    const blocks = [
      Block(type: BlockType.status),
      Block(type: BlockType.nextUp),
      Block(type: BlockType.progress, variant: 'bar'),
      Block(type: BlockType.progress, variant: 'drop'),
      Block(type: BlockType.checklist),
      Block(type: BlockType.chips),
      Block(type: BlockType.countdown),
      Block(type: BlockType.chart, metricKey: 'x'),
      Block(type: BlockType.stat, metricKey: 'x'),
      Block(type: BlockType.slider, label: 'Energia', min: 1, max: 5),
    ];
    const empty = <BlockData?>[
      null,
      null,
      ProgressData(done: 0, total: 0),
      ProgressData(done: 0, total: 0),
      EntriesData([]),
      EntriesData([]),
      null,
      MetricSeriesData(label: '', points: []),
      StatData(last7: [], streak: 0),
      SliderData(null),
    ];
    Tile tile(String id, TileSize size, int position, List<Block> blocks) =>
        Tile(
          id: id,
          userId: 'local',
          key: id,
          title: '',
          icon: 'unknown_icon',
          tint: TileTint.cloud,
          size: size,
          position: position,
          blocks: blocks,
          statusText: '',
        );
    final tiles = [
      tile('bare', TileSize.small, 0, const []),
      tile('s', TileSize.small, 1, blocks),
      tile('m', TileSize.medium, 2, blocks),
      tile('l', TileSize.large, 3, blocks),
    ];
    await pumpTiles(
      tester,
      tiles,
      overrides: [
        blockDataProvider.overrideWithValue({
          for (final t in tiles.skip(1)) t.id: empty,
        }),
      ],
    );
    expect(tester.takeException(), isNull);

    void expectNoJunk() {
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        final text = t.data ?? t.textSpan?.toPlainText() ?? '';
        expect(text, isNot(matches(RegExp('NaN|null|Infinity'))));
      }
    }

    expectNoJunk();
    for (final t in tiles) {
      unawaited(
        openTileDetail(tester.element(find.byType(DashboardScreen)), t.id),
      );
      await settle(tester, frames: 40);
      expect(tester.takeException(), isNull, reason: '${t.id} panel');
      expect(find.byType(TileDetailSheet), findsOneWidget);
      expectNoJunk();
      Navigator.of(tester.element(find.byType(TileDetailSheet))).pop();
      await settle(tester, frames: 40);
    }
  });

  // Spec 5.1 and 4.5: text scales to at least 200% and the tile grows
  // instead of cutting text. Long data must still not overflow then.
  testWidgets('long titles and 100 entries at 200% text: no overflow, '
      '"+N więcej" still counts what is hidden', (tester) async {
    final entries = [
      for (var i = 0; i < 100; i++)
        ListEntry(id: 'e$i', label: '$longTitle $i'),
    ];
    const sizes = [
      TileSize.small,
      TileSize.small,
      TileSize.medium,
      TileSize.large,
    ];
    await pumpTiles(
      tester,
      [
        for (final (i, t) in sampleTiles.take(4).indexed)
          t.copyWith(
            title: longTitle,
            size: sizes[i],
            attention: TileAttention.calm,
          ),
      ],
      textScale: 2,
      overrides: [
        blockDataProvider.overrideWithValue({
          'sample-today': [
            const ProgressData(done: 0, total: 100),
            null,
            EntriesData(entries),
          ],
        }),
      ],
    );
    expect(tester.takeException(), isNull);
    expect(find.text(longTitle), findsNWidgets(4));
    final tile = find.byKey(const ValueKey('sample-today'));
    final rows = find
        .descendant(of: tile, matching: find.byType(ChecklistRow))
        .hitTestable()
        .evaluate()
        .length;
    expect(rows, lessThan(100));
    expect(
      find.descendant(of: tile, matching: find.text('+${100 - rows} więcej')),
      findsOneWidget,
    );
    for (final r in tester.widgetList<Text>(
      find.descendant(
        of: find.descendant(of: tile, matching: find.byType(ChecklistRow)),
        matching: find.byType(Text),
      ),
    )) {
      expect(r.maxLines, isNotNull, reason: 'a row is cut, not unbounded');
    }
  });
}
