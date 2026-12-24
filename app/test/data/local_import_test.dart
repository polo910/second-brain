// Moving local data to an account (92.6): new ids and owner, links kept,
// repeatable without doubles, the phone's copy goes away only after the
// server took everything.
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show SizedBox;
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/local_import.dart';
import 'package:second_brain/data/on_device_db.dart';
import 'package:second_brain/data/prefs.dart';
import 'package:second_brain/data/realtime.dart' show changeFeedProvider;
import 'package:second_brain/data/sync.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/local_mode/manual_entry.dart';
import 'package:second_brain/features/onboarding/auth_gate.dart';
import 'package:second_brain/features/onboarding/local_import_screen.dart';
import 'package:second_brain/features/onboarding/welcome_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../features/settings/privacy_section_test.dart' show FakeAuth;
import '../helpers/local_mode.dart';
import '../helpers/pump_app.dart';
import 'realtime_test.dart' show FakeFeed;
import 'sync_test.dart' show FakeRemote;

/// Checks what Postgres would: unique keys, parents and owners.
class StrictRemote extends FakeRemote {
  StrictRemote(this.userId);
  String userId;

  static const _parents = {
    'tile_id': 'tiles',
    'routine_id': 'routines',
    'metric_id': 'metrics',
  };

  Never _refuse(String code) =>
      throw PostgrestException(message: 'refused', code: code);

  Map<String, Map<String, dynamic>> rows(String t) =>
      super.tables.putIfAbsent(t, () => {});

  @override
  Future<void> upsert(String table, Map<String, dynamic> row) async {
    if (!online) return super.upsert(table, row);
    final id = row['id'] as String;
    if (row['user_id'] != userId) _refuse('42501');
    final old = rows(table)[id];
    if (old != null && old['user_id'] != userId) _refuse('42501');
    for (final MapEntry(key: column, value: parent) in _parents.entries) {
      final ref = row[column];
      if (ref == null) continue;
      if (rows(parent)[ref] == null) _refuse('23503');
      if (rows(parent)[ref]!['user_id'] != userId) _refuse('42501');
    }
    bool same(Map<String, dynamic> r, List<String> columns) =>
        r['id'] != id && columns.every((c) => r[c] == row[c]);
    final unique = switch (table) {
      'tiles' || 'metrics' => ['user_id', 'key'],
      'routine_logs' => ['routine_id', 'done_on'],
      _ => null,
    };
    if (unique != null && rows(table).values.any((r) => same(r, unique))) {
      _refuse('23505');
    }
    await super.upsert(table, row);
  }

  /// What `handle_new_user` creates.
  void signUp(String user) {
    const t = '2026-11-24T12:00:00.000Z';
    rows('profiles')[user] = {'id': user, 'updated_at': t};
    for (final key in ['today', 'bare_minimum']) {
      rows('tiles')['$key-$user'] = {
        'id': '$key-$user',
        'user_id': user,
        'key': key,
        'title': key,
        'position': 0,
        'pinned': key == 'today' ? 'top' : 'bottom',
        'updated_at': t,
      };
    }
  }

  Iterable<Map<String, dynamic>> mine(String table) =>
      rows(table).values.where((r) => r['user_id'] == userId);
}

const user = '11111111-1111-4111-8111-111111111111';
const other = '22222222-2222-4222-8222-222222222222';
final now = DateTime(2026, 12, 23, 10);

/// The app closes the local file after each look; in memory that would
/// lose it.
class KeptDb extends OnDeviceDb {
  KeptDb() : super(NativeDatabase.memory(), clock: () => now) {
    addTearDown(super.close);
  }

  @override
  Future<void> close() async {}
}

/// Local data of every kind.
Future<OnDeviceDb> filledLocal([OnDeviceDb? into]) async {
  final db = into ?? memoryOnDeviceDb(clock: () => now);
  final id = await db.ensureUser();
  await db.patchRow('profiles', id, {
    'display_name': 'Ola',
    'quiet_from': '23:00',
    'onboarded_at': '2026-12-23T08:00:00.000Z',
  });
  final entry = ManualEntry(db, id, () => now);
  final home = await entry.addTile(TileTemplate.tasks, 'Dom');
  await entry.save(
    EntryDraft(
      kind: EntryKind.reminder,
      title: 'pranie',
      tileId: home.id,
      date: '2026-12-23',
      time: '18:00',
    ),
  );
  final gone = await entry.save(
    EntryDraft(kind: EntryKind.task, title: 'usunięte', tileId: home.id),
  );
  await gone.undo();
  await db.insertRow('items', {
    'id': '33333333-3333-4333-8333-333333333333',
    'user_id': id,
    'kind': 'inbox',
    'title': 'zadzwonić',
    'details': 'zadzwonić do Kasi',
    'created_at': '2026-12-20T10:00:00.000Z',
    'updated_at': '2026-12-20T10:00:00.000Z',
  });
  await entry.save(
    const EntryDraft(kind: EntryKind.routine, title: 'woda', bareMinimum: true),
  );
  final routine = await db.select(db.routines).getSingle();
  await db.insertRow('routine_logs', {
    'id': routineLogId(routine.id, '2026-12-23'),
    'user_id': id,
    'routine_id': routine.id,
    'done_on': '2026-12-23',
    'done_at': '2026-12-23T09:00:00.000Z',
  });
  await entry.save(
    const EntryDraft(
      kind: EntryKind.event,
      title: 'Urodziny mamy',
      date: '1970-05-05',
      yearly: true,
    ),
  );
  await entry.addTile(TileTemplate.slider, 'Energia');
  final metric = await db.select(db.metrics).getSingle();
  await db.insertRow('metric_entries', {
    'id': sliderEntryId(id, metric.key, '2026-12-23'),
    'user_id': id,
    'metric_id': metric.id,
    'value': 7,
    'recorded_at': now.toUtc().toIso8601String(),
  });
  await entry.save(const EntryDraft(kind: EntryKind.product, title: 'mleko'));
  await db.insertRow('memory_facts', {
    'id': '44444444-4444-4444-8444-444444444444',
    'user_id': id,
    'fact': 'Lubi herbatę',
  });
  return db;
}

LocalDb accountDb() {
  final db = LocalDb(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}

const dataTables = [
  'tiles',
  'items',
  'routines',
  'routine_logs',
  'events',
  'metrics',
  'metric_entries',
  'pantry_items',
  'memory_facts',
];

Map<String, int> counts(StrictRemote r) => {
  for (final t in dataTables) t: r.mine(t).length,
};

/// Two fixed tiles + Dom, Urodziny, Energia, Lodówka.
const expected = {
  'tiles': 6,
  'items': 2,
  'routines': 1,
  'routine_logs': 1,
  'events': 1,
  'metrics': 1,
  'metric_entries': 1,
  'pantry_items': 1,
  'memory_facts': 1,
};

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<(LocalDb, StrictRemote, SyncService)> signedIn(String id) async {
    final remote = StrictRemote(id)..signUp(id);
    final db = accountDb();
    final sync = SyncService(db, remote);
    await sync.pull();
    return (db, remote, sync);
  }

  test('everything arrives with the new owner, links and profile', () async {
    final local = await filledLocal();
    final (db, remote, sync) = await signedIn(user);
    await copyToAccount(local, db, user, now);
    expect(await importResult(db), ImportResult.waiting);
    await sync.syncNow();
    expect(await db.pendingOutbox(), isEmpty);
    expect(await importResult(db), ImportResult.done);
    expect(counts(remote), expected);

    final tiles = {for (final t in remote.mine('tiles')) t['key']: t};
    final task = remote.mine('items').firstWhere((i) => i['kind'] == 'task');
    expect(task['title'], 'pranie');
    expect((task['due_date'], task['due_time']), ('2026-12-23', '18:00'));
    expect(task['tile_id'], tiles['dom']!['id']);
    final inbox = remote.mine('items').firstWhere((i) => i['kind'] == 'inbox');
    expect(inbox['details'], 'zadzwonić do Kasi');
    expect(inbox['created_at'], '2026-12-20T10:00:00.000Z');
    final routine = remote.mine('routines').single;
    final log = remote.mine('routine_logs').single;
    expect(log['routine_id'], routine['id']);
    expect(log['id'], routineLogId(routine['id'] as String, '2026-12-23'));
    final metric = remote.mine('metrics').single;
    expect(metric['id'], metricIdFor(user, 'energia'));
    final value = remote.mine('metric_entries').single;
    expect(value['metric_id'], metric['id']);
    expect(value['id'], sliderEntryId(user, 'energia', '2026-12-23'));
    expect(remote.mine('events').single['remind_days_before'], [7, 1, 0]);
    expect(remote.mine('events').single['yearly'], isTrue);
    final profile = remote.rows('profiles')[user]!;
    expect((profile['display_name'], profile['quiet_from']), ('Ola', '23:00'));
    expect(profile['onboarded_at'], isNotNull);
    // Not a single id of the phone's user is left.
    final ids = {
      for (final t in dataTables)
        for (final r in remote.mine(t)) r['id'],
    };
    for (final t in await local.allTiles()) {
      expect(ids, isNot(contains(t.id)));
    }
  });

  test('cut off halfway, signed out, imported again: no doubles, nothing '
      'missing', () async {
    final local = await filledLocal();
    final (first, remote, sync) = await signedIn(user);
    await copyToAccount(local, first, user, now);
    remote.dropAfter = 9;
    await sync.syncNow();
    expect(await importResult(first), ImportResult.waiting);
    expect(counts(remote), isNot(expected));

    // The queue goes out later by itself …
    remote
      ..online = true
      ..dropAfter = null;
    await sync.syncNow();
    expect(counts(remote), expected);

    // … or signing out threw it away and everything is imported again.
    final (second, _, _) = await signedIn(other);
    await second.clearAll();
    final again = SyncService(second, remote);
    await again.pull();
    await copyToAccount(local, second, user, now);
    await copyToAccount(local, second, user, now);
    await again.syncNow();
    expect(await second.pendingOutbox(), isEmpty);
    expect(counts(remote), expected);
  });

  test('what changed on the account meanwhile is not overwritten', () async {
    final local = await filledLocal();
    final (db, remote, sync) = await signedIn(user);
    await copyToAccount(local, db, user, now);
    await sync.syncNow();
    final id =
        remote.mine('items').firstWhere((i) => i['kind'] == 'task')['id']
            as String;
    await db.patchRow('items', id, {'title': 'pranie i prasowanie'});
    await copyToAccount(local, db, user, now);
    await sync.syncNow();
    expect(remote.rows('items')[id]!['title'], 'pranie i prasowanie');
  });

  test('an account with the same tile name and metric: the tile stays '
      'separate, the metric goes on', () async {
    final local = await filledLocal();
    final (db, remote, sync) = await signedIn(user);
    await remote.upsert('tiles', {
      'id': 'server-dom',
      'user_id': user,
      'key': 'dom',
      'title': 'Dom',
      'icon': 'house',
      'tint': 'sky',
      'size': 'medium',
      'position': 4,
      'blocks': <Object>[],
    });
    await remote.upsert('metrics', {
      'id': 'server-energy',
      'user_id': user,
      'key': 'energia',
      'label': 'Energia',
    });
    await sync.pull();
    await copyToAccount(local, db, user, now);
    await sync.syncNow();
    expect(await importResult(db), ImportResult.done);
    expect(
      remote.mine('tiles').where((t) => t['title'] == 'Dom'),
      hasLength(2),
    );
    expect(remote.mine('metrics').single['id'], 'server-energy');
    expect(remote.mine('metric_entries').single['metric_id'], 'server-energy');
    final mine = await db.allTiles();
    final dom = mine.firstWhere((t) => t.key.startsWith('dom_'));
    expect(dom.position, greaterThan(4));
    expect(dom.state, TileState.active);
  });

  test('half sent to one account, then moved to another one', () async {
    final local = await filledLocal();
    final (first, remote, sync) = await signedIn(user);
    await copyToAccount(local, first, user, now);
    remote.dropAfter = 9;
    await sync.syncNow();
    remote
      ..online = true
      ..dropAfter = null
      ..userId = other
      ..signUp(other);
    // The fake returns every row; RLS would return only the user's own.
    final second = accountDb();
    for (final t in ['profiles', 'tiles']) {
      await second.applyRemoteRows(t, [
        for (final r in remote.rows(t).values)
          if (r['id'] == other || r['user_id'] == other) r,
      ]);
    }
    await copyToAccount(local, second, other, now);
    await SyncService(second, remote).push();
    expect(await importResult(second), ImportResult.done);
    expect(counts(remote), expected);
  });

  group('in the app', () {
    Future<(ProviderContainer, StrictRemote, OnDeviceDb, LocalDb)> app({
      bool flag = true,
    }) async {
      SharedPreferences.setMockInitialValues({
        if (flag) localDataPrefKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final local = await filledLocal(KeptDb());
      final remote = StrictRemote(user)..signUp(user);
      final account = accountDb();
      final c = ProviderContainer(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          authServiceProvider.overrideWithValue(FakeAuth()),
          authUserProvider.overrideWithValue(
            const AsyncData(AuthUser(id: user)),
          ),
          localDbProvider.overrideWithValue(account),
          remoteStoreProvider.overrideWithValue(remote),
          openOnDeviceDbProvider.overrideWithValue(() => local),
        ],
      );
      addTearDown(c.dispose);
      c.listen(localImportProvider, (_, _) {});
      await c.read(localImportProvider.future);
      return (c, remote, local, account);
    }

    test('no flag: the local file is never opened', () async {
      final (c, _, _, _) = await app(flag: false);
      expect(c.read(localImportProvider).value!.count, 0);
    });

    test('asks; offline nothing changes; online moves and only then empties '
        'the phone', () async {
      final (c, remote, local, account) = await app();
      final offer = c.read(localImportProvider).value!;
      expect((offer.ask, offer.count), (true, 11));

      remote.online = false;
      await expectLater(
        c.read(localImportProvider.notifier).start(),
        throwsException,
      );
      expect(await account.pendingOutbox(), isEmpty);
      expect(c.read(localImportProvider).value!.ask, isTrue);

      // The connection drops after the download, while sending.
      remote
        ..online = true
        ..dropAfter = 14;
      await c.read(localImportProvider.notifier).start();
      await pumpEventQueue(times: 200);
      expect(c.read(localImportProvider).value!.ask, isFalse);
      expect(await account.pendingOutbox(), isNotEmpty);
      expect(await local.select(local.items).get(), isNotEmpty);

      remote
        ..online = true
        ..dropAfter = null;
      await c.read(syncServiceProvider)!.syncNow();
      await pumpEventQueue(times: 200);
      expect(counts(remote), expected);
      expect(await local.select(local.items).get(), isEmpty);
      expect(await local.select(local.profiles).get(), isEmpty);
      expect(c.read(prefsProvider)!.getBool(localDataPrefKey), isNull);
      expect(await account.select(account.items).get(), hasLength(2));
      expect(await importResult(account), ImportResult.none);
    });

    test('entries added on the phone while an import was waiting are not '
        'deleted with the copy', () async {
      final (c, remote, local, account) = await app();
      remote.dropAfter = 14;
      await c.read(localImportProvider.notifier).start();
      await pumpEventQueue(times: 200);
      expect(await account.pendingOutbox(), isNotEmpty);

      // Back to the version without an account for a while.
      final id = (await local.select(local.profiles).getSingle()).id;
      await ManualEntry(
        local,
        id,
        DateTime.now,
      ).save(const EntryDraft(kind: EntryKind.task, title: 'dodane później'));
      final laundry = (await local.select(local.items).get()).firstWhere(
        (i) => i.title == 'pranie',
      );
      await local.patchRow('items', laundry.id, {
        'done_at': DateTime.now().toUtc().toIso8601String(),
      });
      remote
        ..online = true
        ..dropAfter = null;
      await c.read(syncServiceProvider)!.syncNow();
      await pumpEventQueue(times: 200);
      expect(await account.pendingOutbox(), isEmpty);
      final kept = await local.select(local.items).get();
      expect(kept.map((i) => i.title), contains('dodane później'));
      expect(c.read(prefsProvider)!.getBool(localDataPrefKey), isTrue);
      expect(c.read(localImportProvider).value!.count, greaterThan(0));

      // Moving again brings only the new one, no doubles.
      await c.read(localImportProvider.notifier).start();
      await pumpEventQueue(times: 200);
      final titles = [for (final r in remote.mine('items')) r['title']];
      expect(titles..sort(), ['dodane później', 'pranie', 'zadzwonić']);
      final sent = remote
          .mine('items')
          .firstWhere((r) => r['title'] == 'pranie');
      expect(sent['done_at'], isNotNull, reason: 'the later edit came along');
      expect(await local.select(local.items).get(), isEmpty);
    });

    test('a refused row keeps the copy on the phone', () async {
      final (c, remote, local, account) = await app();
      final product = await local.select(local.pantryItems).getSingle();
      remote.rejected.add(importedId(user, product.id));
      await c.read(localImportProvider.notifier).start();
      for (var i = 0; i < maxRejectedAttempts + 1; i++) {
        await c.read(syncServiceProvider)!.syncNow();
      }
      await pumpEventQueue(times: 200);
      expect(await account.pendingOutbox(), isEmpty);
      expect(await local.select(local.items).get(), isNotEmpty);
      final state = c.read(localImportProvider).value!;
      expect((state.count, state.ask), (11, false));
      expect(c.read(prefsProvider)!.getBool(localDataPrefKey), isTrue);
    });

    test(
      '"Nie teraz" is remembered; Settings can still move the data',
      () async {
        final (c, _, local, _) = await app();
        await c.read(localImportProvider.notifier).later();
        c.invalidate(localImportProvider);
        final state = await c.read(localImportProvider.future);
        expect((state.count, state.ask), (11, false));
        expect(await local.select(local.items).get(), isNotEmpty);
      },
    );
  });

  testWidgets('after signing in the app asks before the welcome screen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({localDataPrefKey: true});
    final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
    final local = await filledLocal(KeptDb());
    final remote = StrictRemote(user)..signUp(user);
    // Closed inside the test: its streams live in the test's fake time.
    final account = LocalDb(NativeDatabase.memory());
    await pumpThemed(
      tester,
      const AuthGate(),
      overrides: [
        ...localOverrides(account),
        localModeProvider.overrideWithValue(false),
        prefsProvider.overrideWithValue(prefs),
        authServiceProvider.overrideWithValue(FakeAuth()),
        authUserProvider.overrideWithValue(const AsyncData(AuthUser(id: user))),
        remoteStoreProvider.overrideWithValue(remote),
        changeFeedProvider.overrideWithValue(FakeFeed()),
        openOnDeviceDbProvider.overrideWithValue(() => local),
      ],
    );
    await settle(tester);
    expect(find.byType(LocalImportScreen), findsOneWidget);
    expect(find.textContaining('11 rzeczy'), findsOneWidget);
    await tester.tap(find.text('Przenieś'));
    await settle(tester, frames: 60);
    expect(find.byType(LocalImportScreen), findsNothing);
    expect(find.byType(WelcomeScreen), findsNothing, reason: 'set up already');
    expect(find.text('Dom'), findsOneWidget);
    expect(counts(remote), expected);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    await account.close();
  });
}
