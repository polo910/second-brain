import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'auth_service.dart';
import 'local_db.dart';
import 'local_import.dart' show noteRefusedChange;

/// Server side of the sync. One small interface so tests can fake it.
abstract class RemoteStore {
  /// Rows of [table] changed at or after [since] (null = all), oldest
  /// first, at most [limit].
  Future<List<Map<String, dynamic>>> changedSince(
    String table,
    String cursorColumn,
    String? since, {
    required int limit,
  });

  /// Insert or update whole rows by id.
  Future<void> upsert(String table, Map<String, dynamic> row);

  /// Update only the given columns of the row with [id].
  Future<void> patch(String table, String id, Map<String, dynamic> columns);

  /// Call a database function (e.g. `reorder_tiles`).
  Future<void> rpc(String function, Map<String, dynamic> args);

  /// Delete a row by id (only `routine_logs`, which has no soft delete).
  Future<void> delete(String table, String id);
}

class SupabaseRemoteStore implements RemoteStore {
  sb.SupabaseClient get _client => sb.Supabase.instance.client;

  @override
  Future<List<Map<String, dynamic>>> changedSince(
    String table,
    String cursorColumn,
    String? since, {
    required int limit,
  }) async {
    var query = _client.from(table).select();
    if (since != null) query = query.gte(cursorColumn, since);
    final rows = await query.order(cursorColumn).limit(limit);
    return rows.cast<Map<String, dynamic>>();
  }

  @override
  Future<void> upsert(String table, Map<String, dynamic> row) =>
      _client.from(table).upsert(row, onConflict: 'id');

  @override
  Future<void> patch(String table, String id, Map<String, dynamic> columns) =>
      _client.from(table).update(columns).eq('id', id);

  @override
  Future<void> rpc(String function, Map<String, dynamic> args) =>
      _client.rpc(function, params: args);

  @override
  Future<void> delete(String table, String id) =>
      _client.from(table).delete().eq('id', id);
}

/// Tables copied to the phone and the column that orders their changes.
/// routine_logs has no updated_at in 9.2, so it follows done_at.
const syncedTables = <String, String>{
  'profiles': 'updated_at',
  'tiles': 'updated_at',
  'items': 'updated_at',
  'routines': 'updated_at',
  'routine_logs': 'done_at',
  'events': 'updated_at',
  'metrics': 'updated_at',
  'metric_entries': 'updated_at',
  'pantry_items': 'updated_at',
};

/// Rows pulled per request.
const syncPageSize = 1000;

/// A change the server refused this many times (a constraint, RLS or a
/// bad payload, never a network error) is dropped so it does not block
/// every later change in the outbox forever.
const maxRejectedAttempts = 5;

/// The server answered and refused the change: retrying will not help.
/// Network errors and unknown failures count as offline.
bool isRejection(Object e) =>
    e is FormatException ||
    (e is sb.PostgrestException &&
        (e.code?.startsWith(RegExp('2[23]|42')) ?? false));

/// Offline-first sync (spec 8.6): local writes go to the outbox and are
/// pushed when possible (idempotent by id); changes are pulled by their
/// timestamp; the newer `updated_at` wins.
class SyncService {
  SyncService(this.db, this.remote, {this.pageSize = syncPageSize});

  final LocalDb db;
  final RemoteStore remote;
  final int pageSize;
  Future<void>? _running;

  /// Sends queued changes in order. Stops at the first failure (offline)
  /// and keeps the rest for the next try. Returns how many were sent.
  Future<int> push() async {
    var sent = 0;
    for (final entry in await db.pendingOutbox()) {
      try {
        final payload = jsonDecode(entry.payload) as Map<String, dynamic>;
        switch (entry.op) {
          case 'upsert':
            await remote.upsert(entry.target, payload);
          case 'rpc':
            await remote.rpc(entry.target, payload);
          case 'delete':
            await remote.delete(entry.target, entry.rowId);
          default:
            await remote.patch(entry.target, entry.rowId, payload);
        }
      } on Object catch (e) {
        debugPrint('sync push failed: ${e.runtimeType}');
        if (isRejection(e) && entry.attempts + 1 >= maxRejectedAttempts) {
          debugPrint('sync: dropped a refused change to ${entry.target}');
          await noteRefusedChange(db, entry.id);
          await db.removeFromOutbox(entry.id);
          continue;
        }
        await db.markAttempt(entry.id);
        return sent;
      }
      await db.removeFromOutbox(entry.id);
      sent++;
    }
    return sent;
  }

  /// Pulls changes of every synced table since its cursor, page by page
  /// until a page is not full or the cursor stops moving (a full page of
  /// one timestamp).
  Future<int> pull() async {
    var applied = 0;
    for (final MapEntry(key: table, value: column) in syncedTables.entries) {
      while (true) {
        final since = await db.cursor(table);
        final rows = await remote.changedSince(
          table,
          column,
          since,
          limit: pageSize,
        );
        if (rows.isEmpty) break;
        applied += await db.applyRemoteRows(table, rows);
        final last = rows.last[column] as String?;
        if (last != null) await db.setCursor(table, last);
        if (rows.length < pageSize || last == null || last == since) break;
      }
    }
    return applied;
  }

  /// Push first (so pulled rows already include our changes), then pull.
  /// Concurrent calls share one run.
  Future<void> syncNow() => _running ??= () async {
    try {
      await push();
      await pull();
    } on Object catch (e) {
      debugPrint('sync failed: ${e.runtimeType}');
    } finally {
      _running = null;
    }
  }();
}

final remoteStoreProvider = Provider<RemoteStore>(
  (ref) => SupabaseRemoteStore(),
);

/// Null in demo mode.
final syncServiceProvider = Provider<SyncService?>((ref) {
  final db = ref.watch(localDbProvider);
  if (db == null || ref.watch(authServiceProvider) == null) return null;
  return SyncService(db, ref.watch(remoteStoreProvider));
});
