import 'dart:convert';

import 'package:drift/drift.dart';

import '../data/local_db.dart';
import '../schedule/schedule.dart';
import 'planner.dart';
import 'scheduler.dart';

/// Buttons on a reminder (spec 11).
const actionDone = 'done';
const actionLater = 'later';
const actionTomorrow = 'tomorrow';

/// What a notification carries for its buttons: ids, text, and whether it
/// is a snoozed one-off (planning again keeps those).
typedef Payload = ({
  List<String> refs,
  String? title,
  String? body,
  bool snooze,
});

String encodePayload(Planned p, {bool snooze = false}) => jsonEncode({
  'refs': p.refs,
  'title': p.title,
  'body': ?p.body,
  if (snooze) 'snooze': true,
});

Payload decodePayload(String? payload) {
  try {
    final j = jsonDecode(payload ?? '') as Map<String, dynamic>;
    return (
      refs: [...(j['refs'] as List).cast<String>()],
      title: j['title'] as String?,
      body: j['body'] as String?,
      snooze: j['snooze'] == true,
    );
  } on Object {
    return (refs: const <String>[], title: null, body: null, snooze: false);
  }
}

String _hhmm(String? t, String fallback) =>
    (t == null || t.length < 5) ? fallback : t.substring(0, 5);

/// What a tap on a reminder button does, without opening the app: the
/// change goes to the local database and the outbox (8.6) and is sent with
/// the next sync. "Za godzinę" falling into quiet hours becomes "rano".
class NotificationActions {
  NotificationActions(this.db, this.scheduler, this.clock);

  final LocalDb db;
  final NotificationScheduler scheduler;
  final DateTime Function() clock;

  Future<void> handle(
    String action,
    List<String> refs, {
    String? title,
    String? body,
  }) async {
    final now = clock().toUtc();
    final profile = await db.select(db.profiles).getSingleOrNull();
    final tz = profile?.timezone ?? 'Europe/Warsaw';
    final today = localDay(
      now,
      tz,
      rollover: _hhmm(profile?.dayRollover, '04:00'),
    );
    final routines = {
      for (final r in await (db.select(
        db.routines,
      )..where((r) => r.id.isIn(refs))).get())
        r.id: r,
    };
    final items = {
      for (final i in await (db.select(
        db.items,
      )..where((i) => i.id.isIn(refs))).get())
        i.id: i,
    };

    switch (action) {
      case actionDone:
        for (final r in routines.values) {
          final logged =
              await (db.select(db.routineLogs)..where(
                    (l) => l.routineId.equals(r.id) & l.doneOn.equals(today),
                  ))
                  .getSingleOrNull();
          if (logged != null) continue;
          await db.insertRow('routine_logs', {
            'id': routineLogId(r.id, today),
            'user_id': r.userId,
            'routine_id': r.id,
            'done_on': today,
            'done_at': now.toIso8601String(),
          });
        }
        for (final i in items.values) {
          if (i.doneAt != null) continue;
          await db.patchRow('items', i.id, {'done_at': now.toIso8601String()});
        }
      case actionLater:
        final at = _outOfQuiet(now.add(const Duration(hours: 1)), profile, tz);
        await _snooze(at, refs, title, body, tz);
      case actionTomorrow:
        final tomorrow = addDays(today, 1);
        for (final i in items.values) {
          await db.patchRow('items', i.id, {'due_date': tomorrow});
        }
        // Routines and events keep their dates; only this reminder comes
        // again.
        final events = {
          for (final e in await (db.select(
            db.events,
          )..where((e) => e.id.isIn(refs))).get())
            e.id,
        };
        final again = [
          for (final id in refs)
            if (routines.containsKey(id) || events.contains(id)) id,
        ];
        if (again.isNotEmpty) {
          // Same wall-clock time tomorrow, also across a clock change.
          final m = localMinuteOfDay(now, tz);
          final time =
              '${(m ~/ 60).toString().padLeft(2, '0')}:'
              '${(m % 60).toString().padLeft(2, '0')}';
          final day = addDays(localDay(now, tz, rollover: '00:00'), 1);
          final at = _outOfQuiet(zonedInstant(day, time, tz), profile, tz);
          await _snooze(at, again, title, body, tz);
        }
    }
  }

  Future<void> _snooze(
    DateTime at,
    List<String> refs,
    String? title,
    String? body,
    String tz,
  ) => scheduler.scheduleOne(
    Planned(
      id: snoozeId(at, refs),
      at: at,
      title: title ?? '',
      body: body,
      refs: refs,
    ),
    tz,
  );

  /// Quiet hours move it to their end, the next morning (11).
  DateTime _outOfQuiet(DateTime at, Profile? p, String tz) {
    final from = _hhmm(p?.quietFrom, '22:30');
    final to = _hhmm(p?.quietTo, '07:30');
    final local = localDay(at, tz, rollover: '00:00');
    final minute = localMinuteOfDay(at, tz);
    int m(String hhmm) {
      final x = hhmm.split(':').map(int.parse).toList();
      return x[0] * 60 + x[1];
    }

    final inQuiet = m(from) <= m(to)
        ? minute >= m(from) && minute < m(to)
        : minute >= m(from) || minute < m(to);
    if (!inQuiet) return at;
    final day = minute >= m(to) ? addDays(local, 1) : local;
    return zonedInstant(day, to, tz);
  }
}

/// Id of a snoozed reminder from its minute and things: two put off to the
/// same moment (often the end of quiet hours) both stay. Negative, so it
/// never collides with planned ones (minutes, positive).
int snoozeId(DateTime at, List<String> refs) {
  var id = at.millisecondsSinceEpoch ~/ 60000;
  for (final unit in refs.join(',').codeUnits) {
    id = (id * 31 + unit) & 0x3fffffff;
  }
  return -id;
}
