import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/features/chat/chat_undo.dart';

void main() {
  late LocalDb db;
  const at = '2026-12-08T10:00:00.000Z';

  setUp(() async {
    db = LocalDb(NativeDatabase.memory());
    Map<String, dynamic> item(String id, {String? done, String? deleted}) => {
      'id': id,
      'user_id': 'u',
      'kind': 'task',
      'title': id,
      'done_at': done,
      'deleted_at': deleted,
      'created_at': at,
      'updated_at': at,
    };
    await db.applyRemoteRows('items', [
      item('new'),
      item('ticked', done: at),
      item('removed', deleted: at),
    ]);
    await db.applyRemoteRows('tiles', [
      {'id': 'tile-new', 'user_id': 'u', 'key': 'a', 'title': 'A'},
      {
        'id': 'tile-hidden',
        'user_id': 'u',
        'key': 'b',
        'title': 'B',
        'state': 'archived',
      },
    ]);
    await db.applyRemoteRows('routine_logs', [
      {'id': 'log', 'user_id': 'u', 'routine_id': 'r', 'done_on': '2026-12-08'},
    ]);
  });
  tearDown(() => db.close());

  Future<Map<String, dynamic>> row(String table, String id) async =>
      (await db.customSelect('SELECT * FROM "$table" WHERE id = \'$id\'').get())
          .single
          .data;

  test('reverses what the assistant did, by what each row shows', () async {
    final n = await undoChatChanges(db, [
      'new',
      'ticked',
      'removed',
      'tile-new',
      'tile-hidden',
      'log',
      'memory-fact-not-local',
    ]);
    expect(n, 6);
    expect((await row('items', 'new'))['deleted_at'], isNotNull);
    expect((await row('items', 'ticked'))['done_at'], isNull);
    expect((await row('items', 'ticked'))['deleted_at'], isNull);
    expect((await row('items', 'removed'))['deleted_at'], isNull);
    expect((await row('tiles', 'tile-new'))['state'], 'archived');
    expect((await row('tiles', 'tile-hidden'))['state'], 'active');
    expect(await db.customSelect('SELECT * FROM routine_logs').get(), isEmpty);
    // Every change goes to the server through the outbox (8.6).
    final queued = await db.pendingOutbox();
    expect(queued.map((e) => e.rowId).toSet(), {
      'new',
      'ticked',
      'removed',
      'tile-new',
      'tile-hidden',
      'log',
    });
  });
}
