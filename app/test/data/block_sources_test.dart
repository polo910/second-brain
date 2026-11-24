import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/block_sources.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/tile.dart' as model;
import 'package:second_brain/features/dashboard/block_values.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/block_data.dart';

final created = DateTime.utc(2026, 11, 1);

Item item(
  String id,
  String title, {
  String kind = 'task',
  String? due,
  String? dueTime,
  DateTime? doneAt,
  DateTime? deletedAt,
  String? tileId,
}) => Item(
  id: id,
  userId: 'u',
  tileId: tileId,
  kind: kind,
  title: title,
  dueDate: due,
  dueTime: dueTime,
  priority: 2,
  doneAt: doneAt,
  resurfaceCount: 0,
  deletedAt: deletedAt,
  createdAt: created,
  updatedAt: created,
);

Routine routine(
  String id,
  String title, {
  String kind = 'interval',
  String? nextDue,
  int? quota,
  bool bare = false,
  String? timeOfDay,
  String? tileId,
}) => Routine(
  id: id,
  userId: 'u',
  tileId: tileId,
  title: title,
  scheduleKind: kind,
  rrule: kind == 'fixed' ? 'FREQ=DAILY' : null,
  startsOn: '2026-11-01',
  intervalDays: kind == 'interval' ? 2 : null,
  quotaCount: quota,
  quotaPeriod: 'week',
  timeOfDay: timeOfDay,
  isBareMinimum: bare,
  active: true,
  nextDueOn: nextDue,
  createdAt: created,
  updatedAt: created,
);

RoutineLog log(String routineId, String day) => RoutineLog(
  id: 'log-$routineId-$day',
  userId: 'u',
  routineId: routineId,
  doneOn: day,
  doneAt: created,
);

Event event(
  String id,
  String title,
  String date, {
  bool yearly = false,
  String? tileId,
}) => Event(
  id: id,
  userId: 'u',
  tileId: tileId,
  title: title,
  date: date,
  yearly: yearly,
  remindDaysBefore: '[7,1,0]',
  createdAt: created,
  updatedAt: created,
);

model.Tile tile(String id, List<model.Block> blocks) => model.Tile(
  id: id,
  userId: 'u',
  key: id,
  title: id,
  icon: 'sparkle',
  tint: TileTint.sky,
  size: model.TileSize.large,
  position: 0,
  blocks: blocks,
);

const todayBlocks = [
  model.Block(
    type: model.BlockType.progress,
    variant: 'bar',
    source: model.Source(kind: model.SourceKind.today),
  ),
  model.Block(
    type: model.BlockType.checklist,
    source: model.Source(kind: model.SourceKind.today),
  ),
];

// Tuesday 24 Nov 2026, 10:00 local.
final now = DateTime(2026, 11, 24, 10);

List<String> labels(BlockData? d) => [
  for (final e in (d as EntriesData).entries) e.label,
];

void main() {
  group('userDay', () {
    test('day starts at day_rollover, not midnight', () {
      expect(
        userDay(DateTime(2026, 11, 24, 0, 30), '04:00'),
        DateTime(2026, 11, 23),
      );
      expect(
        userDay(DateTime(2026, 11, 24, 3, 59), '04:00'),
        DateTime(2026, 11, 23),
      );
      expect(
        userDay(DateTime(2026, 11, 24, 4, 0), '04:00'),
        DateTime(2026, 11, 24),
      );
      expect(
        userDay(DateTime(2026, 11, 24, 1, 0), '00:00'),
        DateTime(2026, 11, 24),
      );
      expect(
        userDay(DateTime(2026, 11, 24, 5, 10), '05:30'),
        DateTime(2026, 11, 23),
      );
    });

    test('a routine checked at 00:30 counts for the ending day', () {
      final snap = SourceSnapshot(
        routines: [routine('r', 'Zęby', kind: 'fixed', nextDue: '2026-11-25')],
        logs: [log('r', '2026-11-23')],
      );
      final s = BlockSources(snap, DateTime(2026, 11, 24, 0, 30));
      expect(s.loggedToday(snap.routines.single), isTrue);
    });
  });

  group('today source', () {
    final snap = SourceSnapshot(
      items: [
        item('i1', 'Pranie', due: '2026-11-24', dueTime: '18:00'),
        item('i2', 'Rachunek', due: '2026-11-20'), // stays, never "overdue"
        item('i3', 'Jutro', due: '2026-11-25'),
        item(
          'i4',
          'Zrobione dziś',
          due: '2026-11-24',
          doneAt: DateTime(2026, 11, 24, 8),
        ),
        item(
          'i5',
          'Zrobione wczoraj',
          due: '2026-11-23',
          doneAt: DateTime(2026, 11, 23, 20),
        ),
        item(
          'i6',
          'Usunięte',
          due: '2026-11-24',
          deletedAt: DateTime(2026, 11, 24, 9),
        ),
        item('i7', 'Pomysł', kind: 'idea', due: '2026-11-24'),
        item('i8', 'Bez terminu'),
      ],
      routines: [
        routine('r1', 'Włosy', nextDue: '2026-11-23', timeOfDay: 'evening'),
        routine('r2', 'Paznokcie', kind: 'fixed', nextDue: '2026-11-28'),
        routine(
          'r3',
          'Zęby',
          kind: 'fixed',
          nextDue: '2026-11-24',
          timeOfDay: 'morning',
        ),
      ],
      logs: [log('r3', '2026-11-24')],
    );
    final t = tile('today', todayBlocks);
    final values = BlockSources(snap, now).forTiles([t])['today']!;

    test('checklist: tasks due today or earlier, done today, routines due', () {
      expect(labels(values[1]), [
        'Rachunek',
        'Zrobione dziś',
        'Pranie',
        'Zęby',
        'Włosy',
      ]);
    });

    test('progress counts done of all', () {
      final p = values[0] as ProgressData;
      expect([p.done, p.total], [2, 5]);
    });

    test('entries know their source', () {
      final entries = (values[1] as EntriesData).entries;
      expect(entries.first.source, EntrySource.item);
      expect(entries.last.source, EntrySource.routine);
    });
  });

  group('items, routines and events sources', () {
    test('items: tile and backlog scopes, item_kind filter', () {
      final snap = SourceSnapshot(
        items: [
          item('a', 'Mleko', kind: 'shopping', tileId: 'shop'),
          item(
            'b',
            'Chleb',
            kind: 'shopping',
            tileId: 'shop',
            doneAt: DateTime(2026, 11, 20),
          ),
          item('c', 'Notatka', kind: 'note', tileId: 'shop'),
          item('d', 'Kiedyś: półka'),
        ],
      );
      final s = BlockSources(snap, now);
      final shop = tile('shop', const [
        model.Block(
          type: model.BlockType.chips,
          source: model.Source(
            kind: model.SourceKind.items,
            scope: 'tile',
            itemKind: 'shopping',
          ),
        ),
        model.Block(
          type: model.BlockType.checklist,
          source: model.Source(kind: model.SourceKind.items, scope: 'backlog'),
        ),
      ]);
      final v = s.forTiles([shop])['shop']!;
      expect(labels(v[0]), ['Mleko'], reason: 'done long ago is hidden');
      expect(labels(v[1]), ['Kiedyś: półka']);
    });

    test('routines: bare minimum, interval waits, quota per week', () {
      final snap = SourceSnapshot(
        routines: [
          routine('w', 'Woda', bare: true, nextDue: '2026-11-30'),
          routine(
            'l',
            'Leki',
            bare: true,
            kind: 'fixed',
            nextDue: '2026-11-24',
          ),
          routine('g', 'Trening', kind: 'quota', quota: 2),
          routine('h', 'Włosy', nextDue: '2026-11-22'),
        ],
        logs: [
          log('w', '2026-11-24'),
          log('g', '2026-11-23'), // Monday
          log('g', '2026-11-24'), // Tuesday → quota met, but done today
        ],
      );
      final s = BlockSources(snap, now);
      final bare = tile('bm', const [
        model.Block(
          type: model.BlockType.progress,
          source: model.Source(
            kind: model.SourceKind.routines,
            scope: 'bare_minimum',
          ),
        ),
      ]);
      final p = s.forTiles([bare])['bm']![0] as ProgressData;
      expect([p.done, p.total], [1, 2]);
      expect(
        s.dueToday().map((r) => r.id),
        unorderedEquals(['w', 'l', 'g', 'h']),
      );

      final next = BlockSources(
        SourceSnapshot(routines: snap.routines, logs: snap.logs),
        DateTime(2026, 11, 25, 10),
      );
      expect(
        next.dueToday().map((r) => r.id),
        isNot(contains('g')),
        reason: 'quota of 2 already met this week',
      );
    });

    test('events: countdown to the nearest, yearly and 29 February', () {
      final snap = SourceSnapshot(
        events: [
          event('e1', 'Urodziny mamy', '1960-11-28', yearly: true),
          event('e2', 'Dentysta', '2026-12-02'),
          event('e3', 'Minęło', '2026-11-01'),
          event('e4', 'Bartek', '2000-02-29', yearly: true, tileId: 'bd'),
        ],
      );
      final s = BlockSources(snap, now);
      final all = tile('all', const [
        model.Block(
          type: model.BlockType.countdown,
          source: model.Source(kind: model.SourceKind.events, scope: 'all'),
        ),
      ]);
      final c = s.forTiles([all])['all']![0] as CountdownData;
      expect(c.title, 'Urodziny mamy');
      expect(c.daysFrom(now), 4);
      // 2027 is not a leap year: 29 Feb falls on 28 Feb.
      expect(s.nextOccurrence(snap.events[3]), DateTime(2027, 2, 28));
      expect(s.nextOccurrence(snap.events[2]), isNull);
    });
  });

  group('signed in: values from the local db and entry actions', () {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

    test('computed values update and toggles go to the outbox', () async {
      final db = LocalDb(NativeDatabase.memory());
      addTearDown(db.close);
      await db.saveTiles([tile('today', todayBlocks)]);
      await db.into(db.items).insert(item('i1', 'Pranie', due: '2026-11-24'));
      await db
          .into(db.routines)
          .insert(routine('r1', 'Zęby', kind: 'fixed', nextDue: '2026-11-24'));

      final container = ProviderContainer(
        overrides: [
          localDbProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(blockDataProvider, (_, _) {});
      addTearDown(sub.close);
      Future<ProgressData> progress() async {
        for (var i = 0; i < 20; i++) {
          await pumpEventQueue();
          final v = container.read(blockDataProvider)['today'];
          if (v != null) return v[0] as ProgressData;
        }
        throw StateError('no values');
      }

      expect((await progress()).done, 0);
      expect((await progress()).total, 2);

      final actions = container.read(entryActionsProvider);
      final entries = actions.entriesOf('today');
      await actions.toggle(
        'today',
        1,
        entries.firstWhere((e) => e.$2.id == 'i1').$2,
      );
      await actions.toggle(
        'today',
        1,
        entries.firstWhere((e) => e.$2.id == 'r1').$2,
      );
      await pumpEventQueue();
      expect((await progress()).done, 2);

      final outbox = await db.pendingOutbox();
      expect(
        outbox.map((o) => '${o.op} ${o.target}'),
        containsAll(['patch items', 'upsert routine_logs']),
      );
      final logRow = jsonDecode(outbox.last.payload) as Map<String, dynamic>;
      expect(logRow['done_on'], '2026-11-24');

      // Unchecking the routine removes today's log.
      final again = container.read(entryActionsProvider).entriesOf('today');
      await actions.toggle(
        'today',
        1,
        again.firstWhere((e) => e.$2.id == 'r1').$2,
      );
      expect(await db.select(db.routineLogs).get(), isEmpty);
      expect((await db.pendingOutbox()).last.op, 'delete');
    });
  });
}
