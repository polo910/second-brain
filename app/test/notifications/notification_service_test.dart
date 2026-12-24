import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/notifications/notification_service.dart';
import 'package:second_brain/notifications/planner.dart';

import '../helpers/fake_scheduler.dart';

final now = DateTime.utc(2026, 11, 30, 9); // Monday 10:00 in Warsaw
const iso = '2026-11-01T00:00:00Z';

Map<String, dynamic> routine(
  String id, {
  String kind = 'fixed',
  bool active = true,
}) => {
  'id': id,
  'user_id': 'u1',
  'title': 'Mycie zębów',
  'schedule_kind': kind,
  'rrule': kind == 'fixed' ? 'FREQ=DAILY' : null,
  'quota_count': kind == 'quota' ? 3 : null,
  'starts_on': '2026-11-01',
  'quota_period': 'week',
  'time_of_day': 'evening',
  'is_bare_minimum': false,
  'active': active,
  'created_at': iso,
  'updated_at': iso,
};

Map<String, dynamic> item(
  String id, {
  String? due,
  String? doneAt,
  String? deletedAt,
}) => {
  'id': id,
  'user_id': 'u1',
  'kind': 'task',
  'title': 'Pranie',
  'due_date': due,
  'due_time': '18:00:00',
  'priority': 2,
  'resurface_count': 0,
  'done_at': doneAt,
  'deleted_at': deletedAt,
  'created_at': iso,
  'updated_at': iso,
};

LocalDb memoryDb() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = LocalDb(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}

void main() {
  final l10n = lookupAppLocalizations(const Locale('pl'));

  test('nothing to remind about: no permission prompt (spec 10.6)', () async {
    final db = memoryDb();
    final s = FakeScheduler();
    final planned = await NotificationService(db, s, l10n, () => now).refresh();
    expect(planned, isEmpty);
    expect(s.permissionAsks, 0);
    expect(s.batches.single, isEmpty);
  });

  test(
    'first routine: asks once, then plans from the local database',
    () async {
      final db = memoryDb();
      await db.applyRemoteRows('routines', [
        routine('r1'),
        routine('q', kind: 'quota'),
        routine('off', active: false),
      ]);
      await db.applyRemoteRows('items', [
        item('i1', due: '2026-11-30'),
        item('done', due: '2026-11-30', doneAt: iso),
        item('gone', due: '2026-11-30', deletedAt: iso),
        item('later'),
      ]);
      final s = FakeScheduler();
      final service = NotificationService(db, s, l10n, () => now);
      final planned = await service.refresh();
      expect(s.permissionAsks, 1);
      expect(planned.first.title, 'Pranie', reason: '18:00 today, exact time');
      expect(planned.expand((p) => p.refs).toSet(), {'r1', 'i1'});

      await service.refresh();
      expect(s.permissionAsks, 1, reason: 'not asked again');
      expect(s.batches, hasLength(2));
    },
  );

  test('before the system dialog the app says why, naming the first thing '
      '(spec 10.6)', () async {
    final db = memoryDb();
    await db.applyRemoteRows('items', [item('i1', due: '2026-11-30')]);
    final s = FakeScheduler();
    final said = <String>[];
    final service = NotificationService(
      db,
      s,
      l10n,
      () => now,
      explain: (title) async {
        expect(s.permissionAsks, 0, reason: 'explained before asking');
        said.add(title);
      },
    );
    await service.refresh();
    expect(said, ['Pranie']);
    expect(s.permissionAsks, 1);
    await service.refresh();
    expect(said, hasLength(1), reason: 'once per session, like the ask');
  });

  test('already allowed: no explanation and no system dialog', () async {
    final db = memoryDb();
    await db.applyRemoteRows('routines', [routine('r1')]);
    final s = FakeScheduler()..granted = true;
    final said = <String>[];
    final planned = await NotificationService(
      db,
      s,
      l10n,
      () => now,
      explain: (title) async => said.add(title),
    ).refresh();
    expect(planned, isNotEmpty);
    expect(said, isEmpty);
    expect(s.permissionAsks, 0);
  });

  test('a routine done today is not reminded today, again tomorrow', () async {
    final db = memoryDb();
    await db.applyRemoteRows('routines', [routine('r1')]);
    await db.applyRemoteRows('routine_logs', [
      {
        'id': 'l1',
        'user_id': 'u1',
        'routine_id': 'r1',
        'done_on': '2026-11-30',
        'created_at': iso,
      },
    ]);
    final s = FakeScheduler()..granted = true;
    final planned = await NotificationService(db, s, l10n, () => now).refresh();
    final days = {
      for (final p in planned)
        if (p.refs.contains('r1')) p.at.toIso8601String().substring(0, 10),
    };
    expect(days, isNot(contains('2026-11-30')));
    expect(days, contains('2026-12-01'));
  });

  test('profile: times with seconds, main block and hidden content', () {
    final input = plannerInput(
      Profile(
        id: 'u1',
        locale: 'pl',
        timezone: 'Europe/Warsaw',
        theme: 'powder',
        dayRollover: '04:00:00',
        dayStart: '07:00:00',
        eveningStart: '20:00:00',
        eveningDigestAt: '21:00:00',
        quietFrom: '23:00:00',
        quietTo: '07:00:00',
        mainBlock: '{"label":"praca","days":[1,2],"from":"09:00","to":"17:00"}',
        reduceMotion: false,
        settings: '{"hide_notification_content":true}',
        createdAt: now,
        updatedAt: now,
      ),
      const [],
      const [],
      const [],
    );
    expect(input.profile.dayStart, '07:00');
    expect(input.profile.quietFrom, '23:00');
    expect(input.profile.mainBlock!.days, [1, 2]);
    expect(input.profile.hideContent, isTrue);
  });

  test('changes in the database re-plan (debounced)', () async {
    final db = memoryDb();
    final s = FakeScheduler();
    final sub = NotificationService(
      db,
      s,
      l10n,
      () => now,
    ).watch(debounce: const Duration(milliseconds: 20));
    addTearDown(sub.cancel);
    await db.applyRemoteRows('routines', [routine('r1')]);
    await db.applyRemoteRows('routines', [routine('r2')]);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(s.batches, hasLength(1));
    expect(s.batches.single.first.refs, ['r1', 'r2']);
  });

  test('cancelling the watch drops a pending re-plan', () async {
    final db = memoryDb();
    final s = FakeScheduler();
    final sub = NotificationService(
      db,
      s,
      l10n,
      () => now,
    ).watch(debounce: const Duration(milliseconds: 50));
    await db.applyRemoteRows('routines', [routine('r1')]);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await sub.cancel();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(s.batches, isEmpty, reason: 'no refresh after the screen closed');
  });

  test('overlapping refreshes run one after another', () async {
    final db = memoryDb();
    await db.applyRemoteRows('routines', [routine('r1')]);
    final s = SlowScheduler();
    final service = NotificationService(db, s, l10n, () => now);
    await Future.wait([
      service.refresh(),
      service.refresh(),
      service.refresh(),
    ]);
    expect(s.maxActive, 1);
    expect(s.batches, hasLength(3));
  });
}

class SlowScheduler extends FakeScheduler {
  var active = 0;
  var maxActive = 0;

  @override
  Future<void> replaceAll(
    List<Planned> planned,
    String timezone, {
    Set<String>? open,
  }) async {
    active++;
    if (active > maxActive) maxActive = active;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    active--;
    await super.replaceAll(planned, timezone);
  }
}
