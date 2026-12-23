// Local notification planner (spec 11) as pure logic: from routines, tasks
// and profile times it computes which notifications to schedule for the next
// 14 days. The plugin wiring (task 3.4) only hands the result to the system.
//
// Rules: parts of the day → clock times; quiet hours move a notification to
// their end (unless the user gave that exact time); notifications at the
// same moment are joined into one; at most 4 local ones per day (2 more are
// kept for the server: digest + events); iOS keeps 64, so we plan the
// first 48.

import '../l10n/app_localizations.dart';
import '../schedule/schedule.dart';

class PlannerProfile {
  const PlannerProfile({
    this.timezone = 'Europe/Warsaw',
    this.rollover = '04:00',
    this.dayStart = '08:00',
    this.eveningStart = '19:30',
    this.quietFrom = '22:30',
    this.quietTo = '07:30',
    this.mainBlock,
    this.hideContent = false,
  });

  final String timezone;
  final String rollover;
  final String dayStart;
  final String eveningStart;
  final String quietFrom;
  final String quietTo;
  final MainBlock? mainBlock;

  /// "Ukryj treść" (11): the lock screen shows only "Masz przypomnienie".
  final bool hideContent;
}

class MainBlock {
  const MainBlock({required this.days, required this.from, required this.to});

  /// 1 = Monday … 7 = Sunday.
  final List<int> days;
  final String from;
  final String to;
}

class PlanRoutine {
  const PlanRoutine({
    required this.id,
    required this.title,
    required this.scheduleKind,
    required this.startsOn,
    this.rrule,
    this.timeOfDay,
    this.nextDueOn,
    this.doneDays = const {},
  });

  final String id;
  final String title;
  final String scheduleKind;
  final String startsOn;
  final String? rrule;

  /// morning | afternoon | evening | HH:MM
  final String? timeOfDay;
  final String? nextDueOn;

  /// User days with a log.
  final Set<String> doneDays;
}

class PlanTask {
  const PlanTask({
    required this.id,
    required this.title,
    required this.dueDate,
    this.dueTime,
    this.dueWindow,
  });

  final String id;
  final String title;
  final String dueDate;
  final String? dueTime;
  final String? dueWindow;
}

/// An event whose reminders this phone plans itself (local mode; signed
/// in the server pushes them).
class PlanEvent {
  const PlanEvent({
    required this.id,
    required this.title,
    required this.date,
    this.time,
    this.yearly = false,
    this.daysBefore = const [7, 1, 0],
  });

  final String id;
  final String title;
  final String date;
  final String? time;
  final bool yearly;
  final List<int> daysBefore;
}

/// Next date of an event on or after [today]; yearly 29.02 falls on 28.02
/// in other years (same as `nextEventDate` in tools.ts).
String? nextEventDate(String date, String today, {required bool yearly}) {
  if (!yearly) return date.compareTo(today) >= 0 ? date : null;
  final rest = date.substring(4);
  for (var year = int.parse(today.substring(0, 4)); ; year++) {
    final leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;
    final d = '$year${rest == '-02-29' && !leap ? '-02-28' : rest}';
    if (d.compareTo(today) >= 0) return d;
  }
}

/// One notification for the system.
class Planned {
  const Planned({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.refs,
    this.exact = false,
  });

  /// Stable id from day and time (re-planning replaces, not duplicates).
  final int id;
  final DateTime at;
  final String title;
  final String? body;

  /// Routine and item ids behind it (for the action buttons, 3.5).
  final List<String> refs;

  /// Only times the user gave exactly ("o 23:00"): these may use exact
  /// alarms when the user turns them on (spec 11).
  final bool exact;
}

/// A single due thing before joining.
class _Occurrence {
  _Occurrence(
    this.day,
    this.time,
    this.part,
    this.title,
    this.ref,
    this.explicit,
  );
  final String day;
  final String time;

  /// morning | afternoon | evening | null for an exact time.
  final String? part;
  final String title;
  final String ref;
  final bool explicit;
}

const planDays = 14;
const maxPlanned = 48;
const localDailyBudget = 4;

int _minutes(String hhmm) {
  final p = hhmm.split(':').map(int.parse).toList();
  return p[0] * 60 + p[1];
}

String _clock(int minutes) {
  final m = minutes.clamp(0, 23 * 60 + 59);
  return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
}

/// Clock time for a part of the day (spec 11) on [day]; null part = morning.
({String time, String? part}) partTime(
  String? part,
  String day,
  PlannerProfile p,
) {
  final mb = p.mainBlock;
  final hasBlock = mb != null && mb.days.contains(weekday(day));
  switch (part) {
    case 'afternoon':
      return (time: '14:00', part: 'afternoon');
    case 'evening':
      return (time: p.eveningStart, part: 'evening');
    case 'before_main':
      return hasBlock
          ? (time: _clock(_minutes(mb.from) - 60), part: 'morning')
          : partTime('morning', day, p);
    case 'after_main':
      return hasBlock
          ? (time: _clock(_minutes(mb.to) + 30), part: 'afternoon')
          : partTime('afternoon', day, p);
    default:
      return (time: _clock(_minutes(p.dayStart) + 30), part: 'morning');
  }
}

bool _inQuiet(String time, PlannerProfile p) {
  final t = _minutes(time),
      from = _minutes(p.quietFrom),
      to = _minutes(p.quietTo);
  return from <= to ? t >= from && t < to : t >= from || t < to;
}

String _lowerFirst(String s) =>
    s.length > 1 && s[1] == s[1].toUpperCase() && s[1] != s[1].toLowerCase()
    ? s // an acronym like "PIT"
    : s.isEmpty
    ? s
    : s[0].toLowerCase() + s.substring(1);

List<Planned> plan({
  required PlannerProfile profile,
  required List<PlanRoutine> routines,
  required List<PlanTask> tasks,
  required DateTime now,
  required AppLocalizations l10n,
  List<PlanEvent> events = const [],
}) {
  final today = localDay(now, profile.timezone, rollover: profile.rollover);
  final days = [for (var i = 0; i < planDays; i++) addDays(today, i)];
  final occ = <_Occurrence>[];

  void add(String day, String? timeOfDay, String title, String ref) {
    final exact =
        timeOfDay != null && RegExp(r'^\d\d:\d\d$').hasMatch(timeOfDay);
    final t = exact
        ? (time: timeOfDay, part: null)
        : partTime(timeOfDay, day, profile);
    occ.add(_Occurrence(day, t.time, t.part, title, ref, exact));
  }

  for (final r in routines) {
    switch (r.scheduleKind) {
      case 'fixed':
        final RRule rule;
        try {
          rule = parseRRule(r.rrule ?? '');
        } on RRuleError {
          continue;
        }
        for (final d in days) {
          if (occursOn(rule, r.startsOn, d) && !r.doneDays.contains(d)) {
            add(d, r.timeOfDay, r.title, r.id);
          }
        }
      case 'interval':
        // Waits until done: once a day, at most 3 days in a row (9.1, 11).
        final due = r.nextDueOn;
        if (due == null) continue;
        for (var i = 0; i < 3; i++) {
          final d = addDays(due, i);
          if (toDays(d) < toDays(today) || r.doneDays.contains(d)) continue;
          if (r.doneDays.any((x) => toDays(x) >= toDays(due))) break;
          add(d, r.timeOfDay, r.title, r.id);
        }
      default:
        break; // quota: no notifications (9.1)
    }
  }
  for (final t in tasks) {
    if (toDays(t.dueDate) < toDays(today)) continue;
    add(t.dueDate, t.dueTime ?? t.dueWindow, t.title, t.id);
  }

  // Events: an hour after waking up, some days before (as on the server).
  for (final e in events) {
    final next = nextEventDate(e.date, today, yearly: e.yearly);
    if (next == null) continue;
    final name = e.time == null ? e.title : '${e.title} (${e.time})';
    for (final before in e.daysBefore.toSet()) {
      final day = addDays(next, -before);
      if (toDays(day) < toDays(today) || !days.contains(day)) continue;
      final title = switch (before) {
        0 => l10n.countdownToday(name),
        1 => l10n.countdownTomorrow(name),
        _ => l10n.countdownInDays(name, before),
      };
      final time = _clock(_minutes(profile.dayStart) + 60);
      occ.add(_Occurrence(day, time, null, title, e.id, false));
    }
  }

  // To instants; quiet hours move non-explicit ones to their end.
  final timed = <({DateTime at, _Occurrence o})>[];
  for (final o in occ) {
    var day = o.day;
    var time = o.time;
    if (!o.explicit && _inQuiet(time, profile)) {
      if (_minutes(time) >= _minutes(profile.quietTo)) day = addDays(day, 1);
      time = profile.quietTo;
    }
    final at = zonedInstant(day, time, profile.timezone);
    if (at.isAfter(now)) timed.add((at: at, o: o));
  }

  // Join everything at the same moment into one notification.
  final groups = <DateTime, List<_Occurrence>>{};
  for (final t in timed) {
    (groups[t.at] ??= []).add(t.o);
  }
  final instants = groups.keys.toList()..sort();

  final perDay = <String, int>{};
  final out = <Planned>[];
  for (final at in instants) {
    final list = groups[at]!;
    final day = localDay(at, profile.timezone, rollover: '00:00');
    final n = perDay[day] ?? 0;
    if (n >= localDailyBudget) continue; // the rest is visible on "Na dziś"
    perDay[day] = n + 1;
    final part = list.first.part;
    final what = list.length == 1 ? _lowerFirst(list.first.title) : '';
    final String title;
    if (profile.hideContent) {
      title = l10n.notifHidden;
    } else if (list.length > 1) {
      title = switch (part) {
        'morning' => l10n.notifGroupMorning(list.length),
        'afternoon' => l10n.notifGroupAfternoon(list.length),
        'evening' => l10n.notifGroupEvening(list.length),
        _ => l10n.notifGroupAt(list.length, list.first.time),
      };
    } else {
      title = switch (part) {
        'morning' => l10n.notifMorning(what),
        'afternoon' => l10n.notifAfternoon(what),
        'evening' => l10n.notifEvening(what),
        _ => list.first.title,
      };
    }
    out.add(
      Planned(
        id: (at.millisecondsSinceEpoch ~/ 60000) & 0x7fffffff,
        at: at,
        title: title,
        body: profile.hideContent || list.length == 1
            ? null
            : list.map((o) => o.title).join(', '),
        refs: [for (final o in list) o.ref],
        exact: list.every((o) => o.explicit),
      ),
    );
    if (out.length >= maxPlanned) break;
  }
  return out;
}
