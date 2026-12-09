import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/sync.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/features/dashboard/block_values.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/tiles/block_data.dart';

import '../../data/sync_test.dart' show FakeRemote;

/// Spec 8.6: checking off and editing offline write locally first and
/// queue the operation with an id made in the app; sending it again is safe.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late LocalDb db;
  late FakeRemote remote;
  late SyncService sync;
  late ProviderContainer c;

  setUp(() async {
    db = LocalDb(NativeDatabase.memory());
    remote = FakeRemote()..online = false;
    sync = SyncService(db, remote);
    c = ProviderContainer(
      overrides: [
        localDbProvider.overrideWithValue(db),
        syncServiceProvider.overrideWithValue(sync),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 8, 12)),
      ],
    );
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
    await db
        .into(db.routines)
        .insert(
          RoutinesCompanion.insert(
            id: 'r1',
            userId: 'u1',
            title: 'Zęby',
            scheduleKind: 'fixed',
            startsOn: '2026-11-01',
          ),
        );
    // The server already knows both rows (from an earlier sync).
    remote.tables['items'] = {
      'i1': {'id': 'i1', 'title': 'Pranie', 'updated_at': '2026-12-01T00:00Z'},
    };
    remote.tables['routines'] = {
      'r1': {'id': 'r1', 'title': 'Zęby', 'updated_at': '2026-12-01T00:00Z'},
    };
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });

  test(
    'offline check-off and rename: local first, queued, replay-safe',
    () async {
      final actions = c.read(entryActionsProvider);
      const item = ListEntry(
        id: 'i1',
        label: 'Pranie',
        source: EntrySource.item,
      );
      const routine = ListEntry(
        id: 'r1',
        label: 'Zęby',
        source: EntrySource.routine,
      );

      await actions.toggle('t', 0, item);
      await actions.toggle('t', 0, routine);
      await actions.rename('t', 0, item, 'Pranie ręczników');
      await Future<void>.delayed(Duration.zero); // the failed syncNow

      // Local database already has the changes.
      final i = await db.select(db.items).getSingle();
      expect(i.doneAt, isNotNull);
      expect(i.title, 'Pranie ręczników');
      final log = await db.select(db.routineLogs).getSingle();
      expect(log.doneOn, '2026-12-08');
      expect(log.id, matches(RegExp(r'^[0-9a-f-]{36}$')), reason: 'app UUID');

      // Outbox: one operation each, with the record id.
      final queued = await db.pendingOutbox();
      expect(queued.map((o) => '${o.target}:${o.op}:${o.rowId}'), [
        'items:patch:i1',
        'routine_logs:upsert:${log.id}',
        'items:patch:i1',
      ]);
      expect(
        (jsonDecode(queued[1].payload) as Map<String, dynamic>)['id'],
        log.id,
      );
      expect(remote.tables['routine_logs'], isNull, reason: 'still offline');

      // Back online. The first answer is lost: the server got the changes,
      // the outbox did not hear back, so everything is sent again.
      remote.online = true;
      for (final o in queued) {
        final p = jsonDecode(o.payload) as Map<String, dynamic>;
        o.op == 'upsert'
            ? await remote.upsert(o.target, p)
            : await remote.patch(o.target, o.rowId, p);
      }
      expect(await sync.push(), 3);
      expect(await db.pendingOutbox(), isEmpty);

      expect(remote.tables['routine_logs'], hasLength(1));
      expect(remote.tables['routine_logs']![log.id]!['done_on'], '2026-12-08');
      expect(remote.tables['items']!['i1']!['title'], 'Pranie ręczników');
      expect(remote.tables['items']!['i1']!['done_at'], isNotNull);
    },
  );

  test('conflict on pull: newer updated_at wins, per record', () async {
    final actions = c.read(entryActionsProvider);
    const item = ListEntry(id: 'i1', label: 'Pranie', source: EntrySource.item);
    await actions.toggle('t', 0, item); // offline, local updated_at = now
    await Future<void>.delayed(Duration.zero);

    // Another device renamed it earlier (older than our check-off).
    remote.online = true;
    remote.tables['items']!['i1'] = {
      'id': 'i1',
      'user_id': 'u1',
      'kind': 'task',
      'priority': 2,
      'resurface_count': 0,
      'created_at': '2026-12-01T00:00:00Z',
      'title': 'Stare pranie',
      'done_at': null,
      'updated_at': DateTime.now()
          .toUtc()
          .subtract(const Duration(hours: 1))
          .toIso8601String(),
    };
    await sync.pull();
    var i = await db.select(db.items).getSingle();
    expect(i.doneAt, isNotNull, reason: 'older server row must not undo it');
    expect(i.title, 'Pranie');

    // A later change on the server wins.
    remote.tables['items']!['i1'] = {
      ...remote.tables['items']!['i1']!,
      'title': 'Pranie jutro',
      'updated_at': DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 5))
          .toIso8601String(),
    };
    await sync.pull();
    i = await db.select(db.items).getSingle();
    expect(i.title, 'Pranie jutro');
    expect(i.doneAt, isNull);
  });

  test('deleting an entry is soft; the row stays for "Cofnij"', () async {
    final actions = c.read(entryActionsProvider);
    for (final (id, src) in [
      ('i1', EntrySource.item),
      ('r1', EntrySource.routine),
    ]) {
      final undo = await actions.delete(
        't',
        0,
        ListEntry(id: id, label: id, source: src),
      );
      expect(undo, isNotNull);
      await undo!();
    }
    await Future<void>.delayed(Duration.zero);

    final queued = await db.pendingOutbox();
    expect(queued.map((o) => o.op).toSet(), {
      'patch',
    }, reason: 'no hard delete');
    expect(queued.map((o) => '${o.target}:${o.rowId}:${o.payload}'), [
      startsWith('items:i1:{"deleted_at":"20'),
      startsWith('items:i1:{"deleted_at":null,"updated_at":"20'),
      startsWith('routines:r1:{"deleted_at":"20'),
      startsWith('routines:r1:{"deleted_at":null,"updated_at":"20'),
    ]);
    expect(await db.select(db.items).get(), hasLength(1));
    expect((await db.select(db.items).getSingle()).deletedAt, isNull);

    // Deleted, synced: the server keeps the row with deleted_at set
    // (a plain UPDATE for the other device), and undo clears it.
    remote.online = true;
    await actions.delete(
      't',
      0,
      const ListEntry(id: 'i1', label: 'Pranie', source: EntrySource.item),
    );
    await sync.push();
    expect(remote.tables['items']!['i1']!['deleted_at'], isNotNull);
    expect((await db.select(db.items).getSingle()).deletedAt, isNotNull);
  });

  test('same routine checked on two devices offline: one log', () async {
    final db2 = LocalDb(NativeDatabase.memory());
    addTearDown(db2.close);
    await db2
        .into(db2.routines)
        .insert(
          RoutinesCompanion.insert(
            id: 'r1',
            userId: 'u1',
            title: 'Zęby',
            scheduleKind: 'fixed',
            startsOn: '2026-11-01',
          ),
        );
    final c2 = ProviderContainer(
      overrides: [
        localDbProvider.overrideWithValue(db2),
        syncServiceProvider.overrideWithValue(SyncService(db2, remote)),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 8, 12)),
      ],
    );
    addTearDown(c2.dispose);
    const r = ListEntry(id: 'r1', label: 'Zęby', source: EntrySource.routine);
    await c.read(entryActionsProvider).toggle('t', 0, r);
    await c2.read(entryActionsProvider).toggle('t', 0, r);
    await Future<void>.delayed(Duration.zero);

    final a = await db.select(db.routineLogs).getSingle();
    final b = await db2.select(db2.routineLogs).getSingle();
    expect(a.id, b.id);
    expect(a.id, routineLogId('r1', '2026-12-08'));
    expect(routineLogId('r1', '2026-12-09'), isNot(a.id));
    // Shared vector with the server (`routineLogId` in tools.ts).
    expect(
      routineLogId('11111111-1111-1111-1111-111111111111', '2026-12-09'),
      '0e133647-dfb2-58e6-ae37-f06bc001c47c',
    );

    remote.online = true;
    expect(await sync.push(), 1);
    expect(await SyncService(db2, remote).push(), 1);
    expect(remote.tables['routine_logs'], hasLength(1));
  });

  test('double tap on a routine before the list refreshes: one log', () async {
    final actions = c.read(entryActionsProvider);
    const r = ListEntry(id: 'r1', label: 'Zęby', source: EntrySource.routine);
    // Both taps carry the same (unchecked) entry and run at once.
    await Future.wait([actions.toggle('t', 0, r), actions.toggle('t', 0, r)]);
    await Future<void>.delayed(Duration.zero);
    expect(await db.select(db.routineLogs).get(), hasLength(1));

    remote.online = true;
    await sync.push();
    expect(remote.tables['routine_logs'], hasLength(1));
  });

  test(
    'new metric from the slider on two devices offline: one metric',
    () async {
      const slider = Block(
        type: BlockType.slider,
        metricKey: 'energy',
        min: 1,
        max: 5,
        step: 1,
        label: 'Energia',
      );
      const tile = Tile(
        id: 't',
        userId: 'u1',
        key: 'mood',
        title: 'Energia',
        icon: 'sparkle',
        tint: TileTint.sky,
        size: TileSize.medium,
        position: 0,
        blocks: [slider],
      );
      final db2 = LocalDb(NativeDatabase.memory());
      addTearDown(db2.close);
      final c2 = ProviderContainer(
        overrides: [
          localDbProvider.overrideWithValue(db2),
          syncServiceProvider.overrideWithValue(SyncService(db2, remote)),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 8, 12)),
        ],
      );
      addTearDown(c2.dispose);
      await c.read(entryActionsProvider).setSlider(tile, slider, 3);
      await c2.read(entryActionsProvider).setSlider(tile, slider, 4);
      await Future<void>.delayed(Duration.zero);

      final m1 = await db.select(db.metrics).getSingle();
      final m2 = await db2.select(db2.metrics).getSingle();
      expect(m1.id, m2.id);
      expect(m1.id, metricIdFor('u1', 'energy'));
      expect(metricIdFor('u1', 'sleep'), isNot(m1.id));
      // Shared vector with the server (`metricId` in tools.ts).
      expect(
        metricIdFor('11111111-1111-1111-1111-111111111111', 'energy'),
        'a0b14248-d439-52db-9501-599889d15bf9',
      );
      final e2 = await db2.select(db2.metricEntries).getSingle();
      expect(e2.metricId, m1.id, reason: 'the entry points at the shared one');

      remote.online = true;
      await sync.push();
      await SyncService(db2, remote).push();
      expect(remote.tables['metrics'], hasLength(1));
      expect(remote.tables['metric_entries'], hasLength(1));
      expect(remote.tables['metric_entries']!.values.single['value'], 4);
    },
  );
}
