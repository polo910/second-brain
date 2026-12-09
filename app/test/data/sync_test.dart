import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/sync.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// In-memory "server": table → id → row. Throws while offline.
class FakeRemote implements RemoteStore {
  final tables = <String, Map<String, Map<String, dynamic>>>{};
  bool online = true;
  final queries = <String>[];
  int _clock = 0;

  String _now() =>
      DateTime.utc(2026, 11, 24, 12, 0, _clock++).toIso8601String();

  /// Calls answered before the connection drops (null = never drops).
  int? dropAfter;

  /// Writes the server received (upsert, patch, delete, rpc).
  int writes = 0;

  void _check() {
    if (dropAfter != null) {
      if (dropAfter == 0) online = false;
      dropAfter = dropAfter! - 1;
    }
    if (!online) throw Exception('offline');
  }

  Map<String, Map<String, dynamic>> _t(String name) =>
      tables.putIfAbsent(name, () => {});

  @override
  Future<List<Map<String, dynamic>>> changedSince(
    String table,
    String cursorColumn,
    String? since, {
    required int limit,
  }) async {
    _check();
    queries.add('$table>=$since');
    final rows = _t(table).values.where(
      (r) => since == null || (r[cursorColumn] as String).compareTo(since) >= 0,
    );
    return ([...rows]..sort(
          (a, b) =>
              (a[cursorColumn] as String).compareTo(b[cursorColumn] as String),
        ))
        .take(limit)
        .toList();
  }

  /// Row ids the server refuses (e.g. a constraint or RLS violation).
  final rejected = <String>{};

  @override
  Future<void> upsert(String table, Map<String, dynamic> row) async {
    _check();
    writes++;
    final id = row['id'] as String;
    if (rejected.contains(id)) {
      throw const PostgrestException(message: 'violates', code: '23514');
    }
    _t(table)[id] = {...?_t(table)[id], ...row, 'updated_at': _now()};
  }

  final rpcCalls = <(String, Map<String, dynamic>)>[];

  @override
  Future<void> delete(String table, String id) async {
    _check();
    writes++;
    _t(table).remove(id);
  }

  @override
  Future<void> rpc(String function, Map<String, dynamic> args) async {
    _check();
    writes++;
    rpcCalls.add((function, args));
  }

  @override
  Future<void> patch(
    String table,
    String id,
    Map<String, dynamic> columns,
  ) async {
    _check();
    writes++;
    final row = _t(table)[id];
    if (row == null) return; // update of a missing row changes nothing
    _t(table)[id] = {...row, ...columns, 'updated_at': _now()};
  }
}

Tile tile(String id, {int position = 0, String title = 'Kafelek'}) => Tile(
  id: id,
  userId: 'u1',
  key: id,
  title: title,
  icon: 'sparkle',
  tint: TileTint.sky,
  size: TileSize.medium,
  position: position,
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late LocalDb db;
  late FakeRemote remote;
  late SyncService sync;

  setUp(() {
    db = LocalDb(NativeDatabase.memory());
    remote = FakeRemote();
    sync = SyncService(db, remote);
  });
  tearDown(() => db.close());

  test(
    'offline write is kept in the outbox and sent when back online',
    () async {
      final before = tile('a');
      await remote.upsert('tiles', before.toJson());
      await db.saveTiles([before]);

      remote.online = false;
      final after = before.copyWith(position: 4, userPositioned: true);
      await db.saveTiles([after], previous: {'a': before});

      // Shown locally right away, even offline.
      expect((await db.allTiles()).single.position, 4);
      expect(await sync.push(), 0);
      final pending = await db.pendingOutbox();
      expect(pending, hasLength(1));
      expect(pending.single.op, 'patch');
      expect(pending.single.attempts, 1);
      final payload = jsonDecode(pending.single.payload) as Map;
      expect(payload.keys.toSet(), {
        'position',
        'user_positioned',
        'updated_at',
      }, reason: 'only the changed columns and the edit time');
      expect(payload['position'], 4);

      remote.online = true;
      expect(await sync.push(), 1);
      expect(await db.pendingOutbox(), isEmpty);
      expect(remote.tables['tiles']!['a']!['position'], 4);
      expect(remote.tables['tiles']!['a']!['title'], 'Kafelek');
    },
  );

  test('a patch does not overwrite columns changed on the server', () async {
    final before = tile('a');
    await remote.upsert('tiles', before.toJson());
    await db.saveTiles([before]);
    // Meanwhile the AI writes a new status on the server.
    await remote.patch('tiles', 'a', {'status_text': 'Nowy status od AI'});

    await db.saveTiles(
      [before.copyWith(title: 'Moje')],
      previous: {'a': before},
    );
    await sync.push();
    final row = remote.tables['tiles']!['a']!;
    expect(row['title'], 'Moje');
    expect(row['status_text'], 'Nowy status od AI');
  });

  test('new tiles are sent whole (upsert)', () async {
    await db.saveTiles([tile('n', title: 'Nowy')], previous: {});
    expect((await db.pendingOutbox()).single.op, 'upsert');
    await sync.push();
    expect(remote.tables['tiles']!['n']!['title'], 'Nowy');
    expect(remote.tables['tiles']!['n']!['blocks'], isEmpty);
  });

  test('retrying a push is safe (idempotent by id)', () async {
    await db.saveTiles([tile('n')], previous: {});
    final entry = (await db.pendingOutbox()).single;
    // The server got it, but the answer was lost: the entry stays queued.
    await remote.upsert(
      'tiles',
      jsonDecode(entry.payload) as Map<String, dynamic>,
    );
    await sync.push();
    expect(remote.tables['tiles']!, hasLength(1));
  });

  test(
    'pull applies server rows with type conversion and moves the cursor',
    () async {
      remote.tables['items'] = {
        'i1': {
          'id': 'i1',
          'user_id': 'u1',
          'kind': 'task',
          'title': 'Pranie',
          'priority': 2,
          'resurface_count': 0,
          'due_date': '2026-11-24',
          'done_at': null,
          'created_at': '2026-11-24T08:00:00+00:00',
          'updated_at': '2026-11-24T08:00:00+00:00',
          'not_in_local_db': 'ignored',
        },
      };
      remote.tables['tiles'] = {
        't1': {
          ...tile('t1').toJson(),
          'blocks': [
            {'type': 'status'},
          ],
          'user_positioned': true,
          'last_activity_at': '2026-11-24T08:00:00+00:00',
          'created_at': '2026-11-24T08:00:00+00:00',
          'updated_at': '2026-11-24T08:00:00+00:00',
        },
      };
      remote.tables['metric_entries'] = {
        'm1': {
          'id': 'm1',
          'user_id': 'u1',
          'metric_id': 'x',
          'value': 80,
          'meta': {'sets': 5},
          'recorded_at': '2026-11-24T08:00:00+00:00',
          'updated_at': '2026-11-24T08:00:00+00:00',
        },
      };

      expect(await sync.pull(), 3);
      final item = await db.select(db.items).getSingle();
      expect(item.title, 'Pranie');
      expect(item.dueDate, '2026-11-24');
      final t = (await db.allTiles()).single;
      expect(t.userPositioned, isTrue);
      expect(t.blocks.single.type, BlockType.status);
      final m = await db.select(db.metricEntries).getSingle();
      expect(m.value, 80);
      expect(jsonDecode(m.meta!), {'sets': 5});

      expect(await db.cursor('items'), '2026-11-24T08:00:00+00:00');
      remote.queries.clear();
      await sync.pull();
      expect(remote.queries, contains('items>=2026-11-24T08:00:00+00:00'));
    },
  );

  test('pull reads every page, not only the first one', () async {
    sync = SyncService(db, remote, pageSize: 2);
    for (final id in ['a', 'b', 'c', 'd', 'e']) {
      await remote.upsert('tiles', tile(id).toJson());
    }
    await sync.pull();
    expect(await db.allTiles(), hasLength(5));
  });

  test('connection lost between pages: the next pull resumes from the '
      'last stored page, nothing lost', () async {
    sync = SyncService(db, remote, pageSize: 2);
    for (final id in ['a', 'b', 'c', 'd', 'e']) {
      await remote.upsert('tiles', tile(id).toJson());
    }
    remote.queries.clear();
    // Tables before `tiles` answer with one empty page each; then the first
    // page of tiles arrives and the second does not.
    remote.dropAfter = syncedTables.keys.toList().indexOf('tiles') + 1;
    await expectLater(sync.pull(), throwsException);
    expect((await db.allTiles()).map((t) => t.id), ['a', 'b']);

    remote
      ..online = true
      ..dropAfter = null
      ..queries.clear();
    await sync.pull();
    expect((await db.allTiles()).map((t) => t.id).toList()..sort(), [
      'a',
      'b',
      'c',
      'd',
      'e',
    ]);
    expect(
      remote.queries.firstWhere((q) => q.startsWith('tiles')),
      isNot('tiles>=null'),
      reason: 'resumed from the cursor, not from the start',
    );
  });

  test('pull stops when a page does not move the cursor', () async {
    sync = SyncService(db, remote, pageSize: 2);
    // Three rows with the same timestamp: the cursor cannot advance.
    for (final id in ['a', 'b', 'c']) {
      remote.tables.putIfAbsent('tiles', () => {})[id] = {
        ...tile(id).toJson(),
        'updated_at': '2026-11-24T12:00:00.000Z',
      };
    }
    await sync.pull().timeout(const Duration(seconds: 2));
    expect(remote.queries.where((q) => q.startsWith('tiles')).length, 2);
  });

  test('pulled rows from a newer schema: extra columns ignored, missing '
      'optional ones defaulted (41.2)', () async {
    remote.tables['tiles'] = {
      'a': {
        ...tile('a').toJson(),
        'future_column': {'x': 1},
        'updated_at': '2026-11-24T12:00:00.000Z',
      },
      'b': {
        'id': 'b',
        'user_id': 'u1',
        'key': 'b',
        'title': 'Krótki',
        'updated_at': '2026-11-24T12:00:01.000Z',
      },
    };
    await sync.pull();
    final tiles = {for (final t in await db.allTiles()) t.id: t};
    expect(tiles.keys, unorderedEquals(['a', 'b']));
    expect(tiles['b']!.size, TileSize.medium);
    expect(await db.cursor('tiles'), '2026-11-24T12:00:01.000Z');
  });

  test('a pulled row that cannot be stored does not block the rest of the '
      'page or the cursor (41.2)', () async {
    remote.tables['tiles'] = {
      'a': {...tile('a').toJson(), 'updated_at': '2026-11-24T12:00:00.000Z'},
      // No title: NOT NULL locally, so this row cannot be stored.
      'bad': {
        'id': 'bad',
        'user_id': 'u1',
        'key': 'bad',
        'updated_at': '2026-11-24T12:00:01.000Z',
      },
      'c': {...tile('c').toJson(), 'updated_at': '2026-11-24T12:00:02.000Z'},
    };
    await sync.pull();
    expect([
      for (final t in await db.allTiles()) t.id,
    ], unorderedEquals(['a', 'c']));
    expect(await db.cursor('tiles'), '2026-11-24T12:00:02.000Z');
  });

  test('a row the server keeps refusing does not block the outbox', () async {
    remote.rejected.add('bad');
    await db.saveTiles([tile('bad'), tile('good', position: 1)], previous: {});
    for (var i = 0; i < maxRejectedAttempts - 1; i++) {
      expect(await sync.push(), 0, reason: 'kept while it may be temporary');
    }
    expect(await db.pendingOutbox(), hasLength(2));
    // Refused too many times: dropped, the rest goes through.
    expect(await sync.push(), 1);
    expect(await db.pendingOutbox(), isEmpty);
    expect(remote.tables['tiles']!.keys, ['good']);
  });

  test('connection lost halfway through the queue: nothing lost or doubled '
      '(30.7)', () async {
    final first = [tile('a'), tile('b', position: 1), tile('c', position: 2)];
    await db.saveTiles(first, previous: {});
    // Renamed before the first sync: a patch after b's upsert.
    await db.saveTiles(
      [tile('b', position: 1, title: 'Nowa nazwa')],
      previous: {for (final t in first) t.id: t},
    );
    expect(await db.pendingOutbox(), hasLength(4));

    remote.dropAfter = 2;
    expect(await sync.push(), 2, reason: 'two went through, then offline');
    expect(await db.pendingOutbox(), hasLength(2));

    remote
      ..dropAfter = null
      ..online = true;
    expect(await sync.push(), 2);
    expect(await db.pendingOutbox(), isEmpty);
    expect(remote.tables['tiles']!.keys, unorderedEquals(['a', 'b', 'c']));
    expect(remote.tables['tiles']!['b']!['title'], 'Nowa nazwa');
    expect(remote.writes, 4, reason: 'each change sent once');
  });

  test('two syncs at once send the queue once', () async {
    await db.saveTiles([tile('a'), tile('b', position: 1)], previous: {});
    await Future.wait([sync.syncNow(), sync.syncNow()]);
    expect(remote.writes, 2);
    expect(await db.pendingOutbox(), isEmpty);
  });

  test('offline errors never drop queued changes', () async {
    await db.saveTiles([tile('a')], previous: {});
    remote.online = false;
    for (var i = 0; i < maxRejectedAttempts + 3; i++) {
      await sync.push();
    }
    expect(await db.pendingOutbox(), hasLength(1));
  });

  test('newer updated_at wins on pull', () async {
    final local = tile('a', title: 'Lokalnie nowszy');
    await db.saveTiles([local]); // updated_at = now
    remote.tables['tiles'] = {
      'a': {
        ...tile('a', title: 'Stary z serwera').toJson(),
        'updated_at': '2020-01-01T00:00:00+00:00',
      },
    };
    await sync.pull();
    expect((await db.allTiles()).single.title, 'Lokalnie nowszy');

    remote.tables['tiles']!['a'] = {
      ...remote.tables['tiles']!['a']!,
      'title': 'Nowszy z serwera',
      'updated_at': DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 1))
          .toIso8601String(),
    };
    await sync.pull();
    expect((await db.allTiles()).single.title, 'Nowszy z serwera');
  });

  test('patches carry the edit time so the server can keep a newer row '
      '(spec 8.6)', () async {
    await db
        .into(db.items)
        .insert(
          ItemsCompanion.insert(
            id: 'i1',
            userId: 'u1',
            kind: 'task',
            title: 'Pranie',
          ),
        );
    final before = DateTime.now().toUtc();
    await db.patchRow('items', 'i1', {'done_at': before.toIso8601String()});
    await db.softDelete('items', 'i1');
    final pending = await db.pendingOutbox();
    expect(pending, hasLength(2));
    for (final entry in pending) {
      final payload = jsonDecode(entry.payload) as Map;
      final at = DateTime.parse(payload['updated_at'] as String);
      expect(at.isBefore(before), isFalse, reason: entry.payload);
    }
  });

  test('soft delete sets deleted_at locally and queues it', () async {
    await db
        .into(db.items)
        .insert(
          ItemsCompanion.insert(
            id: 'i1',
            userId: 'u1',
            kind: 'task',
            title: 'Pranie',
          ),
        );
    remote.tables['items'] = {
      'i1': {
        'id': 'i1',
        'title': 'Pranie',
        'updated_at': '2026-11-24T08:00:00+00:00',
      },
    };
    await db.softDelete('items', 'i1');
    final item = await db.select(db.items).getSingle();
    expect(item.deletedAt, isNotNull);
    await sync.push();
    expect(remote.tables['items']!['i1']!['deleted_at'], isNotNull);
  });

  test('syncNow pushes then pulls; offline it fails quietly', () async {
    await db.saveTiles([tile('n')], previous: {});
    remote.online = false;
    await sync.syncNow();
    expect(await db.pendingOutbox(), hasLength(1));
    remote.online = true;
    await sync.syncNow();
    expect(await db.pendingOutbox(), isEmpty);
    expect(remote.tables['tiles']!.keys, ['n']);
  });

  test('a hard delete (routine log) is sent as a delete', () async {
    remote.tables['routine_logs'] = {
      'l1': {'id': 'l1', 'user_id': 'u1', 'done_at': '2026-11-24T08:00:00Z'},
    };
    await db.applyRemoteRows('routine_logs', [
      {
        'id': 'l1',
        'user_id': 'u1',
        'routine_id': 'r1',
        'done_on': '2026-11-24',
        'done_at': '2026-11-24T08:00:00Z',
      },
    ]);
    await db.deleteRow('routine_logs', 'l1');
    expect(await sync.push(), 1);
    expect(remote.tables['routine_logs'], isEmpty);
    expect(await db.pendingOutbox(), isEmpty);
  });

  test('isRejection: refused by the server vs offline', () {
    expect(
      isRejection(const PostgrestException(message: 'x', code: '23505')),
      isTrue,
    );
    expect(
      isRejection(const PostgrestException(message: 'x', code: '22P02')),
      isTrue,
    );
    expect(
      isRejection(const PostgrestException(message: 'x', code: '42501')),
      isTrue,
    );
    expect(isRejection(const FormatException('bad')), isTrue);
    expect(
      isRejection(const PostgrestException(message: 'x', code: '500')),
      isFalse,
    );
    expect(isRejection(const PostgrestException(message: 'x')), isFalse);
    expect(isRejection(Exception('offline')), isFalse);
  });

  test('syncServiceProvider is null in demo mode', () {
    final c = ProviderContainer(
      overrides: [localDbProvider.overrideWithValue(db)],
    );
    addTearDown(c.dispose);
    expect(c.read(syncServiceProvider), isNull);
  });

  test('a reorder is queued as one reorder_tiles call', () async {
    final tiles = [tile('a'), tile('b', position: 1), tile('c', position: 2)];
    await db.saveTiles(tiles);
    final moved = tiles[2].copyWith(position: 0, userPositioned: true);
    await db.saveReorder(
      [moved, tiles[0].copyWith(position: 1), tiles[1].copyWith(position: 2)],
      ['c', 'a', 'b'],
    );

    final pending = await db.pendingOutbox();
    expect(pending, hasLength(1), reason: 'no per-tile patches');
    expect(pending.single.op, 'rpc');
    expect(pending.single.target, 'reorder_tiles');

    expect(await sync.push(), 1);
    expect(remote.rpcCalls.single.$1, 'reorder_tiles');
    expect(remote.rpcCalls.single.$2, {
      'ids': ['c', 'a', 'b'],
    });
    final local = {for (final t in await db.allTiles()) t.id: t};
    expect(local['c']!.position, 0);
    expect(local['c']!.userPositioned, isTrue);
  });
}
