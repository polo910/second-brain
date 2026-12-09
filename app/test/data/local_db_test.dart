import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/dashboard/grid_layout.dart';
import 'package:second_brain/features/dashboard/reorder.dart';
import 'package:second_brain/theme/tokens.dart';

Tile tile(String id, int position, {TileState state = TileState.active}) =>
    Tile(
      id: id,
      userId: 'u1',
      key: id,
      title: 'Kafelek $id',
      icon: 'sparkle',
      tint: TileTint.sky,
      size: TileSize.medium,
      position: position,
      state: state,
      blocks: const [
        Block(type: BlockType.status),
        Block(
          type: BlockType.progress,
          variant: 'bar',
          source: Source(kind: SourceKind.today),
        ),
      ],
      statusText: 'Dziś spokojnie.',
      statusValidUntil: DateTime.utc(2026, 11, 25, 3),
      nextUp: const NextUp(text: 'pranie', durationMin: 10),
    );

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late LocalDb db;

  setUp(() => db = LocalDb(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('tiles round-trip through the local database', () async {
    final original = tile('a', 3);
    await db.saveTiles([original]);
    final back = (await db.allTiles()).single;
    expect(back.toJson(), original.toJson());
  });

  test('saveTiles upserts by id', () async {
    await db.saveTiles([tile('a', 0)]);
    await db.saveTiles([tile('a', 5).copyWith(title: 'Nowy')]);
    final all = await db.allTiles();
    expect(all, hasLength(1));
    expect(all.single.title, 'Nowy');
    expect(all.single.position, 5);
  });

  test('watchTiles emits changes, archived included', () async {
    final seen = <List<String>>[];
    final sub = db.watchTiles().listen(
      (t) => seen.add([for (final x in t) x.id]),
    );
    await pumpEventQueue();
    await db.saveTiles([tile('a', 0), tile('b', 1, state: TileState.archived)]);
    await pumpEventQueue();
    await sub.cancel();
    expect(seen.first, isEmpty);
    expect(seen.last, unorderedEquals(['a', 'b']));
  });

  test('clearAll empties every table', () async {
    await db.saveTiles([tile('a', 0)]);
    await db.clearAll();
    expect(await db.allTiles(), isEmpty);
  });

  test('keepOnlyUser: own data stays, another account\'s data goes '
      '(session ended without signing out, spec 12)', () async {
    await db.saveTiles([tile('a', 0)], previous: const {});
    expect(await db.keepOnlyUser('u1'), false);
    expect(await db.allTiles(), hasLength(1));
    expect(await db.pendingOutbox(), isNotEmpty);

    expect(await db.keepOnlyUser('u2'), true);
    expect(await db.allTiles(), isEmpty);
    // u1's unsent changes are not sent with u2's session either.
    expect(await db.pendingOutbox(), isEmpty);
    expect(await db.keepOnlyUser('u2'), false);
  });

  test('signed in: dashboard tiles come from and go to the local db', () async {
    await db.saveTiles([tile('a', 0), tile('b', 1), tile('c', 2)]);
    final container = ProviderContainer(
      overrides: [localDbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final sub = container.listen(dashboardTilesProvider, (_, _) {});
    addTearDown(sub.close);
    expect(container.read(dashboardTilesProvider), isEmpty);
    await pumpEventQueue();
    expect(draggableOrder(container.read(dashboardTilesProvider)), [
      'a',
      'b',
      'c',
    ]);

    container.read(dashboardTilesProvider.notifier).moveBy('c', -2);
    expect(draggableOrder(container.read(dashboardTilesProvider)), [
      'c',
      'a',
      'b',
    ], reason: 'shown at once');
    await pumpEventQueue();
    final saved = {for (final t in await db.allTiles()) t.id: t};
    expect(saved['c']!.position, 0);
    expect(saved['c']!.userPositioned, isTrue);
    expect([for (final t in orderTiles(saved.values)) t.id], ['c', 'a', 'b']);
    final outbox = await db.pendingOutbox();
    expect(outbox.single.op, 'rpc');
    expect(jsonDecode(outbox.single.payload), {
      'ids': ['c', 'a', 'b'],
    });
  });

  test('demo mode (no db) keeps sample tiles in memory', () {
    final container = ProviderContainer(
      overrides: [localDbProvider.overrideWithValue(null)],
    );
    addTearDown(container.dispose);
    expect(container.read(dashboardTilesProvider), isNotEmpty);
  });
}
