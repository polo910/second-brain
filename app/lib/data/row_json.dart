import 'dart:convert';

import 'package:drift/drift.dart';

import 'local_db.dart';

/// Columns stored as JSON text locally and as jsonb / arrays on the server.
const _jsonColumns = {
  'blocks',
  'next_up',
  'meta',
  'remind_days_before',
  'main_block',
  'settings',
};

/// All rows of [table] the way the server takes and returns them (9.2):
/// real booleans, parsed JSON, times as ISO-8601 in UTC.
Future<List<Map<String, dynamic>>> rowsAsJson(LocalDb db, String table) async {
  final info = db.allTables.firstWhere((t) => t.actualTableName == table);
  final rows = await db.customSelect('SELECT * FROM "$table"').get();
  return [
    for (final row in rows)
      {
        for (final c in info.$columns)
          c.name: _json(c.name, c.type, row.data[c.name]),
      },
  ];
}

Object? _json(String name, Object type, Object? value) {
  if (value == null) return null;
  if (type == DriftSqlType.bool) return value == 1 || value == true;
  if (type == DriftSqlType.dateTime) return _utc(value as String);
  if (_jsonColumns.contains(name)) return jsonDecode(value as String);
  return value;
}

/// SQLite's own `CURRENT_TIMESTAMP` is UTC without saying so.
String _utc(String text) {
  final marked = RegExp(r'(Z|[+-]\d\d:?\d\d)$').hasMatch(text.trim());
  // Drift writes "2026-12-23T10:00:00.000 +01:00".
  final t = text.trim().replaceFirst(RegExp(r' (?=[+-]\d\d:?\d\d$)'), '');
  return DateTime.parse(marked ? t : '${t}Z').toUtc().toIso8601String();
}
