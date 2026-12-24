import 'dart:ui' show Locale;

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/auth_service.dart';
import '../../data/block_sources.dart';
import '../../data/local_db.dart';
import '../../data/tile.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/tokens.dart';
import '../dashboard/dashboard_screen.dart' show clockProvider;
import '../dashboard/grid_layout.dart' show orderTiles;

/// Everything the AI tools of the server do with words, done by hand in
/// local mode: new tiles from templates, entries of every kind, sorting
/// the inbox. Same tables and rules as `tools.ts` (spec 10.2, 10.5).

/// What a tile is made for (the templates of 10.2).
enum TileTemplate {
  tasks,
  shopping,
  pantry,
  routines,
  events,
  metric,
  slider,
  ideas,
}

/// What the user adds. A reminder is a task with a day and an hour.
enum EntryKind {
  task,
  reminder,
  shopping,
  idea,
  event,
  routine,
  product,
  measurement;

  /// The template of a tile that lists this kind.
  TileTemplate get template => switch (this) {
    task || reminder => TileTemplate.tasks,
    shopping => TileTemplate.shopping,
    idea => TileTemplate.ideas,
    event => TileTemplate.events,
    routine => TileTemplate.routines,
    product => TileTemplate.pantry,
    measurement => TileTemplate.metric,
  };

  /// `items.kind`, or null when it is not an item.
  String? get itemKind => switch (this) {
    task || reminder => 'task',
    shopping => 'shopping',
    idea => 'idea',
    _ => null,
  };
}

/// `pantry_items.category` with the typical shelf life in days: a stock
/// estimate, never food safety (10.5, same numbers as tools.ts).
const shelfLifeDays = {
  'dairy': 5,
  'bread': 3,
  'produce': 7,
  'meat': 2,
  'dry': 60,
  'other': 14,
};

/// How often a routine comes back (spec 9.1).
sealed class Repeat {
  const Repeat();
  Map<String, dynamic> get columns;
}

/// Every day, or on chosen weekdays (1 = Monday).
class OnDays extends Repeat {
  const OnDays([this.weekdays = const {}]);
  final Set<int> weekdays;

  static const _names = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];

  @override
  Map<String, dynamic> get columns {
    final days = weekdays.toList()..sort();
    return {
      'schedule_kind': 'fixed',
      'rrule': days.isEmpty || days.length == 7
          ? 'FREQ=DAILY'
          : 'FREQ=WEEKLY;BYDAY=${days.map((d) => _names[d - 1]).join(',')}',
      'interval_days': null,
      'quota_count': null,
    };
  }
}

/// [days] days after the last time.
class EveryDays extends Repeat {
  const EveryDays(this.days);
  final int days;

  @override
  Map<String, dynamic> get columns => {
    'schedule_kind': 'interval',
    'rrule': null,
    'interval_days': days,
    'quota_count': null,
  };
}

/// [count] times a week, on any days.
class TimesAWeek extends Repeat {
  const TimesAWeek(this.count);
  final int count;

  @override
  Map<String, dynamic> get columns => {
    'schedule_kind': 'quota',
    'rrule': null,
    'interval_days': null,
    'quota_count': count,
  };
}

/// What the form collected; fields that do not fit [kind] are ignored.
class EntryDraft {
  const EntryDraft({
    required this.kind,
    this.title = '',
    this.details,
    this.tileId,
    this.date,
    this.time,
    this.yearly = false,
    this.repeat = const OnDays(),
    this.timeOfDay,
    this.bareMinimum = false,
    this.category,
    this.quantity,
    this.value,
  });

  final EntryKind kind;
  final String title;

  /// The full text of a long note (items only); null leaves it as it is.
  final String? details;

  /// Null: the first fitting tile, or a new one.
  final String? tileId;

  /// `YYYY-MM-DD` and `HH:MM`.
  final String? date;
  final String? time;
  final bool yearly;

  /// Null keeps a schedule the form cannot show.
  final Repeat? repeat;

  /// morning | afternoon | evening | HH:MM
  final String? timeOfDay;
  final bool bareMinimum;
  final String? category;
  final String? quantity;
  final double? value;
}

/// A saved entry: the tile it is in and how to take it back.
typedef Added = ({String tileTitle, Future<void> Function() undo});

/// Whether [tile] lists entries of [kind] that belong to it, so an entry
/// put there can be seen.
bool tileLists(Tile tile, EntryKind kind) => tile.blocks.any((b) {
  final s = b.source;
  if (kind == EntryKind.measurement) return metricKeyOf(tile) != null;
  if (s == null ||
      (b.type != BlockType.checklist && b.type != BlockType.chips)) {
    return false;
  }
  return switch (kind) {
    EntryKind.product => s.kind == SourceKind.pantry,
    EntryKind.routine => s.kind == SourceKind.routines && s.scope == 'tile',
    EntryKind.event => s.kind == SourceKind.events,
    _ =>
      s.kind == SourceKind.items &&
          s.scope == 'tile' &&
          (s.itemKind == null || s.itemKind == kind.itemKind),
  };
});

/// What "Dodaj" in the view of [tile] adds; null when nothing fits.
EntryKind? entryKindFor(Tile tile) {
  if (tile.key == 'today') return EntryKind.task;
  if (tile.key == 'bare_minimum') return EntryKind.routine;
  for (final kind in EntryKind.values) {
    if (kind != EntryKind.reminder && tileLists(tile, kind)) return kind;
  }
  return null;
}

String? metricKeyOf(Tile tile) {
  for (final b in tile.blocks) {
    if (b.type == BlockType.slider) return b.metricKey;
    if (b.source?.kind == SourceKind.metric) return b.source!.key;
  }
  return null;
}

// Polish letters by code point: a c e l n o s z z.
const _polish = {
  '\u0105': 'a',
  '\u0107': 'c',
  '\u0119': 'e',
  '\u0142': 'l',
  '\u0144': 'n',
  '\u00f3': 'o',
  '\u015b': 's',
  '\u017a': 'z',
  '\u017c': 'z',
};

/// "Mleko " → "mleko", "Jabłka" → "jablka".
String plainName(String name) => name
    .toLowerCase()
    .split('')
    .map((c) => _polish[c] ?? c)
    .join()
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// "Siłownia domowa" → "silownia_domowa" (same rule as `keyFromName`).
String keyFromName(String name) {
  final k = plainName(name)
      .replaceAll(RegExp('[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  final key = RegExp('^[a-z]').hasMatch(k) ? k : 'tile_$k';
  return (key.length > 32 ? key.substring(0, 32) : key).replaceAll(
    RegExp(r'_+$'),
    '',
  );
}

/// Same product despite Polish endings ("mleko"/"mleka"), as in tools.ts.
bool sameProduct(String a, String b) {
  final x = plainName(a), y = plainName(b);
  if (x == y) return true;
  if (x.contains(' ') || y.contains(' ')) return false;
  var p = 0;
  while (p < x.length && p < y.length && x[p] == y[p]) {
    p++;
  }
  final longer = x.length > y.length ? x.length : y.length;
  return p >= 4 && longer - p <= 2;
}

/// Days until a product is probably gone: the table, or for a staple
/// (3+ times) the middle between the last interval and last estimate.
int shelfLife(String category, int times, double? interval, double? previous) {
  final table = shelfLifeDays[category] ?? shelfLifeDays['other']!;
  if (times < 3 || interval == null) return table;
  final days = ((interval + (previous ?? table)) / 2).round();
  return days < 1 ? 1 : days;
}

List<Block> _blocks(TileTemplate template, String metricKey, String label) {
  Block list(BlockType type, SourceKind kind, {String? itemKind}) => Block(
    type: type,
    source: Source(kind: kind, scope: 'tile', itemKind: itemKind),
  );
  Block progress(SourceKind kind, {String? itemKind}) => Block(
    type: BlockType.progress,
    variant: 'bar',
    source: Source(kind: kind, scope: 'tile', itemKind: itemKind),
  );
  Source metric({String agg = 'last'}) => Source(
    kind: SourceKind.metric,
    key: metricKey,
    rangeDays: 56,
    agg: agg,
    bucket: 'day',
  );
  // Without an AI this tile is the only list of birthdays: show them all.
  const events = Source(kind: SourceKind.events, scope: 'tile', limit: 500);
  return switch (template) {
    TileTemplate.tasks => [
      progress(SourceKind.items, itemKind: 'task'),
      list(BlockType.checklist, SourceKind.items, itemKind: 'task'),
    ],
    TileTemplate.shopping => [
      list(BlockType.chips, SourceKind.items, itemKind: 'shopping'),
    ],
    TileTemplate.ideas => [
      list(BlockType.checklist, SourceKind.items, itemKind: 'idea'),
    ],
    TileTemplate.pantry => const [
      Block(
        type: BlockType.chips,
        source: Source(kind: SourceKind.pantry, filter: 'all'),
      ),
    ],
    TileTemplate.routines => [
      progress(SourceKind.routines),
      list(BlockType.checklist, SourceKind.routines),
      const Block(
        type: BlockType.stat,
        variant: 'streak',
        source: Source(kind: SourceKind.routines, scope: 'tile'),
      ),
    ],
    TileTemplate.events => const [
      Block(type: BlockType.countdown, source: events),
      Block(type: BlockType.checklist, source: events),
    ],
    TileTemplate.metric => [
      Block(type: BlockType.chart, variant: 'line', source: metric()),
    ],
    TileTemplate.slider => [
      Block(
        type: BlockType.slider,
        label: label,
        metricKey: metricKey,
        min: 1,
        max: 10,
        step: 1,
      ),
      Block(type: BlockType.chart, variant: 'week_bars', source: metric()),
    ],
  };
}

/// Icon and tint of a new tile (10.2).
(String, TileTint) templateLook(TileTemplate t) => switch (t) {
  TileTemplate.tasks => ('list_checks', TileTint.sky),
  TileTemplate.shopping => ('shopping_cart', TileTint.sand),
  TileTemplate.ideas => ('lightbulb', TileTint.lavender),
  TileTemplate.pantry => ('snowflake', TileTint.sky),
  TileTemplate.routines => ('check_square', TileTint.mint),
  TileTemplate.events => ('cake', TileTint.blush),
  TileTemplate.metric => ('heartbeat', TileTint.lavender),
  TileTemplate.slider => ('smiley', TileTint.cloud),
};

String templateName(AppLocalizations l10n, TileTemplate t) => switch (t) {
  TileTemplate.tasks => l10n.templateTasks,
  TileTemplate.shopping => l10n.templateShopping,
  TileTemplate.ideas => l10n.templateIdeas,
  TileTemplate.pantry => l10n.templatePantry,
  TileTemplate.routines => l10n.templateRoutines,
  TileTemplate.events => l10n.templateEvents,
  TileTemplate.metric => l10n.templateMetric,
  TileTemplate.slider => l10n.templateSlider,
};

class ManualEntry {
  ManualEntry(this.db, this.userId, this.clock);

  final LocalDb db;
  final String userId;
  final DateTime Function() clock;

  static const _uuid = Uuid();

  String get _now => clock().toUtc().toIso8601String();

  Future<BlockSources> _sources() async =>
      BlockSources(await db.sourceSnapshot(), clock());

  // ---- tiles ----

  /// A new tile at the end of the dashboard. A metric or slider tile also
  /// gets its metric; one with the name of a deleted tile continues it.
  Future<Tile> addTile(
    TileTemplate template,
    String title, {
    String? icon,
    String? unit,
  }) => db.transaction(() async {
    final tiles = await db.allTiles();
    final keys = {for (final t in tiles) t.key};
    final base = keyFromName(title);
    var key = base;
    for (var n = 2; keys.contains(key); n++) {
      key = '${base}_$n';
    }
    final (defaultIcon, wanted) = templateLook(template);
    var metricKey = base;
    if (template == TileTemplate.metric || template == TileTemplate.slider) {
      metricKey = await _freeMetricKey(base, title, tiles);
      await _ensureMetric(metricKey, title, unit);
    }
    final tile = Tile(
      id: _uuid.v4(),
      userId: userId,
      key: key,
      title: title,
      icon: icon ?? defaultIcon,
      tint: _pickTint(tiles, wanted),
      size: TileSize.medium,
      position: tiles.fold(0, (m, t) => t.position >= m ? t.position + 1 : m),
      blocks: _blocks(template, metricKey, title),
    );
    await db.insertRow('tiles', {
      ...tile.toJson(),
      'last_activity_at': _now,
      'created_at': _now,
      'updated_at': _now,
    });
    return tile;
  });

  /// Not the tint of a neighbour (spec 6): then the least used other one.
  TileTint _pickTint(List<Tile> tiles, TileTint wanted) {
    final shown = orderTiles(tiles);
    final before = shown.where((t) => t.pinned != TilePinned.bottom).lastOrNull;
    final after = shown.where((t) => t.pinned == TilePinned.bottom).firstOrNull;
    final near = {before?.tint, after?.tint};
    if (!near.contains(wanted)) return wanted;
    int uses(TileTint tint) => shown.where((t) => t.tint == tint).length;
    return TileTint.values
        .where((t) => !near.contains(t))
        .reduce((best, t) => uses(t) < uses(best) ? t : best);
  }

  /// [base], unless its measurements belong to a tile in use or to another
  /// name with the same key (emoji only, or alike for 32 letters).
  Future<String> _freeMetricKey(
    String base,
    String title,
    List<Tile> tiles,
  ) async {
    final used = {for (final t in tiles) ?metricKeyOf(t)};
    final labels = {
      for (final m in await db.select(db.metrics).get()) m.key: m.label,
    };
    var key = base;
    for (var n = 2; ; n++) {
      final label = labels[key];
      final same = label == null || plainName(label) == plainName(title);
      if (same && !used.contains(key)) return key;
      key = '${base}_$n';
    }
  }

  Future<String> _ensureMetric(String key, String label, String? unit) async {
    final id = metricIdFor(userId, key);
    final found = await (db.select(
      db.metrics,
    )..where((m) => m.key.equals(key))).getSingleOrNull();
    if (found != null) return found.id;
    await db.insertRow('metrics', {
      'id': id,
      'user_id': userId,
      'key': key,
      'label': label,
      'unit': unit,
      'show_forecast': false,
      'updated_at': _now,
    });
    return id;
  }

  /// How many live entries go away together with [tileId].
  Future<int> contentsOf(String tileId) async {
    final snap = await db.sourceSnapshot();
    return snap.items
            .where((i) => i.tileId == tileId && i.deletedAt == null)
            .length +
        snap.routines
            .where((r) => r.tileId == tileId && r.deletedAt == null)
            .length +
        snap.events
            .where((e) => e.tileId == tileId && e.deletedAt == null)
            .length;
  }

  /// Deletes a tile for good with everything that is only in it. The
  /// pantry and measurements belong to no tile and stay.
  Future<void> deleteTile(String tileId) => db.transaction(() async {
    for (final table in ['items', 'routines', 'events']) {
      final rows = await db
          .customSelect(
            'SELECT id, deleted_at FROM $table WHERE tile_id = ?',
            variables: [.withString(tileId)],
          )
          .get();
      for (final row in rows) {
        await db.patchRow(table, row.read<String>('id'), {
          'tile_id': null,
          'deleted_at': row.readNullable<String>('deleted_at') ?? _now,
        });
      }
    }
    await db.deleteRow('tiles', tileId);
  });

  // ---- entries ----

  /// The tile an entry goes to: the chosen one, else the first that lists
  /// its kind, else a new one — an entry is never saved out of sight.
  Future<Tile> _tileFor(EntryDraft d) async {
    final tiles = await db.allTiles();
    final chosen = tiles
        .where((t) => t.id == d.tileId && tileLists(t, d.kind))
        .firstOrNull;
    if (chosen != null) return chosen;
    final fitting = orderTiles(tiles).where((t) => tileLists(t, d.kind));
    if (fitting.isNotEmpty) return fitting.first;
    return addTile(d.kind.template, templateName(_l10n, d.kind.template));
  }

  /// Saves what the form collected. [inbox] is the inbox entry it was made
  /// from: items change their kind, anything else replaces it.
  Future<Added> save(EntryDraft d, {Item? inbox}) => db.transaction(() async {
    final title = d.title.trim();
    if (d.kind == EntryKind.measurement) return _addMeasurement(d);
    if (d.kind == EntryKind.routine && d.bareMinimum && d.tileId == null) {
      return _add('routines', _routine(d), _l10n.tileBareMinimum, inbox);
    }
    final tile = await _tileFor(d);
    switch (d.kind) {
      case EntryKind.product:
        final undo = await addProduct(
          title,
          category: d.category,
          quantity: d.quantity,
        );
        return _replaceInbox((tileTitle: tile.title, undo: undo), inbox);
      case EntryKind.routine:
        return _add(
          'routines',
          {..._routine(d), 'tile_id': tile.id},
          tile.title,
          inbox,
        );
      case EntryKind.event:
        return _add(
          'events',
          {..._event(d), 'tile_id': tile.id},
          tile.title,
          inbox,
        );
      default:
        final columns = {..._item(d), 'tile_id': tile.id};
        if (inbox == null) {
          return _add('items', columns, tile.title, null);
        }
        await db.patchRow('items', inbox.id, columns);
        return (
          tileTitle: tile.title,
          undo: () => db.patchRow('items', inbox.id, {
            'kind': inbox.kind,
            'title': inbox.title,
            'details': inbox.details,
            'tile_id': inbox.tileId,
            'due_date': inbox.dueDate,
            'due_time': inbox.dueTime,
          }),
        );
    }
  });

  Map<String, dynamic> _item(EntryDraft d) => {
    'kind': d.kind.itemKind,
    'title': d.title.trim(),
    if (d.details case final text?)
      'details': text.trim().isEmpty ? null : text.trim(),
    'due_date': d.kind.itemKind == 'task' ? d.date : null,
    'due_time': d.kind.itemKind == 'task' && d.date != null ? d.time : null,
  };

  Map<String, dynamic> _event(EntryDraft d) => {
    'title': d.title.trim(),
    'date': d.date,
    'time': d.time,
    'yearly': d.yearly,
  };

  Map<String, dynamic> _routine(EntryDraft d) => {
    'title': d.title.trim(),
    ...?d.repeat?.columns,
    'time_of_day': d.timeOfDay,
    'is_bare_minimum': d.bareMinimum,
  };

  Future<Added> _add(
    String table,
    Map<String, dynamic> columns,
    String tileTitle,
    Item? inbox,
  ) async {
    final id = _uuid.v4();
    await db.insertRow(table, {
      'id': id,
      'user_id': userId,
      if (table == 'routines') 'starts_on': isoDay((await _sources()).today),
      ...columns,
      'created_at': _now,
      'updated_at': _now,
    });
    return _replaceInbox((
      tileTitle: tileTitle,
      undo: () => db.softDelete(table, id),
    ), inbox);
  }

  Future<Added> _replaceInbox(Added added, Item? inbox) async {
    if (inbox == null) return added;
    // Only items have room for a long text: the note stays in the inbox
    // rather than losing it.
    if (inbox.details != null) return added;
    await db.softDelete('items', inbox.id);
    return (
      tileTitle: added.tileTitle,
      undo: () => db.transaction(() async {
        await added.undo();
        await db.patchRow('items', inbox.id, {'deleted_at': null});
      }),
    );
  }

  /// Changes an existing item, routine or event ([table], [id]).
  Future<void> update(String table, String id, EntryDraft d) => db.transaction(
    () async {
      final columns = switch (table) {
        // Only the form of a task shows the day; one set for another item in
        // the menu stays.
        'items' =>
          _item(d)..removeWhere(
            (k, _) =>
                k == 'kind' ||
                (d.kind.itemKind != 'task' && k.startsWith('due_')),
          ),
        'routines' => _routine(d),
        _ => _event(d),
      };
      final inNoTile = table == 'routines' && d.bareMinimum && d.tileId == null;
      await db.patchRow(table, id, {
        ...columns,
        'tile_id': inNoTile ? null : (await _tileFor(d)).id,
      });
    },
  );

  /// Now, or at noon of an earlier [EntryDraft.date] (as in tools.ts).
  Future<Added> _addMeasurement(EntryDraft d) async {
    final sources = await _sources();
    final tile = (await db.allTiles()).firstWhere((t) => t.id == d.tileId);
    final key = metricKeyOf(tile)!;
    final metricId = await _ensureMetric(key, tile.title, null);
    final past = d.date != null && d.date != isoDay(sources.today);
    final day = past ? parseDay(d.date!) : null;
    final at = day == null
        ? clock()
        : DateTime(day.year, day.month, day.day, 12);
    final id = _uuid.v4();
    await db.insertRow('metric_entries', {
      'id': id,
      'user_id': userId,
      'metric_id': metricId,
      'value': d.value,
      'recorded_at': at.toUtc().toIso8601String(),
      'updated_at': _now,
    });
    return (
      tileTitle: tile.title,
      undo: () => db.softDelete('metric_entries', id),
    );
  }

  /// Bought or already at home (10.5, `update_pantry` in tools.ts): a
  /// known product comes back in stock, a new one is added.
  Future<Future<void> Function()> addProduct(
    String name, {
    String? category,
    String? quantity,
  }) async {
    final now = clock().toUtc();
    String goneAt(int days) =>
        now.add(Duration(hours: 24 * days)).toIso8601String();
    final found = (await db.select(db.pantryItems).get())
        .where((p) => sameProduct(p.name, name))
        .firstOrNull;
    final cat = category ?? found?.category ?? 'other';
    if (found == null) {
      final id = _uuid.v4();
      await db.insertRow('pantry_items', {
        'id': id,
        'user_id': userId,
        'name': name,
        'category': cat,
        'quantity': quantity,
        'times_added': 1,
        'added_at': _now,
        'estimated_gone_at': goneAt(shelfLife(cat, 1, null, null)),
        'status': 'in_stock',
        'updated_at': _now,
      });
      return () => db.patchRow('pantry_items', id, {'status': 'gone'});
    }
    final was = found.estimatedGoneAt;
    final again = found.status == 'gone' || (was != null && !was.isAfter(now));
    double days(DateTime from, DateTime to) =>
        to.difference(from).inMinutes / (24 * 60);
    await db.patchRow('pantry_items', found.id, {
      'status': 'in_stock',
      'category': cat,
      'quantity': ?quantity,
      if (again) ...{
        'times_added': found.timesAdded + 1,
        'added_at': _now,
        'estimated_gone_at': goneAt(
          shelfLife(
            cat,
            found.timesAdded + 1,
            days(found.addedAt, now),
            was == null ? null : days(found.addedAt, was),
          ),
        ),
      },
    });
    return () => db.patchRow('pantry_items', found.id, {
      'status': found.status,
      'category': found.category,
      'quantity': found.quantity,
      'times_added': found.timesAdded,
      'added_at': found.addedAt.toUtc().toIso8601String(),
      'estimated_gone_at': was?.toUtc().toIso8601String(),
    });
  }
}

final _l10n = lookupAppLocalizations(const Locale('pl'));

/// Null outside local mode: signed in, the AI and the server do this.
final manualEntryProvider = Provider<ManualEntry?>((ref) {
  final db = ref.watch(localDbProvider);
  final userId = ref.watch(authUserProvider).value?.id;
  if (!ref.watch(localModeProvider) || db == null || userId == null) {
    return null;
  }
  return ManualEntry(db, userId, ref.watch(clockProvider));
});

/// Entries of the inbox (`items.kind = 'inbox'`), the newest first; empty
/// outside local mode, where the AI sorts them.
final inboxProvider = StreamProvider<List<Item>>((ref) {
  final db = ref.watch(localDbProvider);
  if (!ref.watch(localModeProvider) || db == null) {
    return Stream.value(const []);
  }
  return (db.select(db.items)
        ..where(
          (i) =>
              i.kind.equals('inbox') & i.deletedAt.isNull() & i.doneAt.isNull(),
        )
        ..orderBy([(i) => .desc(i.createdAt)]))
      .watch();
});
