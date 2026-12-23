import 'dart:async';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/auth_service.dart';
import '../../data/local_db.dart';
import '../../data/prefs.dart';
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

/// Longest entry `quick_add` takes, in UTF-16 code units (quick_add.ts).
const quickAddTextMax = 2000;

/// [text] cut to [max] UTF-16 code units between characters as people
/// see them (never inside an emoji). The server counts code units, the
/// app's text fields count characters.
String fitCodeUnits(String text, int max) {
  if (text.length <= max) return text;
  final out = StringBuffer();
  for (final c in text.characters) {
    if (out.length + c.length > max) break;
    out.write(c);
  }
  return out.toString();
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
    final t = fitCodeUnits(text.trim(), quickAddTextMax);
    final db = ref.read(localDbProvider);
    final userId = ref.read(authUserProvider).value?.id;
    if (t.isEmpty || db == null || userId == null) return null;

    final api = ref.read(quickAddApiProvider);
    if (api != null) {
      try {
        final res = await api.add(_uuid.v4(), t);
        _sync();
        unawaited(retryPending()); // the server answers again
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
    final id = (await saveLocally(t))!;
    return QuickOutcome(
      tileTitles: const [],
      // Without an AI (local mode) nothing sorts it by itself.
      later: !ref.read(localModeProvider),
      undo: () async {
        await db.softDelete('items', id);
        _sync();
      },
    );
  }

  /// Saves [text] as a local `inbox` item, queued for the server and for
  /// [retryPending] (also used by the chat without network, spec 1 pkt 6).
  /// Returns its id, or null without a database or account.
  Future<String?> saveLocally(String text) async {
    final t = fitCodeUnits(text.trim(), quickAddTextMax);
    final db = ref.read(localDbProvider);
    final userId = ref.read(authUserProvider).value?.id;
    if (t.isEmpty || db == null || userId == null) return null;
    final id = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    // One line for the title; the full text stays in details.
    final line = t.replaceAll(RegExp(r'\s+'), ' ');
    // Counted as people see characters: an emoji is never cut in half.
    final chars = line.characters;
    final title = chars.length > 80
        ? '${chars.take(79).toString().trimRight()}…'
        : line;
    await db.insertRow('items', {
      'id': id,
      'user_id': userId,
      'kind': 'inbox',
      'title': title,
      'details': title == t ? null : t,
      'priority': 2,
      'resurface_count': 0,
      'created_at': now,
      'updated_at': now,
    });
    await _remember(id);
    _sync();
    return id;
  }

  /// Ids of entries saved locally because the server could not be used;
  /// [retryPending] sends them once the connection is back (spec 2 B).
  static const pendingKey = 'quick_add_pending';

  Future<void> _remember(String id) async {
    final prefs = ref.read(prefsProvider);
    if (prefs == null) return; // then maintenance sorts it on the server
    // Local mode: the user sorts the inbox by hand, nothing to retry.
    if (ref.read(localModeProvider)) return;
    await prefs.setStringList(pendingKey, [
      ...?prefs.getStringList(pendingKey),
      id,
    ]);
  }

  /// Sends entries saved offline to `quick_add` (the entry id is the
  /// `client_msg_id`, so a retry does not save twice). After any server
  /// answer the local `inbox` row is soft-deleted: the server has the text,
  /// sorted or as its own `inbox` item. Stops at the first failure and keeps
  /// the rest. Returns how many were sent. Overlapping calls (the 30 s check,
  /// a return to the app, a new entry) share one run, so on a slow network
  /// nothing is sent twice and the waiting list is not written over.
  Future<int> retryPending() =>
      _retrying ??= _retryPending().whenComplete(() => _retrying = null);
  Future<int>? _retrying;

  Future<int> _retryPending() async {
    final prefs = ref.read(prefsProvider);
    final db = ref.read(localDbProvider);
    final api = ref.read(quickAddApiProvider);
    if (prefs == null || db == null || api == null) return 0;
    final left = [...?prefs.getStringList(pendingKey)];
    var sent = 0;
    while (left.isNotEmpty) {
      final id = left.first;
      final row = await db
          .customSelect(
            'SELECT title, details FROM items '
            "WHERE id = ? AND kind = 'inbox' AND deleted_at IS NULL",
            variables: [Variable.withString(id)],
          )
          .getSingleOrNull();
      if (row != null) {
        final text = fitCodeUnits(
          row.readNullable<String>('details') ?? row.read<String>('title'),
          quickAddTextMax,
        );
        try {
          await api.add(id, text);
        } on QuickAddUnavailable {
          break;
        }
        await db.softDelete('items', id);
        sent++;
      }
      left.removeAt(0); // sent, undone or sorted elsewhere
      // Only this id: entries saved meanwhile stay on the list.
      await prefs.setStringList(
        pendingKey,
        [...?prefs.getStringList(pendingKey)]..remove(id),
      );
    }
    if (sent > 0) _sync();
    return sent;
  }

  /// Sends what waits offline — queued changes (check-offs, edits) and
  /// entries from "Wrzuć coś…" — once the connection is back, also while
  /// the app stays open (spec 2 B, 3 "synchronizacja po połączeniu").
  /// Does nothing (no network call) when nothing waits; returns whether
  /// something did.
  Future<bool> retryQueued() async {
    final db = ref.read(localDbProvider);
    if (db == null) return false;
    final pending = ref.read(prefsProvider)?.getStringList(pendingKey);
    final queued = (await db.pendingOutbox()).isNotEmpty;
    if (!queued && (pending == null || pending.isEmpty)) return false;
    // Entries first: sending one soft-deletes its local row, which the
    // sync then pushes together with the rest of the queue.
    await retryPending();
    await ref.read(syncServiceProvider)?.syncNow();
    return true;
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
