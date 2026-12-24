// What the server normally does for reminders and due days, done on the
// phone in local mode (92.2).
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/on_device_db.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/notifications/actions.dart';
import 'package:second_brain/notifications/notification_service.dart';
import 'package:second_brain/schedule/schedule.dart' show localDay;

import '../helpers/fake_scheduler.dart';
import '../helpers/local_mode.dart';

final l10n = lookupAppLocalizations(const Locale('pl'));

// Wednesday 23.12.2026, 10:00 in Warsaw.
var now = DateTime.utc(2026, 12, 23, 9);

NotificationService service(LocalDb db, FakeScheduler s) =>
    NotificationService(db, s, l10n, () => now);

Map<String, dynamic> routine(String id, Map<String, dynamic> fields) => {
  'id': id,
  'user_id': 'u1',
  'title': id,
  'starts_on': '2026-12-23',
  ...fields,
};

void main() {
  setUp(() => now = DateTime.utc(2026, 12, 23, 9));

  Future<String?> due(LocalDb db, String id) async => (await (db.select(
    db.routines,
  )..where((r) => r.id.equals(id))).getSingle()).nextDueOn;

  test('next_due_on follows every change of a routine and its logs, and a '
      'new day', () async {
    final db = memoryOnDeviceDb(clock: () => now);
    await db.ensureUser();
    await db.insertRow(
      'routines',
      routine('daily', {'schedule_kind': 'fixed', 'rrule': 'FREQ=DAILY'}),
    );
    await db.insertRow(
      'routines',
      routine('every3', {'schedule_kind': 'interval', 'interval_days': 3}),
    );
    await db.insertRow(
      'routines',
      routine('twice', {'schedule_kind': 'quota', 'quota_count': 2}),
    );
    expect(await due(db, 'daily'), '2026-12-23');
    expect(await due(db, 'every3'), '2026-12-23');
    expect(await due(db, 'twice'), isNull);

    for (final id in ['daily', 'every3']) {
      await db.insertRow('routine_logs', {
        'id': routineLogId(id, '2026-12-23'),
        'user_id': 'u1',
        'routine_id': id,
        'done_on': '2026-12-23',
      });
    }
    expect(await due(db, 'daily'), '2026-12-24');
    expect(await due(db, 'every3'), '2026-12-26');

    await db.deleteRow('routine_logs', routineLogId('daily', '2026-12-23'));
    expect(await due(db, 'daily'), '2026-12-23', reason: 'unchecked');

    await db.patchRow('routines', 'daily', {'rrule': 'FREQ=WEEKLY;BYDAY=SA'});
    expect(await due(db, 'daily'), '2026-12-26', reason: 'schedule changed');

    now = DateTime.utc(2026, 12, 29, 9);
    await db.newDay();
    expect(await due(db, 'daily'), '2027-01-02', reason: 'missed one lapses');
    expect(await due(db, 'every3'), '2026-12-26', reason: 'it waits');
  });

  test('birthdays and events remind 7, 1 and 0 days before at day start '
      '+ 60 min', () async {
    final db = memoryOnDeviceDb(clock: () => now);
    await db.ensureUser();
    await db.insertRow('events', {
      'id': 'e1',
      'user_id': 'u1',
      'title': 'Urodziny Oli',
      'date': '1990-12-30',
      'yearly': true,
    });
    await db.insertRow('events', {
      'id': 'e2',
      'user_id': 'u1',
      'title': 'Dentysta',
      'date': '2026-12-24',
      'time': '15:00',
      'remind_days_before': [0],
    });
    final s = FakeScheduler();
    var planned = await service(db, s).refresh();
    // 23.12 9:00 has passed at 10:00, so "in 7 days" is not repeated.
    expect(
      [for (final p in planned) (p.at, p.title)],
      [
        (DateTime.utc(2026, 12, 24, 8), 'Dentysta (15:00) dziś'),
        (DateTime.utc(2026, 12, 29, 8), 'Urodziny Oli jutro'),
        (DateTime.utc(2026, 12, 30, 8), 'Urodziny Oli dziś'),
      ],
    );
    expect(s.batches.last, planned);

    now = DateTime.utc(2026, 12, 23, 7);
    planned = await service(db, s).refresh();
    expect(planned.first.title, 'Urodziny Oli za 7 dni');

    await db.softDelete('events', 'e1');
    planned = await service(db, s).refresh();
    expect(planned.map((p) => p.refs.single), ['e2']);
  });

  test('quiet hours also move event reminders to the morning', () async {
    final db = memoryOnDeviceDb(clock: () => now);
    final id = await db.ensureUser();
    await db.patchRow('profiles', id, {
      'day_start': '06:00',
      'quiet_to': '09:30',
    });
    await db.insertRow('events', {
      'id': 'e1',
      'user_id': id,
      'title': 'Wizyta',
      'date': '2026-12-24',
      'remind_days_before': [0],
    });
    final planned = await service(db, FakeScheduler()).refresh();
    expect(planned.single.at, DateTime.utc(2026, 12, 24, 8, 30));
  });

  test('a snoozed reminder lives only while its thing is still due', () async {
    final db = memoryOnDeviceDb(clock: () => now);
    await db.ensureUser();
    Map<String, dynamic> task(String id, Map<String, dynamic> fields) => {
      'id': id,
      'user_id': 'u1',
      'kind': 'task',
      'title': id,
      'due_date': '2026-12-23',
      ...fields,
    };
    for (final row in [
      task('open', {}),
      task('waiting', {'due_date': '2026-12-20'}),
      task('done', {'done_at': '2026-12-23T08:00:00.000Z'}),
      task('deleted', {'deleted_at': '2026-12-23T08:00:00.000Z'}),
      task('moved', {'due_date': '2026-12-30'}),
      task('no-day', {'due_date': null}),
    ]) {
      await db.insertRow('items', row);
    }
    for (final id in ['r-open', 'r-done']) {
      await db.insertRow(
        'routines',
        routine(id, {'schedule_kind': 'fixed', 'rrule': 'FREQ=DAILY'}),
      );
    }
    await db.insertRow('routine_logs', {
      'id': 'l1',
      'user_id': 'u1',
      'routine_id': 'r-done',
      'done_on': '2026-12-23',
    });
    await db.insertRow('events', {
      'id': 'e1',
      'user_id': 'u1',
      'title': 'Urodziny',
      'date': '2026-12-24',
    });
    final s = FakeScheduler();
    await service(db, s).refresh();
    expect(s.open, {'open', 'waiting', 'r-open', 'e1'});
  });

  test('signed in, events are left to the server', () async {
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db.applyRemoteRows('events', [
      {'id': 'e1', 'user_id': 'u1', 'title': 'X', 'date': '2026-12-24'},
    ]);
    expect(await service(db, FakeScheduler()).refresh(), isEmpty);
  });

  test('"Jutro" on an event brings the reminder again', () async {
    final db = memoryOnDeviceDb(clock: () => now);
    await db.ensureUser();
    await db.insertRow('events', {
      'id': 'e1',
      'user_id': 'u1',
      'title': 'Wizyta',
      'date': '2026-12-30',
    });
    final s = FakeScheduler();
    await NotificationActions(
      db,
      s,
      () => now,
    ).handle(actionTomorrow, ['e1'], title: 'Wizyta za 7 dni');
    expect(s.extra.single.at, DateTime.utc(2026, 12, 24, 9));
    expect(s.extra.single.refs, ['e1']);
  });

  test('a button tapped while the app is in the background writes to the '
      'same file; the app shows it after coming back', () async {
    final dir = await Directory.systemTemp.createTemp('sb_bg');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/local.sqlite');
    memoryOnDeviceDb(); // silences the multiple-databases warning
    final app = OnDeviceDb(NativeDatabase(file), clock: () => now);
    addTearDown(app.close);
    final id = await app.ensureUser();
    await app.insertRow('items', {
      'id': 'i1',
      'user_id': id,
      'kind': 'task',
      'title': 'pranie',
      'due_date': '2026-12-23',
      'due_time': '18:00',
    });
    final seen = <bool>[];
    final sub = app
        .select(app.items)
        .watch()
        .listen((rows) => seen.add(rows.single.doneAt != null));
    addTearDown(sub.cancel);
    await pumpEventQueue();

    final background = OnDeviceDb(NativeDatabase(file), clock: () => now);
    await NotificationActions(
      background,
      FakeScheduler(),
      () => now,
    ).handle(actionDone, ['i1']);
    await background.close();
    await pumpEventQueue();
    expect(seen.last, isFalse, reason: 'other connection, not noticed yet');
    app.readAgain();
    await pumpEventQueue();
    expect(seen.last, isTrue);
    expect(localDay(now, 'Europe/Warsaw'), '2026-12-23');
  });
}
