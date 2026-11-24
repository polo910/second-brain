import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/tile.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../tiles/block_data.dart';
import '../../tiles/blocks.dart';
import '../../tiles/icons.dart';
import '../dashboard/dashboard_screen.dart';
import '../dashboard/reorder.dart';
import '../dashboard/sample_tiles.dart';

/// How long the undo bar stays (spec 4.6).
const undoDuration = Duration(seconds: 6);

/// Opens the tile view as a panel from the bottom (spec 4.6).
Future<void> openTileDetail(BuildContext context, String tileId) {
  final tokens = AppColors.of(context);
  final dashboardMessenger = ScaffoldMessenger.maybeOf(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: tokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.88,
      child: TileDetailSheet(
        tileId: tileId,
        dashboardMessenger: dashboardMessenger,
      ),
    ),
  );
}

String tintName(AppLocalizations l10n, TileTint t) => switch (t) {
  TileTint.blush => l10n.tintBlush,
  TileTint.lavender => l10n.tintLavender,
  TileTint.sky => l10n.tintSky,
  TileTint.sand => l10n.tintSand,
  TileTint.mint => l10n.tintMint,
  TileTint.cloud => l10n.tintCloud,
};

/// Asks for a new name; returns null when cancelled or empty.
Future<String?> askForName(BuildContext context, String current) async {
  final result = await showDialog<String>(
    context: context,
    builder: (context) => _NameDialog(initial: current),
  );
  final trimmed = result?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.tileRename),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(labelText: l10n.nameLabel),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

class TileDetailSheet extends ConsumerWidget {
  const TileDetailSheet({
    super.key,
    required this.tileId,
    this.dashboardMessenger,
  });

  final String tileId;

  /// Shows the undo bar after hiding the tile, when this sheet is gone.
  final ScaffoldMessengerState? dashboardMessenger;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tiles = ref.watch(dashboardTilesProvider);
    final tile = tiles.where((t) => t.id == tileId).firstOrNull;
    if (tile == null) return const SizedBox.shrink();
    ref.watch(sampleBlockDataProvider);
    final entries = ref
        .read(sampleBlockDataProvider.notifier)
        .entriesOf(tileId);
    final open = entries.where((e) => !e.$2.done).toList();
    final done = entries.where((e) => e.$2.done).toList();

    // Own messenger so undo bars show above the sheet.
    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            const _Grabber(),
            _Header(tile: tile),
            const SizedBox(height: 16),
            _TintPicker(tile: tile),
            const SizedBox(height: 12),
            _SizePicker(tile: tile),
            const SizedBox(height: 12),
            _MoveButtons(
              tile: tile,
              tiles: tiles,
              dashboardMessenger: dashboardMessenger,
            ),
            const SizedBox(height: 16),
            if (entries.isEmpty)
              Text(
                l10n.tileEmpty,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            for (final (block, e) in open)
              _EntryRow(tile: tile, blockIndex: block, entry: e),
            if (done.isNotEmpty)
              ExpansionTile(
                key: const Key('done-section'),
                tilePadding: EdgeInsets.zero,
                title: Text(
                  l10n.tileDone(done.length),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                children: [
                  for (final (block, e) in done)
                    _EntryRow(tile: tile, blockIndex: block, entry: e),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Grabber extends StatelessWidget {
  const _Grabber();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 40,
      height: 4,
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.of(context).textMuted.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

class _Header extends ConsumerWidget {
  const _Header({required this.tile});
  final Tile tile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    return Row(
      children: [
        Icon(tileIcon(tile.icon), color: tokens.text, size: 26),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            tile.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        IconButton(
          tooltip: l10n.tileRename,
          icon: Icon(tileIcons['pencil'], color: tokens.accentStrong),
          onPressed: () async {
            final name = await askForName(context, tile.title);
            if (name != null) {
              ref.read(dashboardTilesProvider.notifier).rename(tile.id, name);
            }
          },
        ),
      ],
    );
  }
}

class _TintPicker extends ConsumerWidget {
  const _TintPicker({required this.tile});
  final Tile tile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.tileTint, style: Theme.of(context).textTheme.labelLarge),
        Wrap(
          children: [
            for (final t in TileTint.values)
              Semantics(
                button: true,
                selected: t == tile.tint,
                label: tintName(l10n, t),
                excludeSemantics: true,
                child: InkResponse(
                  key: Key('tint-${t.name}'),
                  onTap: () => ref
                      .read(dashboardTilesProvider.notifier)
                      .setTint(tile.id, t),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: tokens.tint(t),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: t == tile.tint
                                ? tokens.accentStrong
                                : tokens.textMuted.withValues(alpha: 0.25),
                            width: t == tile.tint ? 3 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _SizePicker extends ConsumerWidget {
  const _SizePicker({required this.tile});
  final Tile tile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.tileSize, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 6),
        SegmentedButton<TileSize>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: TileSize.small,
              label: Text(l10n.tileSizeSmall),
            ),
            ButtonSegment(
              value: TileSize.medium,
              label: Text(l10n.tileSizeMedium),
            ),
            ButtonSegment(
              value: TileSize.large,
              label: Text(l10n.tileSizeLarge),
            ),
          ],
          selected: {tile.size},
          onSelectionChanged: (s) => ref
              .read(dashboardTilesProvider.notifier)
              .setSize(tile.id, s.first),
        ),
      ],
    );
  }
}

class _MoveButtons extends ConsumerWidget {
  const _MoveButtons({
    required this.tile,
    required this.tiles,
    this.dashboardMessenger,
  });
  final Tile tile;
  final List<Tile> tiles;
  final ScaffoldMessengerState? dashboardMessenger;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dashboardTilesProvider.notifier);
    final order = draggableOrder(tiles);
    final i = order.indexOf(tile.id);
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        OutlinedButton(
          onPressed: i > 0 ? () => notifier.moveBy(tile.id, -1) : null,
          child: Text(l10n.tileMoveUp),
        ),
        OutlinedButton(
          onPressed: i >= 0 && i < order.length - 1
              ? () => notifier.moveBy(tile.id, 1)
              : null,
          child: Text(l10n.tileMoveDown),
        ),
        TextButton(
          onPressed: () {
            notifier.setTileState(tile.id, TileState.archived);
            final messenger = dashboardMessenger;
            Navigator.pop(context);
            // Undo bar on the dashboard, below the closed sheet.
            Future.microtask(
              () => messenger?.showSnackBar(
                SnackBar(
                  duration: undoDuration,
                  content: Text(l10n.tileHidden(tile.title)),
                  action: SnackBarAction(
                    label: l10n.undo,
                    onPressed: () => notifier.setTileState(tile.id, tile.state),
                  ),
                ),
              ),
            );
          },
          child: Text(l10n.tileHide),
        ),
      ],
    );
  }
}

class _EntryRow extends ConsumerWidget {
  const _EntryRow({
    required this.tile,
    required this.blockIndex,
    required this.entry,
  });

  final Tile tile;
  final int blockIndex;
  final ListEntry entry;

  SampleBlockData _data(WidgetRef ref) =>
      ref.read(sampleBlockDataProvider.notifier);

  void _delete(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final removed = _data(ref).remove(tile.id, blockIndex, entry.id);
    if (removed == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: undoDuration,
          content: Text(l10n.entryDeleted(entry.label)),
          action: SnackBarAction(
            label: l10n.undo,
            onPressed: () =>
                _data(ref).insert(tile.id, blockIndex, removed.$1, removed.$2),
          ),
        ),
      );
  }

  Future<void> _menu(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(l10n.entryRename),
              onTap: () => Navigator.pop(context, 'rename'),
            ),
            ListTile(
              title: Text(l10n.entryMove),
              onTap: () => Navigator.pop(context, 'move'),
            ),
            ListTile(
              title: Text(l10n.entryDelete),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    switch (action) {
      case 'rename':
        final name = await askForName(context, entry.label);
        if (name != null) {
          _data(ref).rename(tile.id, blockIndex, entry.id, name);
        }
      case 'move':
        final targets = [
          for (final t in ref.read(dashboardTilesProvider))
            if (t.id != tile.id &&
                t.state != TileState.archived &&
                _data(ref).listBlockOf(t.id) != null)
              t,
        ];
        final to = await showModalBottomSheet<String>(
          context: context,
          builder: (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final t in targets)
                  ListTile(
                    leading: Icon(tileIcon(t.icon)),
                    title: Text(t.title),
                    onTap: () => Navigator.pop(context, t.id),
                  ),
              ],
            ),
          ),
        );
        if (to != null) _data(ref).move(tile.id, blockIndex, entry.id, to);
      case 'delete':
        if (context.mounted) _delete(context, ref);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Dismissible(
      key: ValueKey('entry-${entry.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _delete(context, ref),
      child: GestureDetector(
        onLongPress: () => _menu(context, ref),
        child: ChecklistRow(
          entry: entry,
          onTap: () => _data(ref).toggle(tile.id, blockIndex, entry.id),
        ),
      ),
    );
  }
}
