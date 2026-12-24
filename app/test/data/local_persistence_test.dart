// Everything the user can save in local mode survives closing the app: a
// real database file is written, closed, opened again and read.
import 'dart:convert' show latin1;
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/block_sources.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/memory_api.dart';
import 'package:second_brain/data/on_device_db.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/block_values.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/dashboard/grid_layout.dart';
import 'package:second_brain/features/dashboard/quick_add.dart';
import 'package:second_brain/features/local_mode/manual_entry.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/block_data.dart';

import '../helpers/local_mode.dart';

final now = DateTime(2026, 12, 23, 10);

/// Local mode never opens a connection: any try fails the test.
class _NoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      throw TestFailure('local mode used the network');
}

/// The app on one database file; [restart] is closing and opening it.
class PhoneApp {
  PhoneApp(this.file);

  final File file;
  late OnDeviceDb db;
  late ProviderContainer c;

  Future<void> start() async {
    db = OnDeviceDb(NativeDatabase(file), clock: () => now);
    c = ProviderContainer(
      overrides: [...localOverrides(db, clock: () => now).cast()],
    );
    c
      ..listen(authUserProvider, (_, _) {})
      ..listen(dashboardTilesProvider, (_, _) {})
      ..listen(blockDataProvider, (_, _) {})
      ..listen(inboxProvider, (_, _) {});
    await c.read(authUserProvider.future);
    await settle();
  }

  Future<void> settle() => pumpEventQueue(times: 60);

  Future<void> stop() async {
    c.dispose();
    await db.close();
  }

  Future<void> restart() async {
    await settle();
    await stop();
    await start();
  }

  ManualEntry get entry => c.read(manualEntryProvider)!;
  DashboardTiles get tiles => c.read(dashboardTilesProvider.notifier);
  EntryActions get actions => c.read(entryActionsProvider);

  Tile tile(String title) =>
      c.read(dashboardTilesProvider).firstWhere((t) => t.title == title);

  List<String> get order => [
    for (final t in orderTiles(c.read(dashboardTilesProvider))) t.title,
  ];

  List<ListEntry> entries(String title) => [
    for (final (_, e) in actions.entriesOf(tile(title).id)) e,
  ];

  List<String> labels(String title) => [
    for (final e in entries(title)) '${e.done ? 'x ' : ''}${e.label}',
  ];
}

void main() {
  late PhoneApp app;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    HttpOverrides.global = _NoNetwork();
    addTearDown(() => HttpOverrides.global = null);
    final dir = Directory.systemTemp.createTempSync('second_brain');
    addTearDown(() => dir.deleteSync(recursive: true));
    app = PhoneApp(File('${dir.path}/local.sqlite'));
    await app.start();
    addTearDown(app.stop);
  });

  test('tiles: add, rename, tint, size, order, hide, undo, delete', () async {
    expect(app.order, ['Na dziś', 'Bare minimum']);
    await app.entry.addTile(TileTemplate.tasks, 'Dom');
    await app.entry.addTile(TileTemplate.shopping, 'Zakupy');
    await app.entry.addTile(TileTemplate.ideas, 'Pomysły 💡');
    await app.restart();
    expect(app.order, [
      'Na dziś',
      'Dom',
      'Zakupy',
      'Pomysły 💡',
      'Bare minimum',
    ]);

    final dom = app.tile('Dom').id;
    app.tiles
      ..rename(dom, 'Mieszkanie')
      ..setTint(dom, TileTint.blush)
      ..setSize(dom, TileSize.large)
      ..moveBy(dom, 1);
    await app.restart();
    expect(app.order.sublist(1, 4), ['Zakupy', 'Mieszkanie', 'Pomysły 💡']);
    final changed = app.tile('Mieszkanie');
    expect((changed.tint, changed.size), (TileTint.blush, TileSize.large));

    app.tiles.setTileState(dom, TileState.archived);
    await app.restart();
    expect(app.order, isNot(contains('Mieszkanie')));
    app.tiles.setTileState(dom, TileState.active);
    await app.restart();
    expect(app.order[2], 'Mieszkanie', reason: 'back in its place');

    await app.entry.deleteTile(dom);
    await app.restart();
    expect(app.order, ['Na dziś', 'Zakupy', 'Pomysły 💡', 'Bare minimum']);
  });

  test('inbox → task; check, edit, move, delete and every undo', () async {
    await app.c.read(quickAddProvider).submit('oddać książkę 📚');
    await app.restart();
    final inbox = app.c.read(inboxProvider).value!.single;
    expect(inbox.title, 'oddać książkę 📚');

    await app.entry.save(
      EntryDraft(kind: EntryKind.task, title: inbox.title, date: '2026-12-23'),
      inbox: inbox,
    );
    await app.entry.addTile(TileTemplate.tasks, 'Praca');
    await app.restart();
    expect(app.c.read(inboxProvider).value, isEmpty);
    expect(app.labels('Na dziś'), ['oddać książkę 📚']);
    expect(app.labels('Zadania'), ['oddać książkę 📚']);

    await app.actions.toggle(
      app.tile('Na dziś').id,
      2,
      app.entries('Na dziś').single,
    );
    await app.restart();
    expect(app.labels('Zadania'), ['x oddać książkę 📚']);
    await app.actions.toggle(
      app.tile('Na dziś').id,
      2,
      app.entries('Na dziś').single,
    );
    await app.restart();
    expect(app.labels('Zadania'), ['oddać książkę 📚']);

    await app.entry.update(
      'items',
      inbox.id,
      EntryDraft(
        kind: EntryKind.reminder,
        title: 'oddać książki',
        tileId: app.tile('Zadania').id,
        date: '2026-12-24',
        time: '17:30',
      ),
    );
    await app.restart();
    final item = await app.db.select(app.db.items).getSingle();
    expect(
      (item.title, item.dueDate, item.dueTime),
      ('oddać książki', '2026-12-24', '17:30'),
    );
    expect(app.labels('Na dziś'), isEmpty);

    await app.actions.move(
      app.tile('Zadania').id,
      1,
      app.entries('Zadania').single,
      app.tile('Praca').id,
    );
    await app.restart();
    expect(app.labels('Praca'), ['oddać książki']);

    final undo = await app.actions.delete(
      app.tile('Praca').id,
      1,
      app.entries('Praca').single,
    );
    await app.settle();
    expect(app.labels('Praca'), isEmpty);
    await undo!();
    await app.restart();
    expect(app.labels('Praca'), ['oddać książki']);
  });

  test('shopping, pantry, routine with a streak, event, measurements, '
      'slider, facts and hours', () async {
    await app.entry.save(
      const EntryDraft(kind: EntryKind.shopping, title: 'mleko'),
    );
    await app.entry.save(
      const EntryDraft(
        kind: EntryKind.product,
        title: 'ser',
        category: 'dairy',
      ),
    );
    await app.entry.save(
      const EntryDraft(
        kind: EntryKind.routine,
        title: 'spacer',
        timeOfDay: 'evening',
      ),
    );
    await app.entry.save(
      const EntryDraft(
        kind: EntryKind.event,
        title: 'Urodziny Oli',
        date: '1990-12-25',
        yearly: true,
      ),
    );
    final weight = await app.entry.addTile(
      TileTemplate.metric,
      'Waga',
      unit: 'kg',
    );
    await app.entry.save(
      EntryDraft(
        kind: EntryKind.measurement,
        tileId: weight.id,
        value: 71.5,
        date: '2026-12-20',
      ),
    );
    await app.entry.save(
      EntryDraft(kind: EntryKind.measurement, tileId: weight.id, value: 71),
    );
    final mood = await app.entry.addTile(TileTemplate.slider, 'Nastrój');
    await app.settle();
    await app.actions.setSlider(mood, mood.blocks.first, 7);
    final routine = await app.db.select(app.db.routines).getSingle();
    // Yesterday's check-off, then today's by a tap.
    await app.db.insertRow('routine_logs', {
      'id': routineLogId(routine.id, '2026-12-22'),
      'user_id': routine.userId,
      'routine_id': routine.id,
      'done_on': '2026-12-22',
      'done_at': '2026-12-22T18:00:00.000Z',
    });
    await app.actions.toggle(
      app.tile('Rutyny').id,
      1,
      app.entries('Rutyny').single,
    );
    final api = app.c.read(memoryApiProvider)! as LocalMemoryApi;
    await api.add('Nie jem orzechów');
    await app.db.patchRow('profiles', routine.userId, {'quiet_from': '21:00'});

    await app.restart();
    expect(app.labels('Zakupy'), ['mleko']);
    expect(app.labels('Lodówka'), ['ser']);
    expect(app.labels('Rutyny'), ['x spacer']);
    expect(app.labels('Na dziś'), ['x spacer']);
    final data = app.c.read(blockDataProvider);
    expect(data[app.tile('Rutyny').id]!.whereType<StatData>().single.streak, 2);
    final events = app.c
        .read(dashboardTilesProvider)
        .firstWhere((t) => tileLists(t, EntryKind.event));
    expect(
      data[events.id]!.whereType<CountdownData>().single.date,
      DateTime(2026, 12, 25),
    );
    final series = data[app.tile('Waga').id]!
        .whereType<MetricSeriesData>()
        .single;
    expect(series.unit, 'kg');
    expect([for (final p in series.points) p.value], [71.5, 71.0]);
    expect(data[app.tile('Nastrój').id]!.first, isA<SliderData>());
    expect((data[app.tile('Nastrój').id]!.first! as SliderData).value, 7);
    expect(
      (await app.c.read(memoryApiProvider)!.list()).single.fact,
      'Nie jem orzechów',
    );
    final profile = await app.db.select(app.db.profiles).getSingle();
    expect(profile.quietFrom, '21:00');
    expect(profile.id, routine.userId, reason: 'the same user for good');
    expect(await app.db.pendingOutbox(), isEmpty);
  });

  test(
    'the app killed in the middle of a save: all of it or nothing',
    () async {
      await app.entry.addTile(TileTemplate.tasks, 'Dom');
      await app.settle();
      final copy = File('${app.file.path}.killed');
      await expectLater(
        app.db.transaction(() async {
          await app.entry.save(
            const EntryDraft(kind: EntryKind.task, title: 'pranie'),
          );
          await app.entry.deleteTile(app.tile('Dom').id);
          // What is on the disk at this very moment.
          app.file.copySync(copy.path);
          for (final ext in ['-journal', '-wal']) {
            final f = File('${app.file.path}$ext');
            if (f.existsSync()) f.copySync('${copy.path}$ext');
          }
          throw const FormatException('killed');
        }),
        throwsFormatException,
      );
      for (final file in [copy, app.file]) {
        final db = OnDeviceDb(NativeDatabase(file), clock: () => now);
        await db.ensureUser();
        expect(
          [for (final t in await db.allTiles()) t.title],
          ['Na dziś', 'Bare minimum', 'Dom'],
        );
        expect(await db.select(db.items).get(), isEmpty);
        final check = await db
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(check.data.values.single, 'ok');
        await db.close();
      }
    },
  );

  test('a slider moved again after its point was deleted is saved', () async {
    final mood = await app.entry.addTile(TileTemplate.slider, 'Nastrój');
    await app.settle();
    await app.actions.setSlider(mood, mood.blocks.first, 4);
    final id = (await app.db.select(app.db.metricEntries).getSingle()).id;
    await app.actions.deleteMeasurements([id]);
    await app.actions.setSlider(mood, mood.blocks.first, 8);
    await app.restart();
    final entry = await app.db.select(app.db.metricEntries).getSingle();
    expect((entry.value, entry.deletedAt), (8, null));
  });

  test('deleting everything works also while a notification button reads '
      'the file', () async {
    await app.c.read(quickAddProvider).submit('sekret');
    final other = OnDeviceDb(NativeDatabase(app.file), clock: () => now);
    addTearDown(other.close);
    await app.db.customStatement('PRAGMA busy_timeout = 0');
    final wiped = other.transaction(() async {
      await other.select(other.items).get();
      await other.customStatement('PRAGMA user_version');
      await expectLater(app.db.wipe(), throwsA(anything));
      // Nothing half deleted: it can be tried again.
      expect(await other.select(other.items).get(), hasLength(1));
    });
    await wiped;
    await app.db.wipe();
    expect(await app.db.select(app.db.items).get(), isEmpty);
    expect(
      app.file.readAsStringSync(encoding: latin1),
      isNot(contains('sekret')),
    );
  });

  test('a fast double check-off or slider move keeps one row', () async {
    await app.entry.save(
      const EntryDraft(kind: EntryKind.routine, title: 'spacer'),
    );
    final mood = await app.entry.addTile(TileTemplate.slider, 'Nastrój');
    await app.settle();
    final tile = app.tile('Rutyny').id;
    final e = app.entries('Rutyny').single;
    await Future.wait([
      app.actions.toggle(tile, 1, e),
      app.actions.toggle(tile, 1, e),
      app.actions.setSlider(mood, mood.blocks.first, 4),
      app.actions.setSlider(mood, mood.blocks.first, 5),
    ]);
    await app.restart();
    expect(await app.db.select(app.db.routineLogs).get(), hasLength(1));
    final entry = await app.db.select(app.db.metricEntries).getSingle();
    expect(entry.value, 5);
    expect(
      BlockSources(
        await app.db.sourceSnapshot(),
        now,
      ).todayEntry('nastroj')?.value,
      5,
    );
  });
}
