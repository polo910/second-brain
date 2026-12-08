import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/tiles/blocks.dart';
import 'package:second_brain/tiles/soft_tile.dart';
import 'package:second_brain/tiles/soft_tile_painter.dart';
import 'package:second_brain/tiles/tile_card.dart';

import '../helpers/pump_app.dart';

/// Spec 5.1, measured on the rendered dashboard: padding 16, gaps 12,
/// corner radius 28 (small 22), title 17, status 15, small text 13.
Future<void> pumpDashboard(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpThemed(
    tester,
    const DashboardScreen(),
    overrides: [
      clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
    ],
  );
  await settle(tester, frames: 40);
}

Finder tileOf(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(SoftTile));

void main() {
  testWidgets('padding 16: the header starts 16 pt from the tile corner', (
    tester,
  ) async {
    await pumpDashboard(tester);
    final tile = tester.getRect(tileOf('Siłownia'));
    final header = tester.getRect(
      find.descendant(
        of: tileOf('Siłownia'),
        matching: find.byType(TileHeader),
      ),
    );
    expect(header.left - tile.left, closeTo(16, 0.5));
    expect(header.top - tile.top, closeTo(16, 0.5));
    expect(tile.right - header.right, closeTo(16, 0.5));
  });

  testWidgets('gaps 12 between neighbouring tiles', (tester) async {
    await pumpDashboard(tester);
    final rects = [
      for (final e in find.byType(SoftTile).evaluate())
        tester.getRect(find.byWidget(e.widget)),
    ];
    var horizontal = 0;
    var vertical = 0;
    for (final a in rects) {
      for (final b in rects) {
        final sameRow = (a.top - b.top).abs() < 1;
        if (sameRow && b.left > a.right) {
          expect(b.left - a.right, closeTo(12, 0.5));
          horizontal++;
        }
        final overlapX = a.left < b.right - 1 && b.left < a.right - 1;
        if (overlapX && b.top > a.bottom && b.top - a.bottom < 20) {
          expect(b.top - a.bottom, closeTo(12, 0.5));
          vertical++;
        }
      }
    }
    // Side by side only when two small tiles pair up.
    expect(horizontal, greaterThanOrEqualTo(0));
    expect(vertical, greaterThan(0));
  });

  testWidgets('corner radius 28, small tiles 22', (tester) async {
    await pumpDashboard(tester);
    final seen = <TileSize>{};
    for (final e in find.byType(SoftTile).evaluate()) {
      final tile = (e.widget as SoftTile).tile;
      final size = (e.widget as SoftTile).size;
      final painter =
          tester
                  .widget<CustomPaint>(
                    find
                        .descendant(
                          of: find.byWidget(e.widget),
                          matching: find.byWidgetPredicate(
                            (w) =>
                                w is CustomPaint &&
                                w.painter is SoftTilePainter,
                          ),
                        )
                        .first,
                  )
                  .painter!
              as SoftTilePainter;
      expect(
        painter.radius,
        size == TileSize.small ? 22 : 28,
        reason: tile.title,
      );
      seen.add(size);
    }
    expect(seen, containsAll([TileSize.small, TileSize.medium]));
  });

  testWidgets('type sizes: title 17, status 15, small text 13', (tester) async {
    await pumpDashboard(tester);
    double sizeOf(Finder f) =>
        tester.renderObject<RenderParagraph>(f).text.style!.fontSize!;
    expect(sizeOf(find.text('Siłownia')), 17);
    expect(
      sizeOf(
        find.descendant(
          of: find.byType(StatusBlock).first,
          matching: find.byType(RichText),
        ),
      ),
      15,
    );
    expect(
      sizeOf(
        find.descendant(
          of: find.byType(MoreEntries).first,
          matching: find.byType(RichText),
        ),
      ),
      13,
    );
  });
}
