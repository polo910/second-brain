import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/auth_service.dart';
import '../../data/local_db.dart';
import '../../data/quick_add_api.dart';
import '../../data/sync.dart';

/// What the "Dodano do: … · Cofnij" bar shows after an entry.
class QuickOutcome {
  const QuickOutcome({
    required this.tileTitles,
    required this.later,
    required this.undo,
  });

  /// Tiles the entry went to (empty: saved without a tile).
  final List<String> tileTitles;

  /// Saved unsorted (`inbox`): sorted later, also when offline.
  final bool later;

  /// Undoes the whole entry (spec 4.6).
  final Future<void> Function() undo;
}

/// "Wrzuć coś…" (spec 8.2, 4.6): sends the entry to `quick_add`; without
/// a usable server it is saved locally as `inbox` and queued (8.6), so
/// the text is never lost.
class QuickAdd {
  QuickAdd(this.ref);

  final Ref ref;
  static const _uuid = Uuid();

  /// Null for an empty entry or in demo mode without a database.
  Future<QuickOutcome?> submit(String text) async {
    final t = text.trim();
    final db = ref.read(localDbProvider);
    final userId = ref.read(authUserProvider).value?.id;
    if (t.isEmpty || db == null || userId == null) return null;

    final api = ref.read(quickAddApiProvider);
    if (api != null) {
      try {
        final res = await api.add(_uuid.v4(), t);
        _sync();
        return QuickOutcome(
          tileTitles: [
            ...{for (final s in res.saved) ?s.tileTitle},
          ],
          later: res.fallback,
          undo: () => _undoServer(db, res),
        );
      } on QuickAddUnavailable {
        // Fall through to the local inbox.
      }
    }
    final id = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insertRow('items', {
      'id': id,
      'user_id': userId,
      'kind': 'inbox',
      'title': t.length > 80 ? '${t.substring(0, 79).trimRight()}…' : t,
      'details': t.length > 80 ? t : null,
      'priority': 2,
      'resurface_count': 0,
      'created_at': now,
      'updated_at': now,
    });
    _sync();
    return QuickOutcome(
      tileTitles: const [],
      later: true,
      undo: () async {
        await db.softDelete('items', id);
        _sync();
      },
    );
  }

  /// Soft-deletes what the server created; a tile made just for this
  /// entry is hidden (tiles have no `deleted_at`).
  Future<void> _undoServer(LocalDb db, QuickResult res) async {
    final saved = {for (final s in res.saved) s.id: s.table};
    for (final id in res.undoIds) {
      final table = saved[id];
      if (table != null) {
        await db.softDelete(table, id);
      } else {
        await db.patchRow('tiles', id, {'state': 'archived'});
      }
    }
    _sync();
  }

  void _sync() => unawaited(ref.read(syncServiceProvider)?.syncNow());
}

final quickAddProvider = Provider<QuickAdd>(QuickAdd.new);
