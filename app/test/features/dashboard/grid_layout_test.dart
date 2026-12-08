import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/features/dashboard/grid_layout.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/data/tile.dart';

Tile tile(
  String id, {
  TileSize size = TileSize.small,
  int position = 0,
  TilePinned pinned = TilePinned.none,
  TileState state = TileState.active,
}) => Tile(
  id: id,
  userId: 'u',
  key: id,
  title: id,
  icon: 'sparkle',
  tint: TileTint.cloud,
  size: size,
  position: position,
  pinned: pinned,
  state: state,
);

// 400 pt screen: column = (400 - 32 - 12) / 2 = 178, h = 160.2.
const width = 400.0;
const col = 178.0;
const h = 0.9 * col;
const full = 2 * col + gridGap;

List<String> ids(Iterable<Tile> tiles) => [for (final t in tiles) t.id];

void main() {
  group('orderTiles', () {
    test('top → position → sleeping → bottom, archived hidden', () {
      final order = orderTiles([
        tile('bottom', pinned: TilePinned.bottom, position: 0),
        tile('sleep', state: TileState.sleeping, position: 1),
        tile('b', position: 5),
        tile('arch', state: TileState.archived, position: 2),
        tile('a', position: 2),
        tile('top', pinned: TilePinned.top, position: 9),
      ]);
      expect(ids(order), ['top', 'a', 'b', 'sleep', 'bottom']);
    });

    test('pinned tiles stay pinned even if marked sleeping', () {
      final order = orderTiles([
        tile('a', position: 1),
        tile('bm', pinned: TilePinned.bottom, state: TileState.sleeping),
      ]);
      expect(ids(order), ['a', 'bm']);
    });
  });

  group('layoutGrid', () {
    test('sizes: small, medium, large', () {
      final layout = layoutGrid([
        tile('m', size: TileSize.medium, position: 0),
        tile('l', size: TileSize.large, position: 1),
      ], width);
      final m = layout.placements[0].rect;
      final l = layout.placements[1].rect;
      expect(m.left, gridMargin);
      expect(m.width, closeTo(full, 1e-9));
      expect(m.height, closeTo(h, 1e-9));
      expect(l.top, closeTo(h + gridGap, 1e-9));
      expect(l.height, closeTo(2 * h + gridGap, 1e-9));
      expect(layout.height, closeTo(3 * h + 2 * gridGap, 1e-9));
    });

    // Decision 7.8 (docs/decisions.md): tile height comes from its size,
    // not from its content, so a large tile with one status block stays
    // large (the user or AI picks a smaller size).
    test('large tile height does not depend on its blocks', () {
      final bare = tile('l', size: TileSize.large);
      final full = Tile.fromJson(
        bare.toJson()
          ..['blocks'] = [
            {'type': 'status'},
            {'type': 'next_up'},
            {
              'type': 'checklist',
              'source': {'kind': 'today'},
            },
          ],
      );
      expect(
        layoutGrid([bare], width).placements.single.rect.height,
        layoutGrid([full], width).placements.single.rect.height,
      );
    });

    test('two smalls share a row', () {
      final layout = layoutGrid([
        tile('a', position: 0),
        tile('b', position: 1),
      ], width);
      final a = layout.placements[0].rect;
      final b = layout.placements[1].rect;
      expect(a.top, b.top);
      expect(a.width, closeTo(col, 1e-9));
      expect(b.left, closeTo(gridMargin + col + gridGap, 1e-9));
      expect(layout.height, closeTo(h, 1e-9));
    });

    test('a lone small pairs with the nearest following small', () {
      final layout = layoutGrid([
        tile('s1', position: 0),
        tile('m', size: TileSize.medium, position: 1),
        tile('s2', position: 2),
        tile('s3', position: 3),
      ], width);
      expect(ids(layout.placements.map((p) => p.tile)), [
        's1',
        's2',
        'm',
        's3',
      ]);
      expect(layout.placements[1].rect.top, layout.placements[0].rect.top);
      expect(layout.placements[3].stretched, isTrue);
      expect(layout.placements[3].rect.width, closeTo(full, 1e-9));
    });

    test('a small without a partner stretches to 2 columns', () {
      final layout = layoutGrid([
        tile('m', size: TileSize.medium, position: 0),
        tile('s', position: 1),
      ], width);
      final s = layout.placements[1];
      expect(s.stretched, isTrue);
      expect(s.rect.width, closeTo(full, 1e-9));
      expect(s.rect.height, closeTo(h, 1e-9));
    });

    test('sleeping tiles are drawn small at the end and pair together', () {
      final layout = layoutGrid([
        tile(
          'z1',
          size: TileSize.large,
          state: TileState.sleeping,
          position: 0,
        ),
        tile('a', size: TileSize.medium, position: 5),
        tile(
          'z2',
          size: TileSize.medium,
          state: TileState.sleeping,
          position: 1,
        ),
      ], width);
      expect(ids(layout.placements.map((p) => p.tile)), ['a', 'z1', 'z2']);
      expect(layout.placements[1].size, TileSize.small);
      expect(layout.placements[1].rect.top, layout.placements[2].rect.top);
      expect(
        layout.placements[1].tile.size,
        TileSize.large,
        reason: 'stored size is kept',
      );
    });

    test('smalls do not pair across pinned groups', () {
      final layout = layoutGrid([
        tile('a', position: 0),
        tile('bm', pinned: TilePinned.bottom),
      ], width);
      expect(layout.placements.every((p) => p.stretched), isTrue);
      expect(layout.placements[1].rect.top, closeTo(h + gridGap, 1e-9));
    });

    test('no overlaps and no holes in a mixed dashboard', () {
      final layout = layoutGrid([
        tile('top', pinned: TilePinned.top, size: TileSize.medium),
        for (var i = 0; i < 7; i++)
          tile(
            't$i',
            position: i,
            size: i % 3 == 0 ? TileSize.small : TileSize.values[i % 3],
          ),
        tile('bm', pinned: TilePinned.bottom, size: TileSize.medium),
      ], width);
      final rects = [for (final p in layout.placements) p.rect];
      for (var i = 0; i < rects.length; i++) {
        for (var j = i + 1; j < rects.length; j++) {
          expect(rects[i].overlaps(rects[j]), isFalse);
        }
        // Every row is fully filled: full width, or a half with a partner.
        if (rects[i].width < full - 1e-6) {
          expect(
            rects.where((r) => r != rects[i] && r.top == rects[i].top),
            hasLength(1),
          );
        }
      }
      expect(layout.placements.first.tile.id, 'top');
      expect(layout.placements.last.tile.id, 'bm');
    });

    test('empty dashboard has zero height', () {
      expect(layoutGrid([], width).height, 0);
    });
  });

  test('neighborsOf finds tiles across one gap only', () {
    final layout = layoutGrid([
      tile('top', size: TileSize.medium, position: 0),
      tile('a', position: 1),
      tile('b', position: 2),
      tile('mid', size: TileSize.medium, position: 3),
      tile('far', size: TileSize.medium, position: 4),
    ], width);
    expect(neighborsOf(layout, 'a'), unorderedEquals(['top', 'b', 'mid']));
    expect(neighborsOf(layout, 'top'), unorderedEquals(['a', 'b']));
    expect(neighborsOf(layout, 'far'), ['mid']);
    expect(neighborsOf(layout, 'missing'), isEmpty);
  });
}
