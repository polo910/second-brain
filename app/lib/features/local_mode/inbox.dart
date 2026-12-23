import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/local_db.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../tile_detail/tile_detail_sheet.dart' show undoDuration;
import 'entry_form.dart';
import 'manual_entry.dart';

/// "Skrzynka: 3" under the quick-add field; hidden while there is nothing
/// to sort (and outside local mode).
class InboxButton extends ConsumerWidget {
  const InboxButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(inboxProvider).value?.length ?? 0;
    if (count == 0) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: OutlinedButton.icon(
          key: const Key('inbox-button'),
          icon: const Icon(Icons.inbox_outlined, size: 20),
          label: Text(AppLocalizations.of(context).inboxCount(count)),
          onPressed: () => showFormSheet<void>(context, const InboxSheet()),
        ),
      ),
    );
  }
}

/// Unsorted entries; a tap decides what an entry is, a swipe deletes it.
class InboxSheet extends ConsumerWidget {
  const InboxSheet({super.key});

  Future<void> _delete(BuildContext context, WidgetRef ref, Item item) async {
    final db = ref.read(localDbProvider);
    if (db == null) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await db.softDelete('items', item.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: undoDuration,
          content: Text(l10n.entryDeleted(item.title)),
          action: SnackBarAction(
            label: l10n.undo,
            onPressed: () =>
                db.patchRow('items', item.id, {'deleted_at': null}),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final muted = AppColors.of(context).textMuted;
    final items = ref.watch(inboxProvider).value ?? const <Item>[];
    return FractionallySizedBox(
      heightFactor: 0.8,
      // Own messenger, so the undo bars show above the sheet.
      child: ScaffoldMessenger(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Builder(
            builder: (context) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                Text(l10n.inboxTitle, style: text.headlineSmall),
                const SizedBox(height: 8),
                Text(
                  items.isEmpty ? l10n.inboxEmpty : l10n.inboxIntro,
                  style: text.bodyMedium!.copyWith(color: muted),
                ),
                for (final item in items)
                  Dismissible(
                    key: ValueKey(item.id),
                    direction: DismissDirection.endToStart,
                    onDismissed: (_) => _delete(context, ref, item),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(item.title, style: text.bodyMedium),
                      subtitle: item.details == null
                          ? null
                          : Text(
                              item.details!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                      trailing: IconButton(
                        tooltip: l10n.entryDelete,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(context, ref, item),
                      ),
                      onTap: () => addEntry(context, inbox: item),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
