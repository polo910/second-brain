import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/block_sources.dart';
import '../../data/local_db.dart';
import '../../data/sync.dart';
import '../../data/tile.dart';
import '../../tiles/block_data.dart';
import 'dashboard_screen.dart';
import 'sample_tiles.dart';

/// Block values computed from the local database, recomputed whenever
/// items, routines, logs, events or the profile change (spec 4.2).
final computedBlockValuesProvider =
    StreamProvider<Map<String, List<BlockData?>>>((ref) async* {
      final db = ref.watch(localDbProvider);
      if (db == null) return;
      final tiles = ref.watch(dashboardTilesProvider);
      final clock = ref.watch(clockProvider);
      Future<Map<String, List<BlockData?>>> compute() async =>
          BlockSources(await db.sourceSnapshot(), clock()).forTiles(tiles);
      yield await compute();
      await for (final _ in db.watchSources()) {
        yield await compute();
      }
    });

/// Whether something the dashboard shows changed with the clock alone
/// between [from] and [to]: a new user day (spec 4.2, `day_rollover`) or an
/// AI text that expired (`status_valid_until`).
bool timeBoundaryPassed(
  DateTime from,
  DateTime to,
  String rollover,
  Iterable<Tile> tiles,
) =>
    userDay(from, rollover) != userDay(to, rollover) ||
    tiles.any((t) => t.aiTextVisibleAt(from) != t.aiTextVisibleAt(to));

/// Block values by tile id: sample data in demo mode, computed otherwise.
final blockDataProvider = Provider<Map<String, List<BlockData?>>>((ref) {
  if (ref.watch(localDbProvider) == null) {
    return ref.watch(sampleBlockDataProvider);
  }
  return ref.watch(computedBlockValuesProvider).value ?? const {};
});

/// What tapping, deleting, renaming and moving a list entry does.
/// Demo mode changes sample data; signed in it writes the local database
/// and queues the change for the server (8.6).
class EntryActions {
  EntryActions(this.ref);
  final Ref ref;

  LocalDb? get _db => ref.read(localDbProvider);
  SampleBlockData get _sample => ref.read(sampleBlockDataProvider.notifier);

  void _sync() => ref.read(syncServiceProvider)?.syncNow();

  static String? tableOf(ListEntry e) => switch (e.source) {
    EntrySource.item => 'items',
    EntrySource.routine => 'routines',
    EntrySource.event => 'events',
    EntrySource.pantry => 'pantry_items',
    EntrySource.sample => null,
  };

  /// Entries of all list blocks of a tile, with their block index.
  List<(int, ListEntry)> entriesOf(String tileId) {
    final data = ref.read(blockDataProvider)[tileId] ?? const [];
    final seen = <String>{};
    return [
      for (final (i, d) in data.indexed)
        if (d is EntriesData)
          for (final e in d.entries)
            if (seen.add(e.id)) (i, e),
    ];
  }

  Future<void> toggle(String tileId, int blockIndex, ListEntry e) async {
    final db = _db;
    if (db == null || e.source == EntrySource.sample) {
      _sample.toggle(tileId, blockIndex, e.id);
      return;
    }
    switch (e.source) {
      case EntrySource.item:
        await db.patchRow('items', e.id, {
          'done_at': e.done ? null : DateTime.now().toUtc().toIso8601String(),
        });
      case EntrySource.routine:
        await _toggleRoutine(db, e);
      case EntrySource.pantry:
        await db.patchRow('pantry_items', e.id, {
          'status': e.done ? 'in_stock' : 'gone',
        });
      default:
        return; // events are not checkable
    }
    _sync();
  }

  /// Checking a routine logs it for the current user day; unchecking
  /// removes that log.
  Future<void> _toggleRoutine(LocalDb db, ListEntry e) async {
    final snap = await db.sourceSnapshot();
    final day = isoDay(userDay(ref.read(clockProvider)(), snap.rollover));
    final log = snap.logs
        .where((l) => l.routineId == e.id && l.doneOn == day)
        .firstOrNull;
    if (log != null) {
      await db.deleteRow('routine_logs', log.id);
      return;
    }
    final routine = snap.routines.firstWhere((r) => r.id == e.id);
    await db.insertRow('routine_logs', {
      // One log per routine and user day (unique on the server): the same
      // id on every device, so two offline check-offs become one upsert.
      'id': routineLogId(routine.id, day),
      'user_id': routine.userId,
      'routine_id': routine.id,
      'done_on': day,
      'done_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  /// A slider move (spec 4.1): one entry per user day in `metric_entries`,
  /// a later move overwrites it. The metric is created when it is new.
  Future<void> setSlider(Tile tile, Block block, double value) async {
    final db = _db;
    final key = block.metricKey;
    if (db == null) {
      // Sample data: nothing is saved, but the demo tile follows.
      if (tile.id == 'sample-energy') _sample.setEnergy(value);
      return;
    }
    if (key == null) return;
    final now = ref.read(clockProvider)();
    final snap = await db.sourceSnapshot();
    final sources = BlockSources(snap, now);
    final today = sources.todayEntry(key);
    if (today != null) {
      await db.patchRow('metric_entries', today.id, {'value': value});
    } else {
      final metric = snap.metrics.where((m) => m.key == key).firstOrNull;
      // A new metric gets the same id on every device: `metrics` is
      // unique on (user_id, key), so two offline devices make one upsert.
      final metricId = metric?.id ?? metricIdFor(tile.userId, key);
      if (metric == null) {
        await db.insertRow('metrics', {
          'id': metricId,
          'user_id': tile.userId,
          'key': key,
          'label': block.label ?? key,
          'unit': null,
          'show_forecast': false,
        });
      }
      await db.insertRow('metric_entries', {
        // Same id for the same day on every device: the server upsert
        // keeps one entry.
        'id': sliderEntryId(tile.userId, key, isoDay(sources.today)),
        'user_id': tile.userId,
        'metric_id': metricId,
        'value': value,
        'recorded_at': now.toUtc().toIso8601String(),
        // Today's point may have been deleted on the chart before.
        'deleted_at': null,
      });
    }
    _sync();
  }

  /// Deletes an entry (soft, 8.6); returns how to undo it.
  Future<Future<void> Function()?> delete(
    String tileId,
    int blockIndex,
    ListEntry e,
  ) async {
    final db = _db;
    final table = tableOf(e);
    if (db == null || table == null) {
      final removed = _sample.remove(tileId, blockIndex, e.id);
      if (removed == null) return null;
      return () async =>
          _sample.insert(tileId, blockIndex, removed.$1, removed.$2);
    }
    if (e.source == EntrySource.pantry) {
      // Pantry rows have no deleted_at: removing one means it is gone.
      await db.patchRow(table, e.id, {'status': 'gone'});
      _sync();
      return () async {
        await db.patchRow(table, e.id, {'status': 'in_stock'});
        _sync();
      };
    }
    await db.softDelete(table, e.id);
    _sync();
    return () async {
      await db.patchRow(table, e.id, {'deleted_at': null});
      _sync();
    };
  }

  Future<void> rename(
    String tileId,
    int blockIndex,
    ListEntry e,
    String label,
  ) async {
    final db = _db;
    final table = tableOf(e);
    if (db == null || table == null) {
      _sample.rename(tileId, blockIndex, e.id, label);
      return;
    }
    await db.patchRow(table, e.id, {
      e.source == EntrySource.pantry ? 'name' : 'title': label,
    });
    _sync();
  }

  /// Sets or clears (null) the day an item is due (4.6). Only items have a
  /// due date; demo entries do not change.
  Future<void> setDue(ListEntry e, DateTime? day) async {
    final db = _db;
    if (db == null || e.source != EntrySource.item) return;
    await db.patchRow('items', e.id, {
      'due_date': day == null ? null : isoDay(day),
    });
    _sync();
  }

  /// Soft-deletes the measurements behind a chart point (4.6); returns
  /// the undo, or null when there is nothing to delete (demo data).
  Future<Future<void> Function()?> deleteMeasurements(List<String> ids) async {
    final db = _db;
    if (db == null || ids.isEmpty) return null;
    for (final id in ids) {
      await db.softDelete('metric_entries', id);
    }
    _sync();
    return () async {
      for (final id in ids) {
        await db.patchRow('metric_entries', id, {'deleted_at': null});
      }
      _sync();
    };
  }

  /// Blocks of [tile] that would list [e] once it belongs to the tile.
  static Iterable<Block> _listing(Tile tile, ListEntry e) =>
      tile.blocks.where((b) {
        if (b.type != BlockType.checklist && b.type != BlockType.chips) {
          return false;
        }
        final s = b.source;
        return switch (e.source) {
          EntrySource.sample => true,
          EntrySource.item =>
            s?.kind == SourceKind.items &&
                s?.scope == 'tile' &&
                s?.itemKind != 'inbox',
          EntrySource.routine =>
            s?.kind == SourceKind.routines && s?.scope == 'tile',
          EntrySource.event => s?.kind == SourceKind.events,
          EntrySource.pantry => false,
        };
      });

  /// Tiles [e] can be moved to: only those that would show it, so a moved
  /// entry never disappears.
  List<Tile> moveTargets(String fromTileId, ListEntry e) => [
    for (final t in ref.read(dashboardTilesProvider))
      if (t.id != fromTileId &&
          t.state != TileState.archived &&
          _listing(t, e).isNotEmpty)
        t,
  ];

  Future<void> move(
    String fromTile,
    int blockIndex,
    ListEntry e,
    String toTile,
  ) async {
    final db = _db;
    final table = tableOf(e);
    if (e.source == EntrySource.pantry) return; // pantry rows have no tile
    if (db == null || table == null) {
      _sample.move(fromTile, blockIndex, e.id, toTile);
      return;
    }
    // A list of one kind (e.g. only shopping) shows the entry as that kind.
    final target = ref
        .read(dashboardTilesProvider)
        .where((t) => t.id == toTile)
        .firstOrNull;
    final kinds = {
      if (target != null)
        for (final b in _listing(target, e)) b.source?.itemKind,
    };
    await db.patchRow(table, e.id, {
      'tile_id': toTile,
      if (e.source == EntrySource.item &&
          kinds.isNotEmpty &&
          !kinds.contains(null))
        'kind': kinds.first,
    });
    _sync();
  }
}

final entryActionsProvider = Provider<EntryActions>(EntryActions.new);
