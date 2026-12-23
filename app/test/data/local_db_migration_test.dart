import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/local_db.dart';

/// Local database upgrades and snapshot (spec 8.6): a phone with the first
/// schema (no outbox, no sync cursors) keeps its rows after the update.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('version 1 → 3 adds the new tables, rows stay', () async {
    final dir = await Directory.systemTemp.createTemp('sb_db');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/db.sqlite');

    // A version-1 database: today's tables minus the two added in v2.
    final old = LocalDb(NativeDatabase(file));
    await old.applyRemoteRows('items', [
      {'id': 'i1', 'user_id': 'u1', 'kind': 'task', 'title': 'pranie'},
    ]);
    await old.customStatement('DROP TABLE outbox');
    await old.customStatement('DROP TABLE sync_cursors');
    await old.customStatement('DROP TABLE memory_facts');
    await old.customStatement('PRAGMA user_version = 1');
    await old.close();

    final db = LocalDb(NativeDatabase(file));
    addTearDown(db.close);
    final items = await db.select(db.items).get();
    expect(items.map((i) => i.title), ['pranie']);
    await db.softDelete('items', 'i1');
    expect((await db.pendingOutbox()).single.target, 'items');
    await db.setCursor('items', '2026-12-08T10:00:00Z');
    expect(await db.cursor('items'), '2026-12-08T10:00:00Z');
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.single, 3);
  });

  test('snapshot takes the day rollover from the profile', () async {
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    expect((await db.sourceSnapshot()).rollover, '04:00');
    await db.applyRemoteRows('profiles', [
      {'id': 'u1', 'day_rollover': '03:00'},
    ]);
    expect((await db.sourceSnapshot()).rollover, '03:00');
  });

  test('no local database in demo mode', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(localDbProvider), isNull);
  });
}
