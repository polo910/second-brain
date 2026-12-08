import 'dart:ui' show Rect;

import '../../data/tile.dart';

/// Dashboard grid (spec 4.5): 2 columns, 12 pt gaps, 16 pt screen margin.
const gridMargin = 16.0;
const gridGap = 12.0;

/// Display order: pinned top, then by position, then sleeping,
/// then pinned bottom. Archived tiles are not shown.
/// Pinned tiles never sleep, so they stay in their pinned group.
List<Tile> orderTiles(Iterable<Tile> tiles) {
  final visible = tiles.where((t) => t.state != TileState.archived).toList();
  // Stable sort: group, then position, then id for a deterministic tie-break.
  visible.sort((a, b) {
    final g = _group(a).compareTo(_group(b));
    if (g != 0) return g;
    final p = a.position.compareTo(b.position);
    return p != 0 ? p : a.id.compareTo(b.id);
  });
  return visible;
}

/// 0 pinned top, 1 regular, 2 sleeping, 3 pinned bottom.
int _group(Tile t) => switch (t.pinned) {
  TilePinned.top => 0,
  TilePinned.bottom => 3,
  TilePinned.none => t.state == TileState.sleeping ? 2 : 1,
};

/// Size the tile is drawn at: sleeping (unpinned) tiles are drawn small.
TileSize displaySize(Tile t) =>
    t.state == TileState.sleeping && t.pinned == TilePinned.none
    ? TileSize.small
    : t.size;

class TilePlacement {
  const TilePlacement(
    this.tile,
    this.rect,
    this.size, {
    this.stretched = false,
  });
  final Tile tile;
  final Rect rect;

  /// Display size (a sleeping tile is small).
  final TileSize size;

  /// A small tile without a pair, stretched across both columns.
  final bool stretched;
}

class GridLayout {
  const GridLayout(this.placements, this.height);
  final List<TilePlacement> placements;

  /// Total grid height without the top/bottom margin.
  final double height;
}

/// Places tiles in rows. Rects are in grid coordinates: x includes the
/// screen margin, y starts at 0.
///
/// Small tiles stand in pairs: a lone small takes the nearest following
/// small of the same group (pinned top / regular / sleeping / pinned bottom);
/// without one it stretches across both columns.
///
/// [heightScale] (1..2, from the system text size) makes tiles taller
/// instead of cutting text (spec 4.5).
GridLayout layoutGrid(
  Iterable<Tile> tiles,
  double screenWidth, {
  double heightScale = 1,
}) {
  final ordered = orderTiles(tiles);
  final colWidth = (screenWidth - 2 * gridMargin - gridGap) / 2;
  final h = 0.9 * colWidth * heightScale.clamp(1.0, 2.0);
  final fullWidth = 2 * colWidth + gridGap;

  final placements = <TilePlacement>[];
  final used = <int>{};
  var y = 0.0;

  for (var i = 0; i < ordered.length; i++) {
    if (used.contains(i)) continue;
    used.add(i);
    final tile = ordered[i];
    final size = displaySize(tile);

    switch (size) {
      case TileSize.medium:
        placements.add(
          TilePlacement(tile, Rect.fromLTWH(gridMargin, y, fullWidth, h), size),
        );
        y += h + gridGap;
      case TileSize.large:
        final height = 2 * h + gridGap;
        placements.add(
          TilePlacement(
            tile,
            Rect.fromLTWH(gridMargin, y, fullWidth, height),
            size,
          ),
        );
        y += height + gridGap;
      case TileSize.small:
        int? partner;
        for (var j = i + 1; j < ordered.length; j++) {
          if (used.contains(j)) continue;
          if (_group(ordered[j]) != _group(tile)) break;
          if (displaySize(ordered[j]) == TileSize.small) {
            partner = j;
            break;
          }
        }
        if (partner == null) {
          placements.add(
            TilePlacement(
              tile,
              Rect.fromLTWH(gridMargin, y, fullWidth, h),
              size,
              stretched: true,
            ),
          );
        } else {
          used.add(partner);
          placements.add(
            TilePlacement(
              tile,
              Rect.fromLTWH(gridMargin, y, colWidth, h),
              size,
            ),
          );
          placements.add(
            TilePlacement(
              ordered[partner],
              Rect.fromLTWH(gridMargin + colWidth + gridGap, y, colWidth, h),
              TileSize.small,
            ),
          );
        }
        y += h + gridGap;
    }
  }

  return GridLayout(placements, placements.isEmpty ? 0 : y - gridGap);
}

/// Ids of tiles touching [tileId] in [layout] (sharing an edge across
/// a gap, including diagonal corners). Only these are simulated together
/// with the touched tile (spec 5.2).
List<String> neighborsOf(GridLayout layout, String tileId) {
  final me = layout.placements.where((p) => p.tile.id == tileId).firstOrNull;
  if (me == null) return const [];
  final grown = me.rect.inflate(gridGap + 0.5);
  return [
    for (final p in layout.placements)
      if (p.tile.id != tileId && p.rect.overlaps(grown)) p.tile.id,
  ];
}
