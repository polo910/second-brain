import 'dart:ui' show Locale;

import 'package:drift/drift.dart' show Variable;
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_localizations.dart';
import '../schedule/schedule.dart' show RRuleError, nextDueOn;
import '../theme/tokens.dart' show TileTint;
import 'block_sources.dart' show isoDay, userDay;
import 'local_db.dart';
import 'local_import.dart' show localDataPrefKey;
import 'prefs.dart';
import 'tile.dart';

/// The database of local mode: the same tables as [LocalDb], but this file
/// is the only copy of the data. Differences from the signed-in database:
/// - nothing is queued for a server (the outbox stays empty),
/// - another account can never clear it (own file, [keepOnlyUser] is a
///   no-op),
/// - `next_due_on`, normally computed by the server, is computed here.
class OnDeviceDb extends LocalDb {
  OnDeviceDb(super.executor, {this.clock = DateTime.now});

  factory OnDeviceDb.open() => OnDeviceDb(driftDatabase(name: fileName));

  /// Not `second_brain`: that file belongs to the signed-in account.
  static const fileName = 'second_brain_local';

  final DateTime Function() clock;

  /// Id of this phone's user, the same for good: it is the id of the only
  /// profile row. The first call creates it with the two fixed tiles, like
  /// `handle_new_user` does for a new account.
  Future<String> ensureUser() => transaction(() async {
    final profile = await select(profiles).getSingleOrNull();
    if (profile != null) {
      await newDay();
      return profile.id;
    }
    final id = const Uuid().v4();
    final now = clock().toUtc().toIso8601String();
    await insertRow('profiles', {
      'id': id,
      'created_at': now,
      'updated_at': now,
    });
    for (final tile in _fixedTiles(id)) {
      await insertRow('tiles', {
        ...tile.toJson(),
        'created_at': now,
        'updated_at': now,
      });
    }
    return id;
  });

  @override
  Future<void> enqueue(
    String table,
    String rowId,
    String op,
    Map<String, dynamic> payload,
  ) async {}

  /// Deletes everything for good, also from the free pages of the file.
  Future<void> wipe() async {
    await clearAll();
    try {
      await customStatement('VACUUM');
    } on Object {
      // Someone else reads the file right now. The rows are gone; their free
      // pages get overwritten later.
    }
  }

  @override
  bool get plansEventReminders => true;

  @override
  Future<bool> keepOnlyUser(String userId) async => false;

  /// Unlike the signed-in copy there is no second chance on a server, so a
  /// row that could not be stored is an error, never skipped quietly.
  @override
  Future<void> insertRow(String table, Map<String, dynamic> row) =>
      transaction(() async {
        if (await applyRemoteRows(table, [row]) != 1) {
          throw StateError('$table row was not stored');
        }
        await _scheduleChanged(table);
      });

  @override
  Future<void> patchRow(
    String table,
    String id,
    Map<String, dynamic> columns,
  ) => transaction(() async {
    await super.patchRow(table, id, columns);
    await _scheduleChanged(table);
  });

  @override
  Future<void> deleteRow(String table, String id) => transaction(() async {
    await super.deleteRow(table, id);
    await _scheduleChanged(table);
  });

  Future<void> _scheduleChanged(String table) async {
    if (table == 'routines' || table == 'routine_logs') await newDay();
  }

  /// `next_due_on` of every live routine (spec 9.1): after each change of
  /// a routine or its log and when a new user day begins.
  @override
  Future<void> newDay() => transaction(() async {
    final profile = await select(profiles).getSingleOrNull();
    final today = isoDay(userDay(clock(), profile?.dayRollover ?? '04:00'));
    final lastDone = <String, String>{};
    for (final l in await select(routineLogs).get()) {
      final last = lastDone[l.routineId];
      if (last == null || l.doneOn.compareTo(last) > 0) {
        lastDone[l.routineId] = l.doneOn;
      }
    }
    for (final r in await select(routines).get()) {
      if (!r.active || r.deletedAt != null) continue;
      final String? next;
      try {
        next = nextDueOn(
          scheduleKind: r.scheduleKind,
          rrule: r.rrule,
          startsOn: r.startsOn,
          intervalDays: r.intervalDays,
          today: today,
          lastDone: lastDone[r.id],
        );
      } on RRuleError {
        continue;
      }
      if (next == r.nextDueOn) continue;
      await customUpdate(
        'UPDATE routines SET next_due_on = ? WHERE id = ?',
        variables: [Variable(next), Variable.withString(r.id)],
        updates: {routines},
      );
    }
  });
}

final _l10n = lookupAppLocalizations(const Locale('pl'));

/// The two tiles every account starts with, same as `handle_new_user`
/// (20261124000200_triggers.sql).
List<Tile> _fixedTiles(String userId) => [
  Tile(
    id: const Uuid().v4(),
    userId: userId,
    key: 'today',
    title: _l10n.tileToday,
    icon: 'sun',
    tint: TileTint.sky,
    size: TileSize.medium,
    position: 0,
    pinned: TilePinned.top,
    blocks: const [
      Block(type: BlockType.status),
      Block(
        type: BlockType.progress,
        variant: 'bar',
        source: Source(kind: SourceKind.today),
      ),
      Block(
        type: BlockType.checklist,
        source: Source(kind: SourceKind.today),
      ),
    ],
  ),
  Tile(
    id: const Uuid().v4(),
    userId: userId,
    key: 'bare_minimum',
    title: _l10n.tileBareMinimum,
    icon: 'drop',
    tint: TileTint.mint,
    size: TileSize.medium,
    position: 0,
    pinned: TilePinned.bottom,
    blocks: const [
      Block(
        type: BlockType.progress,
        variant: 'bar',
        source: Source(kind: SourceKind.routines, scope: 'bare_minimum'),
      ),
      Block(
        type: BlockType.checklist,
        source: Source(kind: SourceKind.routines, scope: 'bare_minimum'),
      ),
    ],
  ),
];

/// Id of this phone's user in local mode; null in the other modes.
final onDeviceUserProvider = FutureProvider<String?>((ref) async {
  final db = ref.watch(localDbProvider);
  if (db is! OnDeviceDb) return null;
  final id = await db.ensureUser();
  // Tells a later sign-in that there is something to move to the account.
  await ref.read(prefsProvider)?.setBool(localDataPrefKey, true);
  return id;
});
