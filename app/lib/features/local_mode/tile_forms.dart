import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/tile.dart';
import '../../l10n/app_localizations.dart';
import '../../tiles/icons.dart';
import '../dashboard/dashboard_screen.dart';
import 'entry_form.dart';
import 'manual_entry.dart';

/// Under the tiles: "Dodaj kafelek" and the hidden ones. Nothing outside
/// local mode, where the AI makes the tiles.
class TileActions extends ConsumerWidget {
  const TileActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(manualEntryProvider) == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final hidden = ref
        .watch(dashboardTilesProvider)
        .where((t) => t.state == TileState.archived)
        .length;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        children: [
          OutlinedButton.icon(
            key: const Key('add-tile'),
            icon: const Icon(AppIcons.plus, size: 18),
            label: Text(l10n.tileAdd),
            onPressed: () => showFormSheet<void>(context, const TileForm()),
          ),
          if (hidden > 0)
            TextButton(
              onPressed: () =>
                  showFormSheet<void>(context, const HiddenTiles()),
              child: Text(l10n.tileHiddenCount(hidden)),
            ),
        ],
      ),
    );
  }
}

/// A new tile: what is on it, then its name (and unit).
class TileForm extends ConsumerStatefulWidget {
  const TileForm({super.key});

  @override
  ConsumerState<TileForm> createState() => _TileFormState();
}

class _TileFormState extends ConsumerState<TileForm> {
  final _name = TextEditingController();
  final _unit = TextEditingController();
  TileTemplate? _template;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    super.dispose();
  }

  void _pick(TileTemplate t) => setState(() {
    _template = t;
    // A measurement needs its own name ("Waga"), the rest has a good one.
    final named = t != TileTemplate.metric && t != TileTemplate.slider;
    _name.text = named ? templateName(AppLocalizations.of(context), t) : '';
  });

  Future<void> _save() async {
    final template = _template;
    final name = _name.text.trim();
    final entry = ref.read(manualEntryProvider);
    if (template == null || name.isEmpty || entry == null || _saving) return;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).localSaveFailed;
    setState(() => _saving = true);
    try {
      final unit = _unit.text.trim();
      await entry.addTile(template, name, unit: unit.isEmpty ? null : unit);
      nav.pop();
    } on Object {
      if (mounted) setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final template = _template;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.tileAdd, style: text.titleMedium),
          const SizedBox(height: 12),
          if (template == null) ...[
            Text(l10n.tileAddKind, style: text.bodyMedium),
            for (final t in TileTemplate.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(tileIcon(templateLook(t).$1)),
                title: Text(templateName(l10n, t), style: text.bodyMedium),
                onTap: () => _pick(t),
              ),
          ] else ...[
            TextField(
              key: const Key('tile-name'),
              controller: _name,
              autofocus: true,
              maxLength: 40,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.nameLabel,
                counterText: '',
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _save(),
            ),
            if (template == TileTemplate.metric)
              TextField(
                key: const Key('tile-unit'),
                controller: _unit,
                maxLength: 12,
                decoration: InputDecoration(
                  labelText: l10n.fieldUnit,
                  counterText: '',
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _name.text.trim().isEmpty || _saving ? null : _save,
              child: Text(l10n.save),
            ),
          ],
        ],
      ),
    );
  }
}

/// Hidden tiles: show again or delete for good.
class HiddenTiles extends ConsumerWidget {
  const HiddenTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final hidden = [
      for (final t in ref.watch(dashboardTilesProvider))
        if (t.state == TileState.archived) t,
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.tileHiddenTitle, style: text.titleMedium),
          const SizedBox(height: 8),
          if (hidden.isEmpty) Text(l10n.tileEmpty, style: text.bodyMedium),
          for (final t in hidden)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(tileIcon(t.icon)),
              title: Text(t.title, style: text.bodyMedium),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => ref
                        .read(dashboardTilesProvider.notifier)
                        .setTileState(t.id, TileState.active),
                    child: Text(l10n.tileShow),
                  ),
                  if (!isFixedTile(t))
                    IconButton(
                      tooltip: l10n.tileDelete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => confirmDeleteTile(context, ref, t),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// "Na dziś" and "Bare minimum" can be hidden, not deleted (every account
/// has them, as in `tools.ts`).
bool isFixedTile(Tile t) => t.key == 'today' || t.key == 'bare_minimum';

/// Asks, says what goes away too, then deletes. True when deleted.
Future<bool> confirmDeleteTile(
  BuildContext context,
  WidgetRef ref,
  Tile tile,
) async {
  final entry = ref.read(manualEntryProvider);
  if (entry == null) return false;
  final count = await entry.contentsOf(tile.id);
  if (!context.mounted) return false;
  final l10n = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.tileDeleteTitle(tile.title)),
      content: Text(l10n.tileDeleteBody(count)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.tileDelete),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  await entry.deleteTile(tile.id);
  return true;
}
