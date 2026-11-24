import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/sample_tiles.dart';
import 'package:second_brain/theme/tile_colors.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/icons.dart';
import 'package:second_brain/tiles/tile_card.dart';

import '../helpers/app_fonts.dart';
import '../helpers/pump_app.dart';

Widget gallery() {
  Widget cell(Tile t, double w, double h, TileSize size) => SizedBox(
    width: w,
    height: h,
    child: TileCard(tile: t, size: size),
  );
  return Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          cell(sampleTiles[0], 368, 160, TileSize.medium),
          cell(sampleTiles[1], 178, 160, TileSize.small),
          cell(sampleTiles[2], 178, 160, TileSize.small),
          cell(sampleTiles[4], 368, 160, TileSize.medium),
        ],
      ),
    ),
  );
}

void main() {
  setUpAll(loadAppFonts);

  test('tintShadow lowers lightness by 35 points', () {
    final tint = themeTokens[AppThemeId.powder]!.tint(TileTint.lavender);
    final l = HSLColor.fromColor(tint).lightness;
    expect(
      HSLColor.fromColor(tintShadow(tint)).lightness,
      closeTo(l - 0.35, 0.01),
    );
    expect(
      HSLColor.fromColor(tintTop(tint)).lightness,
      closeTo(l + 0.04, 0.01),
    );
  });

  test('unknown icon names fall back to sparkle', () {
    expect(tileIcon('no_such_icon'), tileIcons['sparkle']);
    expect(tileIcon('dumbbell'), tileIcons['barbell']);
    expect(tileIcons.length, greaterThanOrEqualTo(60));
  });

  testWidgets('radius 28 for medium, 22 for small; tint shadows', (
    tester,
  ) async {
    await pumpThemed(tester, gallery());
    final boxes = tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(TileCard),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((b) => b.decoration as BoxDecoration)
        .toList();
    expect(boxes[0].borderRadius, BorderRadius.circular(28));
    expect(boxes[1].borderRadius, BorderRadius.circular(22));
    expect(boxes[0].boxShadow, hasLength(2));
    expect(boxes[0].border, isNull);
  });

  testWidgets('attention shows a dot in the header', (tester) async {
    await pumpThemed(tester, gallery());
    expect(find.byKey(const Key('attention-dot')), findsOneWidget);
  });

  for (final theme in [AppThemeId.powder, AppThemeId.dark]) {
    testWidgets('golden: tiles in ${theme.name}', (tester) async {
      tester.view.physicalSize = const Size(400, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpThemed(tester, gallery(), theme: theme);
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/tiles_${theme.name}.png'),
      );
    });
  }
}
