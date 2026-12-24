// Entries and tiles made by hand (92.3): everything saved can be seen on a
// tile, and every save can be undone.
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/block_sources.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/on_device_db.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/local_mode/manual_entry.dart';
import 'package:second_brain/tiles/block_data.dart';

import '../../helpers/local_mode.dart';

void main() {
  // Wednesday.
  var now = DateTime(2026, 12, 23, 10);
  late OnDeviceDb db;
  late ManualEntry entry;

  setUp(() async {
    now = DateTime(2026, 12, 23, 10);
    db = memoryOnDeviceDb(clock: () => now);
    entry = ManualEntry(db, await db.ensureUser(), () => now);
  });

  /// Labels listed on the tile called [title].
  Future<List<String>> shown(String title) async {
    final tile = (await db.allTiles()).firstWhere((t) => t.title == title);
    final values = BlockSources(
      await db.sourceSnapshot(),
      now,
    ).forTiles([tile])[tile.id]!;
    return [
      for (final v in values)
        if (v is EntriesData)
          for (final e in v.entries) e.label,
    ];
  }

  Future<Item> inbox(String title) async {
    await db.insertRow('items', {
      'id': 'inbox-$title',
      'user_id': entry.userId,
      'kind': 'inbox',
      'title': title,
    });
    return (db.select(
      db.items,
    )..where((i) => i.title.equals(title))).getSingle();
  }

  test('every kind of tile keeps the tile contract and comes last, before '
      'Bare minimum', () async {
    for (final t in TileTemplate.values) {
      final tile = await entry.addTile(t, 'Kafelek ${t.name}');
      final read = (await db.allTiles()).firstWhere((x) => x.id == tile.id);
      expect(read.blocks.length, tile.blocks.length, reason: t.name);
      expect(read.blocks.length, lessThanOrEqualTo(3), reason: 'medium');
      expect(entryKindFor(read), isNotNull, reason: t.name);
    }
    final positions = [
      for (final t in await db.allTiles())
        if (t.pinned == TilePinned.none) t.position,
    ];
    expect(positions.toSet().length, TileTemplate.values.length);
  });

  test('two tiles with one name get different keys; neighbours get '
      'different tints', () async {
    final a = await entry.addTile(TileTemplate.tasks, 'Łazienka');
    final b = await entry.addTile(TileTemplate.tasks, 'Łazienka');
    expect(a.key, 'lazienka');
    expect(b.key, 'lazienka_2');
    expect(a.tint, isNot(b.tint));
    expect(keyFromName('2026!'), 'tile_2026');
  });

  test('two metric tiles never share measurements by accident; a deleted '
      'one comes back with its history', () async {
    Future<List<double>> values(Tile tile) async => [
      for (final p
          in (BlockSources(
                    await db.sourceSnapshot(),
                    now,
                  ).forTiles([tile])[tile.id]!.single!
                  as MetricSeriesData)
              .points)
        p.value,
    ];
    Future<void> measure(Tile tile, double value) => entry.save(
      EntryDraft(kind: EntryKind.measurement, tileId: tile.id, value: value),
    );
    // Names without a letter, or alike for the first 32 letters.
    const long = 'Ciśnienie rano przed śniadaniem i kawą';
    for (final (a, b) in [('🏃', '😴'), ('$long lewa', '$long prawa')]) {
      final first = await entry.addTile(TileTemplate.metric, a);
      final second = await entry.addTile(TileTemplate.metric, b);
      await measure(first, 5);
      expect(await values(first), [5]);
      expect(await values(second), isEmpty, reason: '$a / $b');
    }
    // The same name while the first tile is in use: a separate metric.
    final weight = await entry.addTile(TileTemplate.metric, 'Waga');
    await measure(weight, 70);
    final again = await entry.addTile(TileTemplate.metric, 'Waga');
    expect(await values(again), isEmpty);
    await entry.deleteTile(again.id);
    await entry.deleteTile(weight.id);
    expect(await values(await entry.addTile(TileTemplate.metric, 'waga')), [
      70,
    ]);
  });

  test('every birthday is listed, also the thirtieth', () async {
    for (var i = 1; i <= 30; i++) {
      await entry.save(
        EntryDraft(
          kind: EntryKind.event,
          title: 'osoba $i',
          date: '1990-01-${i.toString().padLeft(2, '0')}',
          yearly: true,
        ),
      );
    }
    final tile = (await db.allTiles()).firstWhere(
      (t) => tileLists(t, EntryKind.event),
    );
    expect(await shown(tile.title), hasLength(30));
  });

  test('an inbox entry becomes a task, a purchase or a reminder on a tile '
      'made for it, and can go back', () async {
    final milk = await inbox('mleko');
    final added = await entry.save(
      const EntryDraft(kind: EntryKind.shopping, title: 'mleko'),
      inbox: milk,
    );
    expect(added.tileTitle, 'Zakupy');
    expect(await shown('Zakupy'), ['mleko']);
    await added.undo();
    expect(await shown('Zakupy'), isEmpty);
    final back = await db.select(db.items).getSingle();
    expect((back.kind, back.tileId, back.deletedAt), ('inbox', null, null));

    await entry.save(
      const EntryDraft(
        kind: EntryKind.reminder,
        title: 'odebrać paczkę',
        date: '2026-12-23',
        time: '18:00',
      ),
      inbox: await inbox('paczka'),
    );
    expect(await shown('Zadania'), ['odebrać paczkę']);
    expect(await shown('Na dziś'), ['odebrać paczkę']);

    // A task tile does not take purchases.
    await entry.save(
      const EntryDraft(kind: EntryKind.shopping, title: 'chleb'),
    );
    expect(await shown('Zakupy'), ['chleb']);

    // To another tile of the same kind.
    final home = await entry.addTile(TileTemplate.tasks, 'Dom');
    await entry.save(
      EntryDraft(kind: EntryKind.task, title: 'pranie', tileId: home.id),
      inbox: await inbox('pranie'),
    );
    expect(await shown('Dom'), ['pranie']);
    expect(await shown('Zadania'), ['odebrać paczkę']);
  });

  test('an inbox entry becomes an event; undo brings the entry back', () async {
    final added = await entry.save(
      const EntryDraft(
        kind: EntryKind.event,
        title: 'Urodziny mamy',
        date: '1970-05-05',
        yearly: true,
      ),
      inbox: await inbox('mama 5 maja'),
    );
    expect(await shown('Urodziny i wydarzenia'), ['Urodziny mamy']);
    expect((await db.select(db.items).getSingle()).deletedAt, isNotNull);
    await added.undo();
    expect(await shown('Urodziny i wydarzenia'), isEmpty);
    expect((await db.select(db.items).getSingle()).deletedAt, isNull);
  });

  test('routines of every schedule; bare minimum has its own tile', () async {
    Future<Routine> add(
      String title,
      Repeat repeat, {
      bool bare = false,
    }) async {
      await entry.save(
        EntryDraft(
          kind: EntryKind.routine,
          title: title,
          repeat: repeat,
          bareMinimum: bare,
          timeOfDay: 'evening',
        ),
      );
      return (db.select(
        db.routines,
      )..where((r) => r.title.equals(title))).getSingle();
    }

    final daily = await add('woda', const OnDays(), bare: true);
    expect((daily.rrule, daily.nextDueOn), ('FREQ=DAILY', '2026-12-23'));
    expect(await shown('Bare minimum'), ['woda']);

    final gym = await add('siłownia', const OnDays({5, 1}));
    expect(gym.rrule, 'FREQ=WEEKLY;BYDAY=MO,FR');
    expect((gym.startsOn, gym.nextDueOn), ('2026-12-23', '2026-12-25'));
    final sheets = await add('pościel', const EveryDays(14));
    expect((sheets.intervalDays, sheets.nextDueOn), (14, '2026-12-23'));
    final run = await add('bieganie', const TimesAWeek(3));
    expect((run.quotaCount, run.nextDueOn), (3, null));
    expect(await shown('Rutyny'), hasLength(3));

    // Editing the schedule moves the next day at once.
    await entry.update(
      'routines',
      gym.id,
      const EntryDraft(
        kind: EntryKind.routine,
        title: 'siłownia',
        repeat: OnDays({6}),
      ),
    );
    final edited = await (db.select(
      db.routines,
    )..where((r) => r.id.equals(gym.id))).getSingle();
    expect(edited.nextDueOn, '2026-12-26');
  });

  test('measurements: today and an earlier day, series on the tile', () async {
    final weight = await entry.addTile(TileTemplate.metric, 'Waga', unit: 'kg');
    await entry.save(
      EntryDraft(
        kind: EntryKind.measurement,
        tileId: weight.id,
        value: 71.5,
        date: '2026-12-20',
      ),
    );
    final today = await entry.save(
      EntryDraft(
        kind: EntryKind.measurement,
        tileId: weight.id,
        value: 71,
        date: '2026-12-23',
      ),
    );
    Future<MetricSeriesData> series() async =>
        BlockSources(
              await db.sourceSnapshot(),
              now,
            ).forTiles([weight])[weight.id]!.first!
            as MetricSeriesData;
    expect([for (final p in (await series()).points) p.value], [71.5, 71]);
    expect((await series()).unit, 'kg');
    await today.undo();
    expect((await series()).points.single.day, DateTime(2026, 12, 20));
  });

  test('pantry by hand: estimate from the category, bought again after it '
      'ran out', () async {
    await entry.save(
      const EntryDraft(
        kind: EntryKind.product,
        title: 'Mleko',
        category: 'dairy',
      ),
    );
    expect(await shown('Lodówka'), ['Mleko']);
    var milk = await db.select(db.pantryItems).getSingle();
    expect(
      milk.estimatedGoneAt!.difference(milk.addedAt),
      const Duration(hours: 5 * 24),
    );
    // Still there: nothing changes, no second row.
    final undo = await entry.addProduct('mleka');
    expect((await db.select(db.pantryItems).getSingle()).timesAdded, 1);
    await undo();

    now = DateTime(2027, 1, 10, 10);
    await entry.addProduct('mleko');
    milk = await db.select(db.pantryItems).getSingle();
    expect((milk.timesAdded, milk.category), (2, 'dairy'));
    expect(milk.addedAt.toLocal(), now);
    expect(shelfLife('dairy', 3, 9, 5), 7, reason: 'staple: the middle');
  });

  test('deleting a tile takes its entries along, never the pantry', () async {
    final home = await entry.addTile(TileTemplate.tasks, 'Dom');
    await entry.save(
      EntryDraft(kind: EntryKind.task, title: 'pranie', tileId: home.id),
    );
    await entry.save(const EntryDraft(kind: EntryKind.product, title: 'ryż'));
    expect(await entry.contentsOf(home.id), 1);
    await entry.deleteTile(home.id);
    expect((await db.allTiles()).any((t) => t.id == home.id), isFalse);
    final item = await db.select(db.items).getSingle();
    expect(item.deletedAt, isNotNull);
    expect(item.tileId, isNull, reason: 'no link to a missing tile');
    expect(await shown('Lodówka'), ['ryż']);
  });
}
