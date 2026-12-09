import 'dart:convert';
import 'dart:io';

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

final created = DateTime.utc(2026, 11);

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
        userDay(DateTime(2026, 11, 24, 4), '04:00'),
        DateTime(2026, 11, 24),
      );
      expect(
        userDay(DateTime(2026, 11, 24, 1), '00:00'),
        DateTime(2026, 11, 24),
      );
      expect(
        userDay(DateTime(2026, 11, 24, 5, 10), '05:30'),
        DateTime(2026, 11, 23),
      );
    });

    test('daylight saving days: the day is read from the wall clock', () {
      // Warsaw, 2026-03-29: clocks jump 02:00 → 03:00. At 04:30 the day has
      // begun, although only 3 hours have passed since midnight. Run with
      // TZ=Europe/Warsaw to see the old "subtract 4 h" version fail here.
      expect(
        userDay(DateTime(2026, 3, 29, 4, 30), '04:00'),
        DateTime(2026, 3, 29),
      );
      expect(
        userDay(DateTime(2026, 3, 29, 3, 30), '04:00'),
        DateTime(2026, 3, 28),
      );
      // 2026-10-25: 03:00 → 02:00, the 25-hour day.
      expect(
        userDay(DateTime(2026, 10, 25, 3, 59), '04:00'),
        DateTime(2026, 10, 24),
      );
      expect(
        userDay(DateTime(2026, 10, 25, 4), '04:00'),
        DateTime(2026, 10, 25),
      );
      // Across a month and a year.
      expect(userDay(DateTime(2027, 1, 1, 2), '04:00'), DateTime(2026, 12, 31));
      expect(userDay(DateTime(2026, 3, 1, 1), '04:00'), DateTime(2026, 2, 28));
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

      // List entries carry the week's progress only for quota routines.
      final entries = s.routineEntries(s.dueToday());
      final g = entries.firstWhere((e) => e.id == 'g');
      expect([g.weekCount, g.weekGoal], [2, 2]);
      final h = entries.firstWhere((e) => e.id == 'h');
      expect([h.weekCount, h.weekGoal], [null, null]);
      final monday = BlockSources(
        SourceSnapshot(
          routines: snap.routines,
          logs: snap.logs.take(2).toList(),
        ),
        DateTime(2026, 11, 23, 20),
      );
      final early = monday.routineEntries(monday.dueToday());
      expect(
        [early.firstWhere((e) => e.id == 'g').weekCount],
        [1],
        reason: 'only Monday counted on Monday',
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

  group('dates across year end and 29 February (30.6)', () {
    final events = [
      event('jan', 'Nowy rok u Ani', '1990-01-02', yearly: true),
      event('leap', 'Bartek', '2000-02-29', yearly: true),
      event('today', 'Dziś', '1985-12-30', yearly: true),
      event('once', 'Sylwester', '2026-12-31'),
    ];
    final snap = SourceSnapshot(events: events);

    test('a January birthday seen in late December is next year', () {
      final s = BlockSources(snap, DateTime(2026, 12, 30, 12));
      expect(s.nextOccurrence(events[0]), DateTime(2027, 1, 2));
      expect(
        CountdownData(
          title: '',
          date: DateTime(2027, 1, 2),
        ).daysFrom(DateTime(2026, 12, 30, 23, 59)),
        3,
      );
      // On the day itself: today, 0 days.
      expect(s.nextOccurrence(events[2]), DateTime(2026, 12, 30));
      expect(
        CountdownData(
          title: '',
          date: DateTime(2026, 12, 30),
        ).daysFrom(DateTime(2026, 12, 30, 23, 59)),
        0,
      );
      expect(s.nextOccurrence(events[3]), DateTime(2026, 12, 31));
    });

    test('between midnight and 04:00 on 1 January it is still 31 December', () {
      final s = BlockSources(snap, DateTime(2027, 1, 1, 2));
      expect(s.today, DateTime(2026, 12, 31));
      expect(s.nextOccurrence(events[3]), DateTime(2026, 12, 31));
    });

    test('29 February: on the 29th in leap years, 28th otherwise', () {
      expect(
        BlockSources(snap, DateTime(2028, 2)).nextOccurrence(events[1]),
        DateTime(2028, 2, 29),
      );
      // 2100 is not a leap year (divisible by 100).
      expect(
        BlockSources(snap, DateTime(2100, 2)).nextOccurrence(events[1]),
        DateTime(2100, 2, 28),
      );
      // After 28 Feb in a non-leap year: next year's date.
      expect(
        BlockSources(snap, DateTime(2027, 3, 1, 12)).nextOccurrence(events[1]),
        DateTime(2028, 2, 29),
      );
      // Days to it span the leap day correctly.
      expect(
        CountdownData(
          title: '',
          date: DateTime(2028, 3),
        ).daysFrom(DateTime(2028, 2, 28)),
        2,
      );
    });
  });

  group('signed in: values from the local db and entry actions', () {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

    test('slider: one entry per user day, later moves overwrite', () async {
      final db = LocalDb(NativeDatabase.memory());
      addTearDown(db.close);
      const slider = model.Block(
        type: model.BlockType.slider,
        metricKey: 'energy',
        min: 1,
        max: 5,
        step: 1,
        label: 'Energia dziś',
      );
      final energyTile = tile('mood', [slider]);
      var clock = now;
      final container = ProviderContainer(
        overrides: [
          localDbProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => clock),
        ],
      );
      addTearDown(container.dispose);
      final actions = container.read(entryActionsProvider);

      await actions.setSlider(energyTile, slider, 3);
      await actions.setSlider(energyTile, slider, 4);
      final metrics = await db.select(db.metrics).get();
      expect(metrics.single.key, 'energy');
      expect(metrics.single.label, 'Energia dziś');
      var entries = await db.select(db.metricEntries).get();
      expect(entries.single.value, 4);
      var snap = await db.sourceSnapshot();
      expect(
        (BlockSources(snap, clock).forBlock(energyTile, slider)! as SliderData)
            .value,
        4,
      );

      // 01:00 the next night still belongs to the same day; 10:00 does not.
      clock = DateTime(2026, 11, 25, 1);
      await actions.setSlider(energyTile, slider, 2);
      expect((await db.select(db.metricEntries).get()).single.value, 2);
      clock = DateTime(2026, 11, 25, 10);
      await actions.setSlider(energyTile, slider, 5);
      entries = await db.select(db.metricEntries).get();
      expect(entries.map((e) => e.value), unorderedEquals([2, 5]));
      snap = await db.sourceSnapshot();
      expect(snap.metrics.length, 1);

      final outbox = await db.pendingOutbox();
      expect(
        outbox.map((o) => '${o.op} ${o.target}'),
        containsAll([
          'upsert metrics',
          'upsert metric_entries',
          'patch metric_entries',
        ]),
      );
    });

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

  group('metric', () {
    final squat = Metric(
      id: 'm1',
      userId: 'u',
      key: 'squat_kg',
      label: 'Przysiad',
      unit: 'kg',
      showForecast: true,
      updatedAt: created,
    );
    var n = 0;
    MetricEntry entry(DateTime at, double value, {bool deleted = false}) =>
        MetricEntry(
          id: 'e${n++}',
          userId: 'u',
          metricId: 'm1',
          value: value,
          recordedAt: at,
          deletedAt: deleted ? created : null,
          updatedAt: created,
        );
    model.Block chart({
      String agg = 'max',
      String bucket = 'week',
      int range = 56,
    }) => model.Block(
      type: model.BlockType.chart,
      variant: 'line',
      source: model.Source(
        kind: model.SourceKind.metric,
        key: 'squat_kg',
        rangeDays: range,
        agg: agg,
        bucket: bucket,
      ),
    );
    MetricSeriesData series(List<MetricEntry> entries, model.Block b) =>
        BlockSources(
              SourceSnapshot(metrics: [squat], metricEntries: entries),
              now,
            ).forBlock(tile('gym', [b]), b)!
            as MetricSeriesData;

    test('weekly max from Monday, oldest first, deleted ignored', () {
      final data = series([
        entry(DateTime(2026, 11, 16, 18), 75), // Mon
        entry(DateTime(2026, 11, 19, 18), 77.5), // Thu, same week
        entry(DateTime(2026, 11, 23, 18), 80), // Mon this week
        entry(DateTime(2026, 11, 24, 8), 90, deleted: true),
      ], chart());
      expect(data.label, 'Przysiad');
      expect(data.unit, 'kg');
      expect(data.showForecast, isTrue);
      expect(data.points, [
        SeriesPoint(DateTime(2026, 11, 16), 77.5),
        SeriesPoint(DateTime(2026, 11, 23), 80),
      ]);
    });

    test('daily buckets use day_rollover; avg, sum and last', () {
      final entries = [
        entry(DateTime(2026, 11, 22, 20), 6),
        entry(DateTime(2026, 11, 23, 1), 2), // 01:00 belongs to the 22nd
        entry(DateTime(2026, 11, 23, 9), 7),
      ];
      expect(series(entries, chart(agg: 'avg', bucket: 'day')).points, [
        SeriesPoint(DateTime(2026, 11, 22), 4),
        SeriesPoint(DateTime(2026, 11, 23), 7),
      ]);
      expect(
        series(entries, chart(agg: 'sum', bucket: 'day')).points.first.value,
        8,
      );
      expect(
        series(entries, chart(agg: 'last', bucket: 'day')).points.first.value,
        2,
      );
    });

    test('range_days cuts old entries; more than 12 buckets are joined', () {
      final daily = [
        for (var i = 0; i < 20; i++)
          entry(DateTime(2026, 11, 24 - i, 12), i.toDouble()),
      ];
      final data = series(daily, chart(agg: 'last', bucket: 'day', range: 30));
      // 20 days in runs of 2: the whole range, not only the last 12 days.
      expect(data.points.length, 10);
      expect(data.points.first, SeriesPoint(DateTime(2026, 11, 6), 18));
      expect(data.points.last, SeriesPoint(DateTime(2026, 11, 24), 0));
      expect(series(daily, chart(bucket: 'day', range: 3)).points.length, 3);
    });

    test('40 daily entries: 6–12 points from the first to the last week', () {
      final daily = [
        for (var i = 0; i < 40; i++)
          entry(DateTime(2026, 11, 24 - i, 12), 100 - i.toDouble()),
      ];
      final avg = series(daily, chart(agg: 'avg', bucket: 'day'));
      expect(avg.points.length, inInclusiveRange(6, 12));
      // Runs of 4 days, the newest run ends today.
      expect(avg.points.last, SeriesPoint(DateTime(2026, 11, 24), 98.5));
      expect(avg.points.first.day, DateTime(2026, 10, 19));
      final sum = series(daily, chart(agg: 'sum', bucket: 'day'));
      expect(
        sum.points.fold<double>(0, (a, p) => a + p.value),
        [for (var i = 0; i < 40; i++) 100 - i].reduce((a, b) => a + b),
      );
    });

    test('forecast only for metrics that show it', () {
      final weekly = [
        for (var i = 0; i < 6; i++)
          entry(DateTime(2026, 10, 19 + 7 * i, 18), 70 + 2.0 * i),
      ];
      final data = series(weekly, chart());
      expect(
        data.forecast!.points.first,
        SeriesPoint(DateTime(2026, 11, 30), 82),
      );
      expect(data.forecast!.month, '2026-12');
      final flat = BlockSources(
        SourceSnapshot(
          metrics: [squat.copyWith(showForecast: false)],
          metricEntries: weekly,
        ),
        now,
      ).metricSeries(chart().source!)!;
      expect(flat.forecast, isNull);
    });

    test('week bars: 7 days ending today, 0 on empty days', () {
      const b = model.Block(
        type: model.BlockType.chart,
        variant: 'week_bars',
        source: model.Source(
          kind: model.SourceKind.metric,
          key: 'squat_kg',
          agg: 'sum',
        ),
      );
      final data = series([
        entry(DateTime(2026, 11, 17, 18), 50), // 8 days ago: out
        entry(DateTime(2026, 11, 18, 18), 10),
        entry(DateTime(2026, 11, 24, 8), 20),
        entry(DateTime(2026, 11, 24, 9), 5),
      ], b);
      expect(data.points.length, 7);
      expect(data.points.first, SeriesPoint(DateTime(2026, 11, 18), 10));
      expect(data.points.last, SeriesPoint(DateTime(2026, 11, 24), 25));
      expect(data.points[3].value, 0);
    });

    test('unknown metric or no entries', () {
      final b = chart();
      final none = BlockSources(const SourceSnapshot(), now);
      expect(none.forBlock(tile('gym', [b]), b), isNull);
      expect(series([], b).points, isEmpty);
    });

    test('stat: latest value, last 7 days and streak', () {
      const b = model.Block(
        type: model.BlockType.stat,
        variant: 'number',
        source: model.Source(kind: model.SourceKind.metric, key: 'squat_kg'),
      );
      final s = BlockSources(
        SourceSnapshot(
          metrics: [squat],
          metricEntries: [
            entry(DateTime(2026, 11, 20, 18), 75),
            entry(DateTime(2026, 11, 22, 18), 77.5),
            entry(DateTime(2026, 11, 23, 18), 80),
          ],
        ),
        now,
      );
      final data = s.forBlock(tile('gym', [b]), b)! as StatData;
      expect(data.value, 80);
      expect(data.unit, 'kg');
      expect(data.label, 'Przysiad');
      // 18..24 Nov: measured on 20, 22, 23; today (24) still open.
      expect(data.last7, [false, false, true, false, true, true, false]);
      expect(data.streak, 2);
    });

    test('stat streak from routines of a tile', () {
      const b = model.Block(
        type: model.BlockType.stat,
        variant: 'streak',
        source: model.Source(kind: model.SourceKind.routines, scope: 'tile'),
      );
      final snap = SourceSnapshot(
        routines: [
          routine('r', 'Woda', tileId: 'water'),
          routine('x', 'Inna'),
        ],
        logs: [
          for (final d in [
            '2026-11-21',
            '2026-11-22',
            '2026-11-23',
            '2026-11-24',
          ])
            log('r', d),
          log('x', '2026-11-19'),
        ],
      );
      final data =
          BlockSources(snap, now).forBlock(tile('water', [b]), b)! as StatData;
      expect(data.value, isNull);
      expect(data.streak, 4);
      expect(data.last7, [false, false, false, true, true, true, true]);
    });
  });

  test('day counting survives the spring clock change: 28.03 is not '
      'skipped in the streak and the last 7 days (run with '
      'TZ=Europe/Warsaw to see it on a phone time zone)', () {
    const b = model.Block(
      type: model.BlockType.stat,
      variant: 'streak',
      source: model.Source(kind: model.SourceKind.routines, scope: 'tile'),
    );
    final snap = SourceSnapshot(
      routines: [routine('r', 'Woda', tileId: 'water')],
      logs: [
        for (final d in [
          '2027-03-26',
          '2027-03-27',
          '2027-03-29',
          '2027-03-30',
        ])
          log('r', d),
      ],
    );
    final data =
        BlockSources(
              snap,
              DateTime(2027, 3, 30, 12),
            ).forBlock(tile('water', [b]), b)!
            as StatData;
    // 24..30 March: done on 26, 27, 29, 30 — not on 28.
    expect(data.last7, [false, false, true, true, false, true, true]);
    expect(data.streak, 2);
    // Calendar arithmetic only: a day minus 24 h lands on 23:00 of the
    // day before on clock-change days.
    expect(
      File('lib/data/block_sources.dart').readAsStringSync(),
      isNot(contains('Duration(days')),
    );
  });

  group('pantry', () {
    PantryItem pantry(
      String id,
      String name, {
      DateTime? goneAt,
      String status = 'in_stock',
    }) => PantryItem(
      id: id,
      userId: 'u',
      name: name,
      category: 'dairy',
      timesAdded: 1,
      addedAt: created,
      estimatedGoneAt: goneAt,
      status: status,
      updatedAt: created,
    );
    final snap = SourceSnapshot(
      pantry: [
        pantry('k', 'kasza', goneAt: DateTime(2027, 1, 20)),
        pantry('m', 'mleko', goneAt: DateTime(2026, 11, 24, 8)), // passed
        pantry('c', 'chleb', goneAt: DateTime(2026, 11, 25, 9)), // within a day
        pantry('j', 'jajka', goneAt: DateTime(2026, 11, 20), status: 'gone'),
        pantry('s', 'sól'),
      ],
    );
    model.Block chips(String filter) => model.Block(
      type: model.BlockType.chips,
      source: model.Source(kind: model.SourceKind.pantry, filter: filter),
    );

    test('running_out: estimate passed or within a day, soonest first', () {
      final s = BlockSources(snap, now);
      final b = chips('running_out');
      expect(labels(s.forBlock(tile('pantry', [b]), b)), ['mleko', 'chleb']);
      final all = chips('all');
      expect(labels(s.forBlock(tile('pantry', [all]), all)), [
        'mleko',
        'chleb',
        'kasza',
        'sól',
      ]);
      final e = (s.forBlock(tile('pantry', [b]), b)! as EntriesData).entries;
      expect(e.first.source, EntrySource.pantry);
      final flags = (s.forBlock(tile('pantry', [all]), all)! as EntriesData)
          .entries
          .map((e) => e.runningOut);
      expect(flags, [true, true, false, false], reason: 'spec 10.5');
    });

    test('tapping a product marks it gone; delete is undoable', () async {
      final db = LocalDb(NativeDatabase.memory());
      addTearDown(db.close);
      for (final p in snap.pantry) {
        await db.into(db.pantryItems).insert(p);
      }
      final container = ProviderContainer(
        overrides: [
          localDbProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);
      final actions = container.read(entryActionsProvider);
      const milk = ListEntry(
        id: 'm',
        label: 'mleko',
        source: EntrySource.pantry,
      );
      await actions.toggle('pantry', 1, milk);
      var rows = await db.select(db.pantryItems).get();
      expect(rows.firstWhere((r) => r.id == 'm').status, 'gone');

      const bread = ListEntry(
        id: 'c',
        label: 'chleb',
        source: EntrySource.pantry,
      );
      final undo = await actions.delete('pantry', 1, bread);
      rows = await db.select(db.pantryItems).get();
      expect(rows.firstWhere((r) => r.id == 'c').status, 'gone');
      await undo!();
      rows = await db.select(db.pantryItems).get();
      expect(rows.firstWhere((r) => r.id == 'c').status, 'in_stock');

      await actions.rename('pantry', 1, bread, 'chleb żytni');
      rows = await db.select(db.pantryItems).get();
      expect(rows.firstWhere((r) => r.id == 'c').name, 'chleb żytni');
      final outbox = await db.pendingOutbox();
      expect(outbox.every((o) => o.target == 'pantry_items'), isTrue);
    });
  });
}
