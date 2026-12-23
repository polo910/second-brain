import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/tile.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../../theme/radii.dart';
import '../../theme/tokens.dart';
import '../../tiles/block_data.dart';
import '../../tiles/blocks.dart';
import '../../tiles/icons.dart';
import '../../tiles/tile_semantics.dart';
import '../dashboard/block_values.dart';
import '../dashboard/dashboard_screen.dart';
import '../dashboard/reorder.dart';
import '../local_mode/calendar_today.dart';
import '../local_mode/entry_form.dart';
import '../local_mode/manual_entry.dart';
import '../local_mode/tile_forms.dart';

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
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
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
/// [title] and [label] default to "Zmień nazwę" and "Nazwa".
Future<String?> askForName(
  BuildContext context,
  String current, {
  String? title,
  String? label,
}) async {
  final result = await showDialog<String>(
    context: context,
    builder: (context) =>
        _NameDialog(initial: current, title: title, label: label),
  );
  final trimmed = result?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial, this.title, this.label});
  final String initial;
  final String? title;
  final String? label;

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
      title: Text(widget.title ?? l10n.tileRename),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(labelText: widget.label ?? l10n.nameLabel),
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

/// Deletes the measurements behind a chart point, with a 6 s undo (4.6).
Future<void> _deletePoint(
  BuildContext context,
  WidgetRef ref,
  SeriesPoint point,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final undo = await ref
      .read(entryActionsProvider)
      .deleteMeasurements(point.entryIds);
  if (undo == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: undoDuration,
        content: Text(l10n.chartPointDeleted),
        action: SnackBarAction(label: l10n.undo, onPressed: undo),
      ),
    );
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
    final values = ref.watch(blockDataProvider)[tileId] ?? const [];
    final now = ref.watch(clockProvider)();
    // Everything except list blocks (their entries are the rows below):
    // status, next_up, progress, charts, stats, countdown, slider.
    final blocks = [
      for (final (i, block) in tile.blocks.indexed)
        if (block.type != BlockType.checklist && block.type != BlockType.chips)
          ?buildBlock(
            tile: tile,
            block: block,
            size: TileSize.large,
            pickPoints: true,
            onDeletePoint: (context, point) =>
                _deletePoint(context, ref, point),
            now: now,
            data: i < values.length ? values[i] : null,
            tileData: values,
            onSlide: (value) =>
                ref.read(entryActionsProvider).setSlider(tile, block, value),
          ),
    ];
    final entries = ref.read(entryActionsProvider).entriesOf(tileId);
    final open = entries.where((e) => !e.$2.done).toList();
    final done = entries.where((e) => e.$2.done).toList();

    // Own messenger so undo bars show above the sheet.
    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ListView(
          // Edge to edge: the last row scrolls above the navigation bar.
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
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
            // Blocks are hand-drawn and hidden from screen readers one by
            // one; this reads their status, numbers and chart text (5.4).
            if (blocks.isNotEmpty)
              Semantics(
                container: true,
                label: tileSemanticLabel(
                  tile: tile,
                  data: values,
                  now: now,
                  l10n: l10n,
                  withTitle: false,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final b in blocks)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: b,
                      ),
                  ],
                ),
              ),
            _AddEntryButton(tile: tile),
            // Only when there is really nothing to show.
            if (entries.isEmpty && blocks.isEmpty)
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
            if (tile.key == 'today') const CalendarToday(),
          ],
        ),
      ),
    );
  }
}

/// "Dodaj" in local mode; signed in, the AI adds entries.
class _AddEntryButton extends ConsumerWidget {
  const _AddEntryButton({required this.tile});
  final Tile tile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = entryKindFor(tile);
    if (ref.watch(manualEntryProvider) == null || kind == null) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: FilledButton.icon(
          key: const Key('add-entry'),
          icon: const Icon(AppIcons.plus, size: 18),
          label: Text(AppLocalizations.of(context).entryAdd),
          onPressed: () => addEntry(context, kind: kind, tile: tile),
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
        borderRadius: BorderRadius.circular(AppRadii.handle),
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
            // A very long title does not push the panel content away (30.2).
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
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
                            color: tokens.swatchOutline(
                              selected: t == tile.tint,
                            ),
                            width: t == tile.tint ? 3 : 1.5,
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
    final manual = ref.watch(manualEntryProvider) != null;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        // Chat with this tile in context (4.6); opens over the sheet.
        if (!manual)
          OutlinedButton(
            onPressed: () => openChat(context, ref, tileId: tile.id),
            child: Text(l10n.tileAskAi),
          ),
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
            unawaited(
              Future.microtask(
                () => messenger?.showSnackBar(
                  SnackBar(
                    duration: undoDuration,
                    content: Text(l10n.tileHidden(tile.title)),
                    action: SnackBarAction(
                      label: l10n.undo,
                      onPressed: () =>
                          notifier.setTileState(tile.id, tile.state),
                    ),
                  ),
                ),
              ),
            );
          },
          child: Text(l10n.tileHide),
        ),
        if (manual && !isFixedTile(tile))
          TextButton(
            onPressed: () async {
              final nav = Navigator.of(context);
              if (await confirmDeleteTile(context, ref, tile)) nav.pop();
            },
            child: Text(l10n.tileDelete),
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

  EntryActions _actions(WidgetRef ref) => ref.read(entryActionsProvider);

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final undo = await _actions(ref).delete(tile.id, blockIndex, entry);
    if (undo == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: undoDuration,
          content: Text(l10n.entryDeleted(entry.label)),
          action: SnackBarAction(label: l10n.undo, onPressed: undo),
        ),
      );
  }

  Future<void> _menu(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final table = EntryActions.tableOf(entry);
    final editable =
        ref.read(manualEntryProvider) != null &&
        const {'items', 'routines', 'events'}.contains(table);
    final action = await showModalBottomSheet<String>(
      context: context,
      // Scrolls when large text makes it taller than the sheet (5.4).
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (editable)
                ListTile(
                  title: Text(l10n.entryEdit),
                  onTap: () => Navigator.pop(context, 'edit'),
                ),
              ListTile(
                title: Text(l10n.entryRename),
                onTap: () => Navigator.pop(context, 'rename'),
              ),
              // Pantry products belong to the pantry, not to a tile.
              if (entry.source != EntrySource.pantry)
                ListTile(
                  title: Text(l10n.entryMove),
                  onTap: () => Navigator.pop(context, 'move'),
                ),
              // Only items have a due date (routines and events have their
              // own schedule); demo entries are not items.
              if (entry.source == EntrySource.item) ...[
                ListTile(
                  title: Text(l10n.entryDue),
                  onTap: () => Navigator.pop(context, 'due'),
                ),
                ListTile(
                  title: Text(l10n.entryNoDue),
                  onTap: () => Navigator.pop(context, 'no-due'),
                ),
              ],
              ListTile(
                title: Text(l10n.entryDelete),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    switch (action) {
      case 'edit':
        await editEntry(context, ref, table!, entry.id);
      case 'rename':
        final name = await askForName(context, entry.label);
        if (name != null) {
          await _actions(ref).rename(tile.id, blockIndex, entry, name);
        }
      case 'move':
        final targets = _actions(ref).moveTargets(tile.id, entry);
        final to = await showModalBottomSheet<String>(
          context: context,
          builder: (context) => SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (targets.isEmpty)
                    ListTile(title: Text(l10n.entryMoveNone)),
                  for (final t in targets)
                    ListTile(
                      leading: Icon(tileIcon(t.icon)),
                      title: Text(t.title),
                      onTap: () => Navigator.pop(context, t.id),
                    ),
                ],
              ),
            ),
          ),
        );
        if (to != null) {
          await _actions(ref).move(tile.id, blockIndex, entry, to);
        }
      case 'due':
        final now = ref.read(clockProvider)();
        final today = DateTime(now.year, now.month, now.day);
        final day = await showDatePicker(
          context: context,
          initialDate: today,
          firstDate: DateTime(today.year - 1),
          lastDate: DateTime(today.year + 5),
        );
        if (day != null) await _actions(ref).setDue(entry, day);
      case 'no-due':
        await _actions(ref).setDue(entry, null);
      case 'delete':
        if (context.mounted) unawaited(_delete(context, ref));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // One screen reader node: label, check, tap, long press (menu) and
    // swipe (delete) together; otherwise the swipe and long press sit on
    // an unlabeled node of their own (5.4).
    return MergeSemantics(
      child: Dismissible(
        key: ValueKey('entry-${entry.id}'),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => _delete(context, ref),
        child: GestureDetector(
          onLongPress: () => _menu(context, ref),
          child: ChecklistRow(
            entry: entry,
            onTap: () => _actions(ref).toggle(tile.id, blockIndex, entry),
          ),
        ),
      ),
    );
  }
}
