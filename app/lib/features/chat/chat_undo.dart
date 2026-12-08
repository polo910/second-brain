import 'package:drift/drift.dart';

import '../../data/local_db.dart';

/// "Cofnij" after the assistant saved something in the chat (spec 4.6).
/// The `changes` event only lists the touched ids (`undo_ids`, 8.5), so the
/// app looks each one up in the local database and reverses what it sees:
/// a hidden tile comes back and a new one is hidden, a deleted record is
/// restored, a ticked item is unticked, a routine log is removed, anything
/// else new is soft-deleted. Ids not (yet) in the local database, like
/// memory facts, are skipped. Returns how many were reversed.
Future<int> undoChatChanges(LocalDb db, List<String> ids) async {
  const tables = [
    'tiles',
    'items',
    'routines',
    'routine_logs',
    'events',
    'metric_entries',
  ];
  var undone = 0;
  for (final id in ids) {
    for (final table in tables) {
      final row = await db
          .customSelect(
            'SELECT * FROM "$table" WHERE id = ?',
            variables: [Variable.withString(id)],
          )
          .getSingleOrNull();
      if (row == null) continue;
      final data = row.data;
      if (table == 'tiles') {
        final hidden = data['state'] == 'archived';
        await db.patchRow('tiles', id, {
          'state': hidden ? 'active' : 'archived',
        });
      } else if (table == 'routine_logs') {
        await db.deleteRow(table, id);
      } else if (data['deleted_at'] != null) {
        await db.patchRow(table, id, {'deleted_at': null});
      } else if (table == 'items' && data['done_at'] != null) {
        await db.patchRow(table, id, {'done_at': null});
      } else if (data.containsKey('deleted_at')) {
        await db.softDelete(table, id);
      } else {
        continue;
      }
      undone++;
      break;
    }
  }
  return undone;
}
