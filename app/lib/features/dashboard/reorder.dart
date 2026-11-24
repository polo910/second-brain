import 'dart:ui' show Offset;

import '../../data/tile.dart';
import 'grid_layout.dart';

/// Only active, unpinned tiles can be dragged; pinned and sleeping tiles
/// keep their place (spec 4.5).
bool isDraggable(Tile t) =>
    t.pinned == TilePinned.none && t.state == TileState.active;

/// Ids of draggable tiles in display order.
List<String> draggableOrder(Iterable<Tile> tiles) => [
  for (final t in orderTiles(tiles))
    if (isDraggable(t)) t.id,
];

/// Moves [movedId] to [index] in [order].
List<String> moveTo(List<String> order, String movedId, int index) {
  final rest = [...order]..remove(movedId);
  return rest..insert(index.clamp(0, rest.length), movedId);
}

/// Local version of RPC `reorder_tiles(ids[])`: renumbers `position` of
/// the listed tiles by their index and marks [movedId] as user_positioned.
List<Tile> applyReorder(List<Tile> tiles, List<String> ids, String movedId) {
  final index = {for (var i = 0; i < ids.length; i++) ids[i]: i};
  return [
    for (final t in tiles)
      if (index.containsKey(t.id))
        t.copyWith(
          position: index[t.id],
          userPositioned: t.id == movedId ? true : null,
        )
      else
        t,
  ];
}

/// Tiles with positions taken from a tentative [order] (for live layout
/// while dragging).
List<Tile> withOrder(List<Tile> tiles, List<String> order) =>
    applyReorder(tiles, order, '');

/// Index in [order] where the dragged tile should go when the finger is
/// at [point] (grid coordinates). Null when it is not over another
/// draggable tile.
int? dropIndex(
  GridLayout layout,
  List<String> order,
  String draggedId,
  Offset point,
) {
  for (final p in layout.placements) {
    if (p.tile.id == draggedId) continue;
    if (!p.rect.contains(point)) continue;
    final i = order.indexOf(p.tile.id);
    if (i >= 0) return i;
  }
  return null;
}
