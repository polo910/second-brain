import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/sync.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/theme/tokens.dart';

/// Values the app writes must pass the `check` lists of spec 9.2
/// (read from docs/spec.md, tests run from `app/`).
void main() {
  final spec = File('../docs/spec.md').readAsStringSync();
  final schema = spec.substring(
    spec.indexOf('### 9.2'),
    spec.indexOf('## 10. Warstwa AI'),
  );

  /// Allowed values of `column` in `table`, from `check (column in (...))`.
  Set<String> allowed(String table, String column) {
    final start = schema.indexOf(RegExp('create table $table\\b'));
    expect(start, isNot(-1), reason: 'table $table');
    final body = schema.substring(start, schema.indexOf('\n);', start));
    final m = RegExp('check \\($column in \\(([^)]*)\\)\\)').firstMatch(body);
    expect(m, isNotNull, reason: '$table.$column');
    return {
      for (final v in RegExp(r"'([a-z_]+)'").allMatches(m!.group(1)!))
        v.group(1)!,
    };
  }

  test('tile enums match the tiles checks', () {
    expect(
      TileTint.values.map((e) => e.name).toSet(),
      allowed('tiles', 'tint'),
    );
    expect(
      TileSize.values.map((e) => e.name).toSet(),
      allowed('tiles', 'size'),
    );
    expect(
      TilePinned.values.map((e) => e.name).toSet(),
      allowed('tiles', 'pinned'),
    );
    expect(
      TileAttention.values.map((e) => e.name).toSet(),
      allowed('tiles', 'attention'),
    );
    expect(
      TileState.values.map((e) => e.name).toSet(),
      allowed('tiles', 'state'),
    );
  });

  test('themes are allowed in profiles.theme', () {
    expect(
      allowed('profiles', 'theme'),
      containsAll(AppThemeId.values.map((e) => e.name)),
    );
  });

  test('string values written in lib/ pass their checks', () {
    final checks = {
      'kind': allowed('items', 'kind'),
      'due_window': allowed('items', 'due_window'),
      'status': allowed('pantry_items', 'status'),
      'category': allowed('pantry_items', 'category'),
      'state': allowed('tiles', 'state'),
      'schedule_kind': allowed('routines', 'schedule_kind'),
      'platform': allowed('push_tokens', 'platform'),
    };
    final write = RegExp("'(${checks.keys.join('|')})': '([a-z_]+)'");
    final bad = <String>[];
    var seen = 0;
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File ||
          !f.path.endsWith('.dart') ||
          f.path.endsWith('.g.dart')) {
        continue;
      }
      for (final m in write.allMatches(f.readAsStringSync())) {
        seen++;
        if (!checks[m.group(1)]!.contains(m.group(2))) {
          bad.add('${f.path}: ${m.group(0)}');
        }
      }
    }
    expect(seen, greaterThan(0), reason: 'the scan found the writes');
    expect(bad, isEmpty);
    expect(checks['platform'], {'android', 'ios'});
  });

  test('local db keeps every 9.2 column of every synced table', () {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    final local = {
      for (final t in db.allTables)
        t.actualTableName: {for (final c in t.$columns) c.name},
    };
    final column = RegExp(
      r'^\s+([a-z_]+)\s+(uuid|text|int|smallint|boolean|date|time|'
      r'timestamptz|jsonb|numeric|real|bigint)\b',
      multiLine: true,
    );
    final missing = <String>[];
    for (final table in syncedTables.keys) {
      final start = schema.indexOf(RegExp('create table $table\\b'));
      expect(start, isNot(-1), reason: table);
      final body = schema.substring(start, schema.indexOf('\n);', start));
      final cols = [for (final m in column.allMatches(body)) m.group(1)!];
      expect(cols, contains('id'), reason: '$table parsed');
      for (final c in cols) {
        if (!(local[table]?.contains(c) ?? false)) missing.add('$table.$c');
      }
    }
    expect(missing, isEmpty);
  });
}
