import 'package:material_ui/material_ui.dart';

import '../data/tile.dart';
import '../theme/app_theme.dart';
import '../theme/tile_colors.dart';
import 'icons.dart';

const tilePadding = 16.0;

double tileRadius(TileSize size) => size == TileSize.small ? 22 : 28;

/// Static tile (spec 5.1): rounded rect without borders, soft two-layer
/// shadow in the darkened tint, gentle vertical gradient, header with icon
/// and title. Block contents go into [children].
class TileCard extends StatelessWidget {
  const TileCard({
    super.key,
    required this.tile,
    required this.size,
    this.children = const [],
  });

  final Tile tile;

  /// Display size (a sleeping tile is drawn small).
  final TileSize size;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tokens = AppColors.of(context);
    final tint = tokens.tint(tile.tint);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(tileRadius(size)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tintTop(tint), tint],
        ),
        boxShadow: tileShadows(tint, dark: tokens.isDark),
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
    );
  }
}

/// Light themes: `0 8 24 tintShadow@14%` + `0 2 6 tintShadow@10%`.
/// Dark theme: shadows replaced by a faint glow of the lightened tint.
List<BoxShadow> tileShadows(Color tint, {required bool dark}) {
  if (dark) {
    final glow = shiftLightness(tint, 0.15);
    return [BoxShadow(color: glow.withValues(alpha: 0.22), blurRadius: 14)];
  }
  final shadow = tintShadow(tint);
  return [
    BoxShadow(
      color: shadow.withValues(alpha: 0.14),
      offset: const Offset(0, 8),
      blurRadius: 24,
    ),
    BoxShadow(
      color: shadow.withValues(alpha: 0.10),
      offset: const Offset(0, 2),
      blurRadius: 6,
    ),
  ];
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
