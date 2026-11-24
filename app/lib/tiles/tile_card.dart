import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../data/tile.dart';
import '../theme/app_theme.dart';
import '../theme/tile_colors.dart';
import 'icons.dart';
import 'soft_tile_painter.dart';

const tilePadding = 16.0;

double tileRadius(TileSize size) => size == TileSize.small ? 22 : 28;

/// Tile (spec 5.1): soft outline drawn by [SoftTilePainter] in its own
/// RepaintBoundary, header with icon and title, block contents in
/// [children]. Content never deforms, only the outline does.
class TileCard extends StatelessWidget {
  const TileCard({
    super.key,
    required this.tile,
    required this.size,
    this.children = const [],
    this.handle,
    this.breath,
  });

  final Tile tile;

  /// Display size (a sleeping tile is drawn small).
  final TileSize size;
  final List<Widget> children;

  /// Soft body of this tile while it is simulated (null: plain RRect).
  final SoftBodyHandle? handle;

  /// Urgent breathing phase (0..1), see [SoftTilePainter.breath].
  final ValueListenable<double>? breath;

  @override
  Widget build(BuildContext context) {
    final tokens = AppColors.of(context);
    final base = tokens.tint(tile.tint);
    // Urgent: a slightly stronger tint (spec 5.2), never red.
    final tint = tile.attention == TileAttention.urgent
        ? shiftLightness(base, tokens.isDark ? 0.05 : -0.05)
        : base;
    return RepaintBoundary(
      child: CustomPaint(
        painter: SoftTilePainter(
          handle: handle,
          tint: tint,
          radius: tileRadius(size),
          dark: tokens.isDark,
          breath: breath,
        ),
        child: Padding(
          padding: const EdgeInsets.all(tilePadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TileHeader(tile: tile),
              if (children.isNotEmpty)
                // Content that does not fit is clipped; the full list is in
                // the tile view (4.6). Growing with large text comes in 0.14.
                Expanded(
                  child: ClipRect(
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final child in children) ...[
                            const SizedBox(height: 8),
                            child,
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Header: icon, title and a small dot when the tile asks for attention
/// (spec 5.4: not by animation alone).
class TileHeader extends StatelessWidget {
  const TileHeader({super.key, required this.tile});

  final Tile tile;

  @override
  Widget build(BuildContext context) {
    final tokens = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Icon(tileIcon(tile.icon), size: 22, color: tokens.text),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            tile.title,
            style: textTheme.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (tile.attention != TileAttention.calm)
          Container(
            key: const Key('attention-dot'),
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: tokens.accentStrong,
              shape: BoxShape.circle,
            ),
          ),
      ],
    );
  }
}
