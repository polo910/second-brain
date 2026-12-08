import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/grid_layout.dart';
import 'package:second_brain/features/dashboard/reorder.dart';
import 'package:second_brain/theme/tokens.dart';

Tile tile(
  String id,
  int position, {
  TilePinned pinned = TilePinned.none,
  TileState state = TileState.active,
  TileSize size = TileSize.medium,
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

void main() {
  final tiles = [
    tile('top', 0, pinned: TilePinned.top),
    tile('a', 1),
    tile('b', 2),
    tile('c', 3),
    tile('zz', 4, state: TileState.sleeping),
    tile('bm', 5, pinned: TilePinned.bottom),
  ];

  test('only active unpinned tiles are draggable', () {
    expect(draggableOrder(tiles), ['a', 'b', 'c']);
  });

  test('moveTo moves an id to an index', () {
    expect(moveTo(['a', 'b', 'c'], 'c', 0), ['c', 'a', 'b']);
    expect(moveTo(['a', 'b', 'c'], 'a', 2), ['b', 'c', 'a']);
    expect(moveTo(['a', 'b', 'c'], 'a', 9), ['b', 'c', 'a']);
  });

  test('applyReorder renumbers positions and marks the moved tile', () {
    final out = applyReorder(tiles, ['c', 'a', 'b'], 'c');
    final byId = {for (final t in out) t.id: t};
    expect(byId['c']!.position, 0);
    expect(byId['a']!.position, 1);
    expect(byId['b']!.position, 2);
    expect(byId['c']!.userPositioned, isTrue);
    expect(byId['a']!.userPositioned, isFalse);
    expect(byId['top']!.position, 0, reason: 'untouched');
    expect(draggableOrder(out), ['c', 'a', 'b']);
    expect(orderTiles(out).first.id, 'top', reason: 'pinned stays first');
  });

  test('dropIndex finds the draggable tile under the point', () {
    final layout = layoutGrid(tiles, 400);
    final order = draggableOrder(tiles);
    final rectOf = {for (final p in layout.placements) p.tile.id: p.rect};
    expect(dropIndex(layout, order, 'a', rectOf['c']!.center), 2);
    expect(dropIndex(layout, order, 'a', rectOf['top']!.center), isNull);
    expect(dropIndex(layout, order, 'a', rectOf['a']!.center), isNull);
    expect(dropIndex(layout, order, 'a', const Offset(-50, -50)), isNull);
  });
}
