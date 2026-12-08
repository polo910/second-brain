import '../data/tile.dart';
import '../l10n/app_localizations.dart';
import 'block_data.dart';
import 'blocks.dart';

/// Screen reader label of a tile (spec 5.4): title, attention, status and
/// numbers, e.g. "Siłownia. Dziś odpoczynek. 3 z 5". Lists are not part
/// of it; their rows are separate checkable controls (the slider is a
/// separate control too, but its value is read here as well). The tile panel
/// leaves out the title, which its header already reads.
String tileSemanticLabel({
  required Tile tile,
  required List<BlockData?> data,
  required DateTime now,
  required AppLocalizations l10n,
  bool withTitle = true,
}) {
  final aiVisible = tile.aiTextVisibleAt(now);
  final parts = <String>[
    if (withTitle) tile.title,
    if (tile.attention != TileAttention.calm) l10n.tileAttention,
  ];
  for (var i = 0; i < tile.blocks.length; i++) {
    final block = tile.blocks[i];
    final d = i < data.length ? data[i] : null;
    switch (block.type) {
      case BlockType.status:
        if (aiVisible && tile.statusText != null) parts.add(tile.statusText!);
      case BlockType.nextUp:
        if (aiVisible &&
            tile.nextUp != null &&
            !nextUpDone(tile.nextUp!, data)) {
          parts.add(nextUpText(l10n, tile.nextUp!));
        }
      case BlockType.progress:
        if (d is ProgressData) {
          parts.add(progressText(l10n, d, drop: block.variant == 'drop'));
        }
      case BlockType.countdown:
        if (d is CountdownData) parts.add(countdownText(l10n, d, now));
      case BlockType.chart:
        if (d is MetricSeriesData) {
          parts.add(
            block.variant == 'week_bars'
                ? '${d.label}: ${l10n.weekBarsDays(activeDays(d))}'
                : chartSemanticText(l10n, d),
          );
        }
      case BlockType.slider:
        // The slider is its own control too; the tile still reads today's
        // number (spec 5.4).
        if (d is SliderData && d.value != null) {
          parts.add('${block.label ?? ''}: ${formatValue(d.value!, null)}');
        }
      case BlockType.stat:
        if (d is StatData) {
          if (statSemanticText(l10n, d, block.variant) case final t?) {
            parts.add(t);
          }
        }
      default:
        break;
    }
  }
  return parts
      .map((p) => p.trim().replaceAll(RegExp(r'[.!?…]+$'), ''))
      .where((p) => p.isNotEmpty)
      .join('. ');
}
