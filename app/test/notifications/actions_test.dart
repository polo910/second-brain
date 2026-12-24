import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show NotificationResponse, NotificationResponseType;
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/notifications/actions.dart';
import 'package:second_brain/notifications/notification_service.dart'
    show handleAction;
import 'package:second_brain/notifications/planner.dart';

import '../helpers/fake_scheduler.dart';

const iso = '2026-11-01T00:00:00Z';

LocalDb memoryDb() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = LocalDb(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}

Future<LocalDb> seeded() async {
  final db = memoryDb();
  await db.applyRemoteRows('routines', [
    {
      'id': 'r1',
      'user_id': 'u1',
      'title': 'Mycie włosów',
      'schedule_kind': 'interval',
      'interval_days': 2,
      'starts_on': '2026-11-01',
      'quota_period': 'week',
      'time_of_day': 'evening',
      'is_bare_minimum': false,
      'active': true,
      'created_at': iso,
      'updated_at': iso,
    },
  ]);
  await db.applyRemoteRows('items', [
    {
      'id': 'i1',
      'user_id': 'u1',
      'kind': 'task',
      'title': 'Pranie',
      'due_date': '2026-11-30',
      'priority': 2,
      'resurface_count': 0,
      'created_at': iso,
      'updated_at': iso,
    },
  ]);
  return db;
}

NotificationActions actions(LocalDb db, FakeScheduler s, DateTime now) =>
    NotificationActions(db, s, () => now);

void main() {
  test('payload round trip; snoozed ones are marked', () {
    final p = Planned(
      id: 1,
      at: _at,
      title: 'Dziś wieczór: pranie',
      body: null,
      refs: const ['i1'],
    );
    final d = decodePayload(encodePayload(p));
    expect(
      [d.refs, d.title, d.snooze],
      [
        ['i1'],
        'Dziś wieczór: pranie',
        false,
      ],
    );
    expect(decodePayload(encodePayload(p, snooze: true)).snooze, isTrue);
    expect(decodePayload('garbage').refs, isEmpty);
    expect(jsonDecode(encodePayload(p)), {
      'refs': ['i1'],
      'title': 'Dziś wieczór: pranie',
    });
  });

  test('two reminders put off in the same minute both come', () async {
    final db = await seeded();
    final s = FakeScheduler();
    // 21:50 in Warsaw: an hour later is quiet, so both wait until 07:30.
    final now = DateTime.utc(2026, 11, 30, 20, 50);
    await actions(db, s, now).handle(actionLater, ['r1'], title: 'włosy');
    await actions(db, s, now).handle(actionLater, ['i1'], title: 'pranie');
    await actions(db, s, now).handle(actionLater, ['i1'], title: 'pranie');
    expect(s.extra.map((p) => p.at).toSet(), hasLength(1));
    expect(s.extra[0].id, isNot(s.extra[1].id));
    expect(s.extra[1].id, s.extra[2].id, reason: 'a second tap replaces');
    expect(s.extra.every((p) => p.id < 0), isTrue);
  });

  test('"Zrobione" logs the routine for the user day and ticks the task, once', () async {
    final db = await seeded();
    final s = FakeScheduler();
    // 00:30 in Warsaw on Tuesday still belongs to Monday (day_rollover 04:00).
    final now = DateTime.utc(2026, 11, 30, 23, 30);
    await actions(db, s, now).handle(actionDone, ['r1', 'i1']);
    await actions(db, s, now).handle(actionDone, ['r1', 'i1']);

    final logs = await db.select(db.routineLogs).get();
    expect(logs.single.doneOn, '2026-11-30');
    final item = await db.select(db.items).getSingle();
    expect(item.doneAt, isNotNull);
    final queued = [
      for (final o in await db.pendingOutbox()) '${o.target}:${o.op}',
    ];
    expect(queued, [
      'routine_logs:upsert',
      'items:patch',
    ], reason: 'second tap queues nothing');
  });

  test(
    '"Za godzinę" snoozes; in quiet hours it moves to the morning',
    () async {
      final db = await seeded();
      final s = FakeScheduler();
      await actions(
        db,
        s,
        DateTime.utc(2026, 11, 30, 17),
      ).handle(actionLater, ['i1'], title: 'Pranie');
      expect(s.extra.single.at, DateTime.utc(2026, 11, 30, 18));
      expect(s.extra.single.title, 'Pranie');
      expect(
        s.extra.single.id,
        isNegative,
        reason: 'never collides with planned ids',
      );

      // 22:00 local + 1 h = 23:00, inside 22:30–07:30 → 07:30 next day.
      await actions(
        db,
        s,
        DateTime.utc(2026, 11, 30, 21),
      ).handle(actionLater, ['i1'], title: 'Pranie');
      expect(s.extra.last.at, DateTime.utc(2026, 12, 1, 6, 30));
    },
  );

  test('"Za godzinę" on clock-change days uses the local wall clock '
      '(spec 11: quiet hours, rescheduling after a time change)', () async {
    final db = await seeded();
    final s = FakeScheduler();
    // 31.10.2027 (CEST → CET): 21:00 local + 1 h = 22:00, before quiet.
    await actions(
      db,
      s,
      DateTime.utc(2027, 10, 31, 20),
    ).handle(actionLater, ['i1'], title: 'Pranie');
    expect(s.extra.last.at, DateTime.utc(2027, 10, 31, 21));
    // 28.03.2027 (CET → CEST): 07:20 local + 1 h = 08:20, after quiet.
    await actions(
      db,
      s,
      DateTime.utc(2027, 3, 28, 5, 20),
    ).handle(actionLater, ['i1'], title: 'Pranie');
    expect(s.extra.last.at, DateTime.utc(2027, 3, 28, 6, 20));
  });

  test('"Jutro" on a clock-change day comes at the same wall-clock time '
      '(spec 11: rescheduling after a time change)', () async {
    final db = await seeded();
    final s = FakeScheduler();
    // 30.10.2027 18:30 CEST → 31.10 18:30 CET (17:30 UTC, not 16:30).
    await actions(
      db,
      s,
      DateTime.utc(2027, 10, 30, 16, 30),
    ).handle(actionTomorrow, ['r1'], title: 'Mycie włosów');
    expect(s.extra.single.at, DateTime.utc(2027, 10, 31, 17, 30));
  });

  test(
    '"Jutro" moves the task to tomorrow and reminds about the routine tomorrow',
    () async {
      final db = await seeded();
      final s = FakeScheduler();
      await actions(
        db,
        s,
        DateTime.utc(2026, 11, 30, 18, 30),
      ).handle(actionTomorrow, ['r1', 'i1'], title: '2 rzeczy na wieczór');
      expect((await db.select(db.items).getSingle()).dueDate, '2026-12-01');
      expect(s.extra.single.refs, ['r1']);
      expect(s.extra.single.at, DateTime.utc(2026, 12, 1, 18, 30));
      expect(await db.select(db.routineLogs).get(), isEmpty);
    },
  );

  test(
    'a button tap goes to the action; a plain tap only opens the app',
    () async {
      final db = await seeded();
      final s = FakeScheduler();
      final now = DateTime.utc(2026, 11, 30, 9);
      final payload = encodePayload(
        Planned(
          id: 1,
          at: _at,
          title: 'Pranie',
          body: null,
          refs: const ['i1'],
        ),
      );
      await handleAction(
        db,
        s,
        NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotification,
          payload: payload,
        ),
        () => now,
      );
      expect((await db.select(db.items).getSingle()).doneAt, isNull);

      await handleAction(
        db,
        s,
        NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotificationAction,
          actionId: actionDone,
          payload: payload,
        ),
        () => now,
      );
      expect((await db.select(db.items).getSingle()).doneAt, isNotNull);
    },
  );
}

final _at = DateTime.utc(2026, 11, 30, 18, 30);
