import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_service.dart';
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

@DriftDatabase(
  tables: [
    Profiles,
    Tiles,
    Items,
    Routines,
    RoutineLogs,
    Events,
    Metrics,
    MetricEntries,
    PantryItems,
  ],
)
class LocalDb extends _$LocalDb {
  LocalDb(super.executor);

  /// The on-device database file.
  factory LocalDb.open() => LocalDb(driftDatabase(name: 'second_brain'));

  @override
  int get schemaVersion => 1;

  /// All tiles as models (the dashboard hides archived ones itself, so
  /// "Cofnij" after hiding still finds the tile).
  Stream<List<model.Tile>> watchTiles() =>
      select(tiles)
          .watch()
          .map((rows) => [for (final r in rows) tileFromRow(r)]);

  Future<List<model.Tile>> allTiles() async => [
    for (final r in await select(tiles).get()) tileFromRow(r),
  ];

  /// Inserts or replaces tiles (by id) in one transaction.
  Future<void> saveTiles(Iterable<model.Tile> list) => batch((b) {
    b.insertAllOnConflictUpdate(tiles, [for (final t in list) tileToRow(t)]);
  });

  /// Removes everything (sign-out).
  Future<void> clearAll() => transaction(() async {
    for (final t in allTables) {
      await delete(t).go();
    }
  });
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

/// The local database while signed in; null in demo mode (no backend).
final localDbProvider = Provider<LocalDb?>((ref) {
  if (ref.watch(authServiceProvider) == null) return null;
  final db = LocalDb.open();
  ref.onDispose(db.close);
  return db;
});
