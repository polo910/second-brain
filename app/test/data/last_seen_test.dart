import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/last_seen.dart';
import 'package:second_brain/data/local_db.dart';

void main() {
  test('last_seen_at at most once an hour, queued for the server', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    final t0 = DateTime.utc(2026, 11, 30, 9);

    expect(await markSeen(db, 'u1', t0), isFalse, reason: 'no profile yet');
    await db.into(db.profiles).insert(ProfilesCompanion.insert(id: 'u1'));

    expect(await markSeen(db, 'u1', t0), isTrue);
    expect((await db.select(db.profiles).getSingle()).lastSeenAt, t0);
    expect(
      await markSeen(db, 'u1', t0.add(const Duration(minutes: 30))),
      isFalse,
    );
    expect(await markSeen(db, 'u1', t0.add(const Duration(hours: 2))), isTrue);

    final queued = await db.pendingOutbox();
    expect(queued.map((o) => '${o.target}:${o.op}'), [
      'profiles:patch',
      'profiles:patch',
    ]);
  });
}
