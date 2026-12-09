import 'dart:math' as math;

import '../tiles/block_data.dart';
import '../tiles/forecast.dart';
import 'local_db.dart';
import 'tile.dart' as model;

/// The user's day starts at `day_rollover` (default 04:00), not at
/// midnight (spec 4.2): at 00:30 it is still the previous day.
/// Read from the wall clock, not by subtracting hours: on a daylight
/// saving day 04:30 is already the new day (30.5).
DateTime userDay(DateTime now, String rollover) {
  final parts = rollover.split(':');
  final start =
      int.parse(parts[0]) * 60 + (parts.length > 1 ? int.parse(parts[1]) : 0);
  final before = now.hour * 60 + now.minute < start;
  return DateTime(now.year, now.month, now.day - (before ? 1 : 0));
}

/// [day] moved by [n] calendar days (negative: back). Never `Duration`:
/// on clock-change days 24 h is not a day (00:00 − 24 h = 23:00 of the
/// day before last).
DateTime shiftDays(DateTime day, int n) =>
    DateTime(day.year, day.month, day.day + n);

String isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime parseDay(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

/// Everything block values are computed from, read once from the local db.
class SourceSnapshot {
  const SourceSnapshot({
    this.items = const [],
    this.routines = const [],
    this.logs = const [],
    this.events = const [],
    this.metrics = const [],
    this.metricEntries = const [],
    this.pantry = const [],
    this.rollover = '04:00',
  });

  final List<Item> items;
  final List<Routine> routines;
  final List<RoutineLog> logs;
  final List<Event> events;
  final List<Metric> metrics;
  final List<MetricEntry> metricEntries;
  final List<PantryItem> pantry;
  final String rollover;
}

/// Computes block values from local data (spec 4.2, "Źródła danych").
class BlockSources {
  BlockSources(this.snap, DateTime now)
    : now = now,
      today = userDay(now, snap.rollover);

  final SourceSnapshot snap;
  final DateTime now;
  final DateTime today;

  String get _today => isoDay(today);

  /// Values for every tile, aligned with each tile's blocks.
  Map<String, List<BlockData?>> forTiles(Iterable<model.Tile> tiles) => {
    for (final t in tiles) t.id: [for (final b in t.blocks) forBlock(t, b)],
  };

  BlockData? forBlock(model.Tile tile, model.Block block) {
    if (block.type == model.BlockType.slider) {
      return SliderData(todayEntry(block.metricKey)?.value);
    }
    final source = block.source;
    if (source == null) return null;
    switch (block.type) {
      case model.BlockType.progress:
        final entries = this.entries(tile, source);
        if (entries == null) return null;
        return ProgressData(
          done: entries.where((e) => e.done).length,
          total: entries.length,
        );
      case model.BlockType.checklist:
      case model.BlockType.chips:
        final entries = this.entries(tile, source);
        return entries == null ? null : EntriesData(entries);
      case model.BlockType.countdown:
        return countdown(tile, source);
      case model.BlockType.chart:
        if (source.kind != model.SourceKind.metric) return null;
        return block.variant == 'week_bars'
            ? weekBars(source)
            : metricSeries(source);
      case model.BlockType.stat:
        return stat(tile, block);
      default:
        return null; // slider writes, it shows no computed value
    }
  }

  /// List entries of a source, open first, in the order of the day.
  List<ListEntry>? entries(model.Tile tile, model.Source source) {
    switch (source.kind) {
      case model.SourceKind.today:
        return [...todayItems(), ...routineEntries(dueToday())];
      case model.SourceKind.items:
        return switch (source.scope) {
          'tile' => _itemEntries(
            _liveItems().where(
              (i) =>
                  i.tileId == tile.id &&
                  _openOrDoneToday(i) &&
                  _kindMatches(i, source),
            ),
          ),
          'backlog' => _itemEntries(
            _liveItems().where(
              (i) =>
                  i.kind == 'task' &&
                  i.dueDate == null &&
                  i.doneAt == null &&
                  _kindMatches(i, source),
            ),
          ),
          _ => todayItems(source.itemKind),
        };
      case model.SourceKind.routines:
        final list = switch (source.scope) {
          'tile' => _liveRoutines().where((r) => r.tileId == tile.id),
          'bare_minimum' => _liveRoutines().where((r) => r.isBareMinimum),
          _ => dueToday(),
        };
        return routineEntries(list);
      case model.SourceKind.events:
        final upcoming = upcomingEvents(tile, source);
        return [
          for (final (e, _) in upcoming)
            ListEntry(id: e.id, label: e.title, source: EntrySource.event),
        ];
      case model.SourceKind.pantry:
        return pantryEntries(source.filter);
      default:
        return null; // metric: values, not a list
    }
  }

  // ---- pantry (10.5) ----

  /// A stock estimate, never food safety: "running out" means the
  /// estimate passes within a day or already has.
  bool runningOut(PantryItem p) =>
      p.estimatedGoneAt != null &&
      !p.estimatedGoneAt!.isAfter(now.add(const Duration(hours: 24)));

  /// In-stock products; `running_out` only those probably ending, the
  /// soonest first. Tapping one marks it gone.
  List<ListEntry> pantryEntries(String? filter) {
    final list =
        [
          for (final p in snap.pantry)
            if (p.status == 'in_stock' &&
                (filter != 'running_out' || runningOut(p)))
              p,
        ]..sort((a, b) {
          final x = a.estimatedGoneAt, y = b.estimatedGoneAt;
          if (x == null || y == null) {
            return x == null ? (y == null ? 0 : 1) : -1;
          }
          return x.compareTo(y);
        });
    return [
      for (final p in list)
        ListEntry(
          id: p.id,
          label: p.name,
          source: EntrySource.pantry,
          runningOut: runningOut(p),
        ),
    ];
  }

  // ---- items ----

  Iterable<Item> _liveItems() => snap.items.where((i) => i.deletedAt == null);

  bool _kindMatches(Item i, model.Source s) =>
      s.itemKind == null || i.kind == s.itemKind;

  bool _doneToday(Item i) =>
      i.doneAt != null &&
      !userDay(i.doneAt!.toLocal(), snap.rollover).isBefore(today);

  bool _openOrDoneToday(Item i) => i.doneAt == null || _doneToday(i);

  /// Tasks for today: due today or earlier and not done (they simply stay
  /// on the list, never "overdue"), plus those done today.
  List<ListEntry> todayItems([String? kind]) => _itemEntries(
    _liveItems().where(
      (i) =>
          (kind == null ? i.kind == 'task' : i.kind == kind) &&
          i.dueDate != null &&
          i.dueDate!.compareTo(_today) <= 0 &&
          _openOrDoneToday(i),
    ),
  );

  List<ListEntry> _itemEntries(Iterable<Item> items) {
    final list = [...items]
      ..sort((a, b) {
        final t = (a.dueTime ?? '').compareTo(b.dueTime ?? '');
        return t != 0 ? t : a.createdAt.compareTo(b.createdAt);
      });
    return [
      for (final i in list)
        ListEntry(
          id: i.id,
          label: i.title,
          done: i.doneAt != null,
          source: EntrySource.item,
        ),
    ];
  }

  // ---- routines ----

  Iterable<Routine> _liveRoutines() =>
      snap.routines.where((r) => r.active && r.deletedAt == null);

  bool loggedToday(Routine r) =>
      snap.logs.any((l) => l.routineId == r.id && l.doneOn == _today);

  /// Routines due in the current day. `next_due_on` is computed by the
  /// backend: fixed ones are due on that day (missed ones lapse), interval
  /// ones wait from that day on, quota ones until the week's count is met.
  /// A routine checked today stays on the list as done.
  List<Routine> dueToday() => [
    for (final r in _liveRoutines())
      if (loggedToday(r) || _isDue(r)) r,
  ];

  bool _isDue(Routine r) {
    final next = r.nextDueOn;
    return switch (r.scheduleKind) {
      'fixed' => next == _today,
      'interval' => next != null && next.compareTo(_today) <= 0,
      'quota' => _logsThisWeek(r) < (r.quotaCount ?? 1),
      _ => false,
    };
  }

  int _logsThisWeek(Routine r) {
    final monday = shiftDays(today, -(today.weekday - 1));
    final from = isoDay(monday);
    return snap.logs
        .where((l) => l.routineId == r.id && l.doneOn.compareTo(from) >= 0)
        .length;
  }

  List<ListEntry> routineEntries(Iterable<Routine> routines) {
    final order = {'morning': 0, 'afternoon': 2, 'evening': 3};
    int rank(Routine r) => order[r.timeOfDay] ?? 1;
    final list = [...routines]..sort((a, b) => rank(a).compareTo(rank(b)));
    return [
      for (final r in list)
        ListEntry(
          id: r.id,
          label: r.title,
          done: loggedToday(r),
          source: EntrySource.routine,
          weekCount: r.scheduleKind == 'quota' ? _logsThisWeek(r) : null,
          weekGoal: r.scheduleKind == 'quota' ? (r.quotaCount ?? 1) : null,
        ),
    ];
  }

  // ---- events ----

  /// Next occurrence of an event on or after today. Yearly events repeat;
  /// 29 February falls on 28 February in non-leap years (9.2).
  DateTime? nextOccurrence(Event e) {
    final d = parseDay(e.date);
    if (!e.yearly) return d.isBefore(today) ? null : d;
    DateTime inYear(int y) {
      final leap = (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;
      final day = d.month == 2 && d.day == 29 && !leap ? 28 : d.day;
      return DateTime(y, d.month, day);
    }

    final thisYear = inYear(today.year);
    return thisYear.isBefore(today) ? inYear(today.year + 1) : thisYear;
  }

  List<(Event, DateTime)> upcomingEvents(model.Tile tile, model.Source source) {
    final list = [
      for (final e in snap.events)
        if (e.deletedAt == null &&
            (source.scope != 'tile' || e.tileId == tile.id))
          if (nextOccurrence(e) case final day?) (e, day),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return list.take(source.limit ?? 5).toList();
  }

  CountdownData? countdown(model.Tile tile, model.Source source) {
    final next = upcomingEvents(tile, source).firstOrNull;
    if (next == null) return null;
    return CountdownData(title: next.$1.title, date: next.$2);
  }

  // ---- metrics (4.2, 7) ----

  Metric? _metric(String? key) =>
      snap.metrics.where((m) => m.key == key).firstOrNull;

  /// Live entries of a metric within the last [rangeDays] user days, as
  /// (user day, entry), oldest first.
  List<(DateTime, MetricEntry)> _entriesIn(Metric m, int rangeDays) {
    final from = shiftDays(today, -(rangeDays - 1));
    final list =
        [
            for (final e in snap.metricEntries)
              if (e.metricId == m.id && e.deletedAt == null)
                (userDay(e.recordedAt.toLocal(), snap.rollover), e),
          ].where((p) => !p.$1.isBefore(from) && !p.$1.isAfter(today)).toList()
          ..sort((a, b) => a.$2.recordedAt.compareTo(b.$2.recordedAt));
    return list;
  }

  /// The live entry of a metric recorded in the current user day (the
  /// slider keeps one per day).
  MetricEntry? todayEntry(String? key) {
    final m = _metric(key);
    if (m == null) return null;
    final list = _entriesIn(m, 1);
    return list.isEmpty ? null : list.last.$2;
  }

  static const maxPoints = 12;

  /// Series of a metric after `agg` per `bucket` (day, or week from
  /// Monday). More than 12 buckets are joined in equal runs of
  /// consecutive buckets (counted from the newest), so the whole range
  /// stays on the chart with 6–12 points (spec 7).
  MetricSeriesData? metricSeries(model.Source source) {
    final m = _metric(source.key);
    if (m == null) return null;
    final buckets = <DateTime, List<MetricEntry>>{};
    final entries = _entriesIn(m, source.rangeDays ?? 56);
    for (final (day, e) in entries) {
      final start = source.bucket == 'week'
          ? shiftDays(day, -(day.weekday - 1))
          : day;
      (buckets[start] ??= []).add(e);
    }
    final agg = source.agg ?? 'last';
    final sorted = buckets.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final run = math.max(1, (sorted.length / maxPoints).ceil());
    final points = <SeriesPoint>[];
    for (var end = sorted.length; end > 0; end -= run) {
      final part = sorted.sublist(math.max(0, end - run), end);
      points.insert(
        0,
        SeriesPoint(
          part.last.key,
          aggregate([
            for (final b in part)
              for (final e in b.value) e.value,
          ], agg),
          entryIds: [
            for (final b in part)
              for (final e in b.value) e.id,
          ],
        ),
      );
    }
    return MetricSeriesData(
      label: m.label,
      unit: m.unit,
      showForecast: m.showForecast,
      forecast: m.showForecast
          ? forecast(
              [for (final (d, e) in _entriesIn(m, 56)) (d, e.value)],
              today,
              source.agg ?? 'last',
            )
          : null,
      points: points,
    );
  }

  /// `chart` week_bars: the last 7 user days, oldest first, one value per
  /// day by `agg` (0 when nothing was recorded).
  MetricSeriesData? weekBars(model.Source source) {
    final m = _metric(source.key);
    if (m == null) return null;
    final byDay = <String, List<double>>{};
    for (final (day, e) in _entriesIn(m, 7)) {
      (byDay[isoDay(day)] ??= []).add(e.value);
    }
    final days = [for (var i = 6; i >= 0; i--) shiftDays(today, -i)];
    return MetricSeriesData(
      label: m.label,
      unit: m.unit,
      points: [
        for (final d in days)
          SeriesPoint(d, switch (byDay[isoDay(d)]) {
            null => 0,
            final values => aggregate(values, source.agg ?? 'sum'),
          }),
      ],
    );
  }

  /// [values] in recording order.
  static double aggregate(List<double> values, String agg) => switch (agg) {
    'max' => values.reduce((a, b) => a > b ? a : b),
    'sum' => values.reduce((a, b) => a + b),
    'avg' => values.reduce((a, b) => a + b) / values.length,
    _ => values.last,
  };

  /// `stat`: metric → latest value and days with a measurement;
  /// routines → days with a routine of the scope checked.
  StatData? stat(model.Tile tile, model.Block block) {
    final source = block.source!;
    final Set<String> days;
    double? value;
    String? unit;
    String? label = block.label;
    switch (source.kind) {
      case model.SourceKind.metric:
        final m = _metric(source.key);
        if (m == null) return null;
        final entries = _entriesIn(m, source.rangeDays ?? 56);
        days = {for (final (d, _) in entries) isoDay(d)};
        value = entries.isEmpty ? null : entries.last.$2.value;
        unit = m.unit;
        label ??= m.label;
      case model.SourceKind.routines:
        final ids = {
          for (final r in switch (source.scope) {
            'tile' => _liveRoutines().where((r) => r.tileId == tile.id),
            'bare_minimum' => _liveRoutines().where((r) => r.isBareMinimum),
            _ => _liveRoutines(),
          })
            r.id,
        };
        days = {
          for (final l in snap.logs)
            if (ids.contains(l.routineId)) l.doneOn,
        };
      default:
        return null;
    }
    final last7 = [
      for (var i = 6; i >= 0; i--) days.contains(isoDay(shiftDays(today, -i))),
    ];
    // Today may still be open: the streak counts from yesterday then.
    var streak = 0;
    var d = days.contains(_today) ? today : shiftDays(today, -1);
    while (days.contains(isoDay(d))) {
      streak++;
      d = shiftDays(d, -1);
    }
    return StatData(
      value: value,
      unit: unit,
      label: label,
      last7: last7,
      streak: streak,
    );
  }
}
