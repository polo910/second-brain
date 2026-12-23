import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'app_config.dart';
import 'auth_service.dart';
import 'block_sources.dart';
import 'on_device_db.dart';
import 'tile.dart' as model;

part 'local_db.g.dart';

/// Local copy of the user's data tables (spec 8.6). Column names match
/// the Supabase schema (9.2); jsonb is stored as JSON text, `date` and
/// `time` as ISO text, timestamps as ISO-8601 text.

class Profiles extends Table {
  TextColumn get id => text()();
  TextColumn get displayName => text().nullable()();
  TextColumn get locale => text().withDefault(const Constant('pl'))();
  TextColumn get timezone =>
      text().withDefault(const Constant('Europe/Warsaw'))();
  TextColumn get theme => text().withDefault(const Constant('powder'))();
  TextColumn get dayRollover => text().withDefault(const Constant('04:00'))();
  TextColumn get dayStart => text().withDefault(const Constant('08:00'))();
  TextColumn get eveningStart => text().withDefault(const Constant('19:30'))();
  TextColumn get eveningDigestAt =>
      text().withDefault(const Constant('21:00'))();
  TextColumn get quietFrom => text().withDefault(const Constant('22:30'))();
  TextColumn get quietTo => text().withDefault(const Constant('07:30'))();
  TextColumn get mainBlock => text().nullable()();
  BoolColumn get reduceMotion => boolean().withDefault(const Constant(false))();
  TextColumn get settings => text().withDefault(const Constant('{}'))();
  DateTimeColumn get aiConsentAt => dateTime().nullable()();
  TextColumn get aiConsentVersion => text().nullable()();
  DateTimeColumn get onboardedAt => dateTime().nullable()();
  DateTimeColumn get lastSeenAt => dateTime().nullable()();
  DateTimeColumn get nextRefreshAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TileRow')
class Tiles extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get key => text()();
  TextColumn get title => text()();
  TextColumn get icon => text().withDefault(const Constant('sparkle'))();
  TextColumn get tint => text().withDefault(const Constant('lavender'))();
  TextColumn get size => text().withDefault(const Constant('medium'))();
  IntColumn get position => integer().withDefault(const Constant(0))();
  BoolColumn get userPositioned =>
      boolean().withDefault(const Constant(false))();
  TextColumn get pinned => text().withDefault(const Constant('none'))();
  TextColumn get attention => text().withDefault(const Constant('calm'))();
  TextColumn get state => text().withDefault(const Constant('active'))();
  TextColumn get blocks => text().withDefault(const Constant('[]'))();
  TextColumn get statusText => text().nullable()();
  DateTimeColumn get statusValidUntil => dateTime().nullable()();
  TextColumn get nextUp => text().nullable()();
  DateTimeColumn get generatedAt => dateTime().nullable()();
  DateTimeColumn get refreshAfter => dateTime().nullable()();
  DateTimeColumn get lastActivityAt =>
      dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class Items extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get tileId => text().nullable()();
  TextColumn get kind => text()();
  TextColumn get title => text()();
  TextColumn get details => text().nullable()();
  TextColumn get dueDate => text().nullable()();
  TextColumn get dueTime => text().nullable()();
  TextColumn get dueWindow => text().nullable()();
  IntColumn get estimatedMin => integer().nullable()();
  IntColumn get priority => integer().withDefault(const Constant(2))();
  DateTimeColumn get doneAt => dateTime().nullable()();
  DateTimeColumn get resurfaceAt => dateTime().nullable()();
  IntColumn get resurfaceCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class Routines extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get tileId => text().nullable()();
  TextColumn get title => text()();
  TextColumn get scheduleKind => text()();
  TextColumn get rrule => text().nullable()();
  TextColumn get startsOn => text()();
  IntColumn get intervalDays => integer().nullable()();
  IntColumn get quotaCount => integer().nullable()();
  TextColumn get quotaPeriod => text().withDefault(const Constant('week'))();
  TextColumn get timeOfDay => text().nullable()();
  BoolColumn get isBareMinimum =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
  TextColumn get nextDueOn => text().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class RoutineLogs extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get routineId => text()();
  TextColumn get doneOn => text()();
  DateTimeColumn get doneAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {routineId, doneOn},
  ];
}

class Events extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get tileId => text().nullable()();
  TextColumn get title => text()();
  TextColumn get date => text()();
  TextColumn get time => text().nullable()();
  BoolColumn get yearly => boolean().withDefault(const Constant(false))();
  TextColumn get remindDaysBefore =>
      text().withDefault(const Constant('[7,1,0]'))();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class Metrics extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get key => text()();
  TextColumn get label => text()();
  TextColumn get unit => text().nullable()();
  BoolColumn get showForecast => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class MetricEntries extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get metricId => text()();
  RealColumn get value => real()();
  TextColumn get meta => text().nullable()();
  DateTimeColumn get recordedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class PantryItems extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get name => text()();
  TextColumn get category => text().nullable()();
  TextColumn get quantity => text().nullable()();
  IntColumn get timesAdded => integer().withDefault(const Constant(1))();
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get estimatedGoneAt => dateTime().nullable()();
  TextColumn get status => text().withDefault(const Constant('in_stock'))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Facts about the user (`memory_facts`, 9.2). Signed in they live only on
/// the server and this table stays empty; in local mode the user writes
/// them by hand.
@DataClassName('MemoryFactRow')
class MemoryFacts extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get fact => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Local changes waiting to be sent (spec 8.6). `upsert` carries a whole
/// new row; `patch` only the changed columns of an existing row, so the
/// app never overwrites fields the AI changed meanwhile (4.2); `rpc` calls
/// a database function (`target` = function name, payload = arguments).
@DataClassName('OutboxEntry')
class Outbox extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get target => text().named('table_name')();
  TextColumn get rowId => text()();
  TextColumn get op => text()(); // upsert | patch | rpc | delete
  TextColumn get payload => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Last pulled change per table.
class SyncCursors extends Table {
  TextColumn get target => text().named('table_name')();
  TextColumn get lastChange => text()();

  @override
  Set<Column> get primaryKey => {target};
}

@DriftDatabase(
  tables: [
    Outbox,
    SyncCursors,
    Profiles,
    Tiles,
    Items,
    Routines,
    RoutineLogs,
    Events,
    Metrics,
    MetricEntries,
    PantryItems,
    MemoryFacts,
  ],
)
class LocalDb extends _$LocalDb {
  LocalDb(super.executor);

  /// The on-device database file.
  factory LocalDb.open() => LocalDb(driftDatabase(name: 'second_brain'));

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(outbox);
        await m.createTable(syncCursors);
      }
      if (from < 3) await m.createTable(memoryFacts);
    },
    // The app and a tapped notification button (own isolate) may write at
    // the same moment: wait for the other one instead of failing.
    beforeOpen: (_) => customStatement('PRAGMA busy_timeout = 5000'),
  );

  /// Recomputes what depends on the calendar day alone. Signed in the
  /// server does it (`next_due_on`); see [OnDeviceDb].
  Future<void> newDay() async {}

  /// Whether this phone plans reminders of events (birthdays) itself.
  /// Signed in the server pushes them (spec 11).
  bool get plansEventReminders => false;

  /// Makes every open query read again: a notification button tapped while
  /// the app was in the background wrote through another connection.
  void readAgain() => markTablesUpdated(allTables);

  // ---- Outbox ----

  /// A patch carries the time of the edit as `updated_at`, so the server
  /// can drop it when the row changed there later (newer wins, 8.6).
  Future<void> enqueue(
    String table,
    String rowId,
    String op,
    Map<String, dynamic> payload,
  ) {
    final stamped =
        op == 'patch' &&
            !payload.containsKey('updated_at') &&
            allTables.any(
              (t) =>
                  t.actualTableName == table &&
                  t.$columns.any((c) => c.name == 'updated_at'),
            )
        ? {...payload, 'updated_at': DateTime.now().toUtc().toIso8601String()}
        : payload;
    return into(outbox).insert(
      OutboxCompanion.insert(
        target: table,
        rowId: rowId,
        op: op,
        payload: jsonEncode(stamped),
      ),
    );
  }

  Future<List<OutboxEntry>> pendingOutbox() =>
      (select(outbox)..orderBy([(o) => OrderingTerm.asc(o.id)])).get();

  Future<void> removeFromOutbox(int id) =>
      (delete(outbox)..where((o) => o.id.equals(id))).go();

  Future<void> markAttempt(int id) => customUpdate(
    'UPDATE outbox SET attempts = attempts + 1 WHERE id = ?',
    variables: [Variable.withInt(id)],
    updates: {outbox},
  );

  // ---- Pull ----

  Future<String?> cursor(String table) async => (await (select(
    syncCursors,
  )..where((c) => c.target.equals(table))).getSingleOrNull())?.lastChange;

  Future<void> setCursor(String table, String value) => into(syncCursors)
      .insertOnConflictUpdate(
        SyncCursorsCompanion.insert(target: table, lastChange: value),
      );

  Future<void> clearCursor(String table) =>
      (delete(syncCursors)..where((c) => c.target.equals(table))).go();

  /// Applies rows from the server. Newer `updated_at` wins (8.6): a row
  /// is skipped when the local copy changed later. Returns rows applied.
  Future<int> applyRemoteRows(
    String table,
    List<Map<String, dynamic>> rows,
  ) async {
    final info = allTables.firstWhere((t) => t.actualTableName == table);
    final columns = {for (final c in info.$columns) c.name};
    var applied = 0;
    await transaction(() async {
      for (final row in rows) {
        try {
          if (await _applyRemoteRow(table, info, columns, row)) applied++;
        } on Object catch (e) {
          // A row this app cannot store (e.g. a column it requires is
          // missing) must not block the rest of the page or the cursor.
          if (e is! Exception && e is! TypeError) rethrow;
          debugPrint('Skipped pulled $table row: ${e.runtimeType}');
        }
      }
    });
    return applied;
  }

  /// Stores one pulled row unless the local copy is newer; true if stored.
  Future<bool> _applyRemoteRow(
    String table,
    TableInfo info,
    Set<String> columns,
    Map<String, dynamic> row,
  ) async {
    final hasUpdatedAt = columns.contains('updated_at');
    final id = row['id'] as String;
    if (hasUpdatedAt && row['updated_at'] != null) {
      final local = await customSelect(
        'SELECT updated_at FROM "$table" WHERE id = ?',
        variables: [Variable.withString(id)],
      ).getSingleOrNull();
      final localAt = local?.read<String?>('updated_at');
      if (localAt != null &&
          DateTime.parse(localAt)
              .isAfter(DateTime.parse(row['updated_at'] as String))) {
        return false;
      }
    }
    final names = [
      for (final k in row.keys)
        if (columns.contains(k)) k,
    ];
    final values = [for (final k in names) _sqlValue(row[k])];
    final quoted = names.map((n) => '"$n"').join(', ');
    final marks = List.filled(names.length, '?').join(', ');
    final sets = [
      for (final n in names)
        if (n != 'id') '"$n" = excluded."$n"',
    ].join(', ');
    await customInsert(
      'INSERT INTO "$table" ($quoted) VALUES ($marks) '
      'ON CONFLICT(id) DO UPDATE SET $sets',
      variables: [for (final v in values) Variable(v)],
      updates: {info},
    );
    return true;
  }

  /// Updates [columns] of one row locally and queues the same patch.
  Future<void> patchRow(
    String table,
    String id,
    Map<String, dynamic> columns,
  ) => transaction(() async {
    final info = allTables.firstWhere((t) => t.actualTableName == table);
    final now = DateTime.now().toUtc().toIso8601String();
    final local = {
      ...columns,
      if (info.$columns.any((c) => c.name == 'updated_at')) 'updated_at': now,
    };
    final sets = local.keys.map((k) => '"$k" = ?').join(', ');
    await customUpdate(
      'UPDATE "$table" SET $sets WHERE id = ?',
      variables: [
        for (final v in local.values) Variable(_sqlValue(v)),
        Variable.withString(id),
      ],
      updates: {info},
    );
    await enqueue(table, id, 'patch', local);
  });

  /// Inserts a new row locally and queues it whole.
  Future<void> insertRow(String table, Map<String, dynamic> row) =>
      transaction(() async {
        await applyRemoteRows(table, [row]);
        await enqueue(table, row['id'] as String, 'upsert', row);
      });

  /// Hard delete, only for `routine_logs`, which has no `deleted_at`
  /// (see Blokery in PROGRESS.md).
  Future<void> deleteRow(String table, String id) => transaction(() async {
    await customUpdate(
      'DELETE FROM "$table" WHERE id = ?',
      variables: [Variable.withString(id)],
      updates: {allTables.firstWhere((t) => t.actualTableName == table)},
    );
    await enqueue(table, id, 'delete', {});
  });

  /// The signed-in user's profile row (null until the first sync).
  Stream<Profile?> watchProfile() => select(profiles).watchSingleOrNull();

  /// Data the block values are computed from (spec 4.2).
  Future<SourceSnapshot> sourceSnapshot() async {
    final profile = await select(profiles).getSingleOrNull();
    return SourceSnapshot(
      items: await select(items).get(),
      routines: await select(routines).get(),
      logs: await select(routineLogs).get(),
      events: await select(events).get(),
      metrics: await select(metrics).get(),
      metricEntries: await select(metricEntries).get(),
      pantry: await select(pantryItems).get(),
      rollover: profile?.dayRollover ?? '04:00',
    );
  }

  /// Fires whenever a table the block values depend on changes.
  Stream<void> watchSources() => tableUpdates(
    TableUpdateQuery.onAllTables([
      items,
      routines,
      routineLogs,
      events,
      metrics,
      metricEntries,
      pantryItems,
      profiles,
    ]),
  );

  /// Soft delete (8.6): sets `deleted_at` locally and queues the change.
  Future<void> softDelete(String table, String id) => transaction(() async {
    final now = DateTime.now().toUtc().toIso8601String();
    await customUpdate(
      'UPDATE "$table" SET deleted_at = ?, updated_at = ? WHERE id = ?',
      variables: [
        Variable.withString(now),
        Variable.withString(now),
        Variable.withString(id),
      ],
      updates: {allTables.firstWhere((t) => t.actualTableName == table)},
    );
    await enqueue(table, id, 'patch', {'deleted_at': now});
  });

  /// All tiles as models (the dashboard hides archived ones itself, so
  /// "Cofnij" after hiding still finds the tile).
  Stream<List<model.Tile>> watchTiles() =>
      select(tiles).watch().map(_readableTiles);

  Future<List<model.Tile>> allTiles() async =>
      _readableTiles(await select(tiles).get());

  /// Saves tiles locally and queues them for the server in one
  /// transaction. With [previous], only changed columns are sent (patch);
  /// tiles not in [previous] are sent whole (upsert).
  Future<void> saveTiles(
    Iterable<model.Tile> list, {
    Map<String, model.Tile>? previous,
  }) => transaction(() async {
    await batch((b) {
      b.insertAllOnConflictUpdate(tiles, [for (final t in list) tileToRow(t)]);
    });
    if (previous == null) return;
    for (final t in list) {
      final old = previous[t.id];
      if (old == null) {
        await enqueue('tiles', t.id, 'upsert', t.toJson());
      } else {
        final patch = jsonPatch(old.toJson(), t.toJson());
        if (patch.isNotEmpty) await enqueue('tiles', t.id, 'patch', patch);
      }
    }
  });

  /// Saves a new tile order locally and queues one `reorder_tiles(ids)`
  /// call (spec 4.5) in the same transaction.
  Future<void> saveReorder(Iterable<model.Tile> changed, List<String> ids) =>
      transaction(() async {
        await saveTiles(changed);
        await enqueue('reorder_tiles', '', 'rpc', {'ids': ids});
      });

  /// Removes everything when the database holds another account's rows
  /// (spec 12) — left by a session that ended without signing out (it
  /// expired, or was signed out on another device). Unsent changes go too:
  /// they could not be sent with this user's session. Returns whether
  /// something was removed.
  Future<bool> keepOnlyUser(String userId) async {
    const owned = [
      'tiles',
      'items',
      'routines',
      'routine_logs',
      'events',
      'metrics',
      'metric_entries',
      'pantry_items',
    ];
    final sql = [
      'SELECT 1 FROM profiles WHERE id <> ?1',
      for (final t in owned) 'SELECT 1 FROM $t WHERE user_id <> ?1',
    ].join(' UNION ALL ');
    final foreign = await customSelect(
      '$sql LIMIT 1',
      variables: [Variable.withString(userId)],
    ).get();
    if (foreign.isEmpty) return false;
    await clearAll();
    return true;
  }

  /// Removes everything, including unsent changes (sign-out).
  Future<void> clearAll() => transaction(() async {
    for (final t in allTables) {
      await delete(t).go();
    }
  });
}

Object? _sqlValue(Object? v) => switch (v) {
  null => null,
  bool b => b ? 1 : 0,
  Map() || List() => jsonEncode(v),
  _ => v,
};

/// Keys of [after] whose values differ from [before] (deep, via JSON).
Map<String, dynamic> jsonPatch(
  Map<String, dynamic> before,
  Map<String, dynamic> after,
) => {
  for (final e in after.entries)
    if (jsonEncode(before[e.key]) != jsonEncode(e.value)) e.key: e.value,
};

/// Tiles that can be read; a corrupt row (unknown tint, broken JSON) is
/// skipped so one bad tile does not take the whole dashboard down.
List<model.Tile> _readableTiles(List<TileRow> rows) {
  final out = <model.Tile>[];
  for (final r in rows) {
    try {
      out.add(tileFromRow(r));
    } on Object catch (e) {
      if (e is! FormatException && e is! TypeError) rethrow;
      // Only the error kind and id, never tile content (log privacy).
      debugPrint('Skipped unreadable tile ${r.id}: ${e.runtimeType}');
    }
  }
  return out;
}

model.Tile tileFromRow(TileRow r) => model.Tile.fromJson({
  'id': r.id,
  'user_id': r.userId,
  'key': r.key,
  'title': r.title,
  'icon': r.icon,
  'tint': r.tint,
  'size': r.size,
  'position': r.position,
  'user_positioned': r.userPositioned,
  'pinned': r.pinned,
  'state': r.state,
  'attention': r.attention,
  'blocks': jsonDecode(r.blocks),
  'status_text': r.statusText,
  'status_valid_until': r.statusValidUntil?.toUtc().toIso8601String(),
  'next_up': r.nextUp == null ? null : jsonDecode(r.nextUp!),
  'generated_at': r.generatedAt?.toUtc().toIso8601String(),
});

TilesCompanion tileToRow(model.Tile t) {
  final j = t.toJson();
  return TilesCompanion.insert(
    id: t.id,
    userId: t.userId,
    key: t.key,
    title: t.title,
    icon: Value(t.icon),
    tint: Value(t.tint.name),
    size: Value(t.size.name),
    position: Value(t.position),
    userPositioned: Value(t.userPositioned),
    pinned: Value(t.pinned.name),
    attention: Value(t.attention.name),
    state: Value(t.state.name),
    blocks: Value(jsonEncode(j['blocks'])),
    statusText: Value(t.statusText),
    statusValidUntil: Value(t.statusValidUntil),
    nextUp: Value(j['next_up'] == null ? null : jsonEncode(j['next_up'])),
    generatedAt: Value(t.generatedAt),
    updatedAt: Value(DateTime.now().toUtc()),
  );
}

/// Opens the database file of [mode] (also used by the background
/// notification handler, which runs without providers).
LocalDb openDbFor(AppMode mode) =>
    mode == AppMode.local ? OnDeviceDb.open() : LocalDb.open();

/// The database of the app's mode: a copy of the account's data, or in
/// local mode the only copy (a separate file); null in demo mode.
final localDbProvider = Provider<LocalDb?>((ref) {
  final local = ref.watch(localModeProvider);
  if (ref.watch(authServiceProvider) == null && !local) return null;
  final db = openDbFor(local ? AppMode.local : AppMode.supabase);
  ref.onDispose(db.close);
  return db;
});

/// Id of the log of a routine on a user day (UUID v5): the same on every
/// device and in the `log_routine` tool on the server, so check-offs of one
/// routine on one day from anywhere become one row (`unique (routine_id,
/// done_on)`) instead of a refused change in the outbox.
String routineLogId(String routineId, String day) =>
    const Uuid().v5(Namespace.url.value, 'routine-log:$routineId:$day');

/// Id of a metric created in the app (UUID v5 of user and key).
String metricIdFor(String userId, String key) =>
    const Uuid().v5(Namespace.url.value, 'metric:$userId:$key');

/// Id of a slider's only entry of a user day (UUID v5), the same on every
/// device.
String sliderEntryId(String userId, String key, String day) =>
    const Uuid().v5(Namespace.url.value, 'metric-entry:$userId:$key:$day');
