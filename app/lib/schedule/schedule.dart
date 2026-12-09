// Routine schedules (spec 9.1). Same algorithm and the same test vectors
// (supabase/functions/_shared/schedule_vectors.json) as the backend's
// schedule.ts, so the app plans notifications for the same days the
// backend computes next_due_on for.
//
// Dates are calendar days ("YYYY-MM-DD") in the user's time zone; rules
// are evaluated on days, so daylight saving time only matters when turning
// an instant into the user's day (localDay) or a local time into an
// instant (zonedInstant).

import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

enum Freq { daily, weekly, monthly, yearly }

class RRule {
  const RRule({
    required this.freq,
    this.interval = 1,
    this.byDay = const [],
    this.byMonthDay = const [],
  });

  final Freq freq;
  final int interval;

  /// 1 = Monday … 7 = Sunday.
  final List<int> byDay;

  /// 1..31 or -1..-31 (from the end of the month).
  final List<int> byMonthDay;
}

class RRuleError implements Exception {
  const RRuleError(this.message);
  final String message;

  @override
  String toString() => 'RRuleError: $message';
}

const _weekdays = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];

/// Parses the allowed subset: FREQ, INTERVAL, BYDAY, BYMONTHDAY.
RRule parseRRule(String text) {
  Freq? freq;
  var interval = 1;
  var byDay = <int>[];
  var byMonthDay = <int>[];
  final seen = <String>{};
  final body = text.trim().replaceFirst(
    RegExp('^RRULE:', caseSensitive: false),
    '',
  );
  for (final part in body.split(';')) {
    if (part.isEmpty) continue;
    final kv = part.split('=');
    final key = kv[0].toUpperCase();
    if (kv.length != 2 || key.isEmpty || kv[1].isEmpty) {
      throw RRuleError('bad part $part');
    }
    final value = kv[1];
    if (!seen.add(key)) throw RRuleError('duplicate $key');
    switch (key) {
      case 'FREQ':
        freq = switch (value.toUpperCase()) {
          'DAILY' => Freq.daily,
          'WEEKLY' => Freq.weekly,
          'MONTHLY' => Freq.monthly,
          'YEARLY' => Freq.yearly,
          _ => throw RRuleError('FREQ $value not allowed'),
        };
      case 'INTERVAL':
        final n = int.tryParse(value);
        if (n == null || n < 1 || n > 366) {
          throw const RRuleError('bad INTERVAL');
        }
        interval = n;
      case 'BYDAY':
        byDay = [
          for (final d in value.split(','))
            // Prefixed days like 1MO are BYSETPOS-like and not allowed.
            _weekdays.contains(d.toUpperCase())
                ? _weekdays.indexOf(d.toUpperCase()) + 1
                : throw RRuleError('BYDAY $d not allowed'),
        ];
      case 'BYMONTHDAY':
        byMonthDay = [
          for (final d in value.split(','))
            switch (int.tryParse(d)) {
              final n? when n != 0 && n >= -31 && n <= 31 => n,
              _ => throw RRuleError('BYMONTHDAY $d not allowed'),
            },
        ];
      default:
        // COUNT, UNTIL, BYSETPOS and everything else (9.1).
        throw RRuleError('$key not allowed');
    }
  }
  if (freq == null) throw const RRuleError('FREQ required');
  if (byMonthDay.isNotEmpty && (freq == Freq.daily || freq == Freq.weekly)) {
    throw const RRuleError('BYMONTHDAY needs MONTHLY or YEARLY');
  }
  return RRule(
    freq: freq,
    interval: interval,
    byDay: byDay,
    byMonthDay: byMonthDay,
  );
}

// ---- plain calendar-day arithmetic (UTC midnight, no time zone) ----

const _dayMs = 86400000;

int toDays(String date) {
  final p = date.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]).millisecondsSinceEpoch ~/ _dayMs;
}

String fromDays(int days) => DateTime.fromMillisecondsSinceEpoch(
  days * _dayMs,
  isUtc: true,
).toIso8601String().substring(0, 10);

String addDays(String date, int n) => fromDays(toDays(date) + n);

/// 1 = Monday … 7 = Sunday.
int weekday(String date) => DateTime.fromMillisecondsSinceEpoch(
  toDays(date) * _dayMs,
  isUtc: true,
).weekday;

int _daysInMonth(int y, int m) => DateTime.utc(y, m + 1, 0).day;

/// Does the rule (starting on [startsOn]) fall on [date]?
bool occursOn(RRule rule, String startsOn, String date) {
  if (toDays(date) < toDays(startsOn)) return false;
  final s = startsOn.split('-').map(int.parse).toList();
  final p = date.split('-').map(int.parse).toList();
  final (y, m, d) = (p[0], p[1], p[2]);
  bool dayMatches(List<int> days) {
    final dim = _daysInMonth(y, m);
    return days.any((n) => (n > 0 ? n : dim + 1 + n) == d);
  }

  // BYMONTHDAY picks the days; BYDAY then narrows them (Friday the 13th).
  bool byDays() =>
      (rule.byMonthDay.isEmpty || dayMatches(rule.byMonthDay)) &&
      (rule.byDay.isEmpty || rule.byDay.contains(weekday(date)));

  switch (rule.freq) {
    case Freq.daily:
      if (rule.byDay.isNotEmpty && !rule.byDay.contains(weekday(date))) {
        return false;
      }
      return (toDays(date) - toDays(startsOn)) % rule.interval == 0;
    case Freq.weekly:
      final days = rule.byDay.isNotEmpty ? rule.byDay : [weekday(startsOn)];
      if (!days.contains(weekday(date))) return false;
      int mondayOf(String x) => toDays(x) - (weekday(x) - 1);
      final weeks = (mondayOf(date) - mondayOf(startsOn)) ~/ 7;
      return weeks % rule.interval == 0;
    case Freq.monthly:
      final months = (y - s[0]) * 12 + (m - s[1]);
      if (months % rule.interval != 0) return false;
      if (rule.byMonthDay.isNotEmpty || rule.byDay.isNotEmpty) return byDays();
      return d == s[2]; // 31st: months without it are skipped (RFC 5545)
    case Freq.yearly:
      if ((y - s[0]) % rule.interval != 0) return false;
      // Without BYMONTH, BYMONTHDAY and BYDAY cover the whole year (RFC 5545).
      if (rule.byMonthDay.isNotEmpty || rule.byDay.isNotEmpty) return byDays();
      return m == s[1] && d == s[2]; // 29 Feb: only in leap years (RFC 5545)
  }
}

/// First occurrence on or after [from] (searches up to ~8 years).
String? nextOccurrence(RRule rule, String startsOn, String from) {
  var day = toDays(from) > toDays(startsOn) ? toDays(from) : toDays(startsOn);
  final years = rule.freq == Freq.yearly ? rule.interval : 1;
  final limit = day + 366 * 8 * years;
  for (; day <= limit; day++) {
    final date = fromDays(day);
    if (occursOn(rule, startsOn, date)) return date;
  }
  return null;
}

/// next_due_on (spec 9.1): fixed → next occurrence from today (a missed
/// one lapses); interval → last done + N days, or the start day when never
/// done (it may be in the past: it waits on today's list); quota → null.
String? nextDueOn({
  required String scheduleKind,
  String? rrule,
  required String startsOn,
  int? intervalDays,
  required String today,
  String? lastDone,
}) {
  switch (scheduleKind) {
    case 'fixed':
      final rule = parseRRule(rrule ?? '');
      final from = lastDone != null && toDays(lastDone) >= toDays(today)
          ? addDays(lastDone, 1)
          : today;
      return nextOccurrence(rule, startsOn, from);
    case 'interval':
      return lastDone != null ? addDays(lastDone, intervalDays ?? 1) : startsOn;
    default:
      return null;
  }
}

// ---- time zones ----

var _tzReady = false;

/// Loads the time zone database once (bundled with the `timezone` package).
tz.Location location(String name) {
  if (!_tzReady) {
    tzdata.initializeTimeZones();
    _tzReady = true;
  }
  return tz.getLocation(name);
}

({String date, int h, int m}) _zonedParts(DateTime instant, tz.Location loc) {
  final t = tz.TZDateTime.from(instant, loc);
  final date =
      '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
  return (date: date, h: t.hour, m: t.minute);
}

/// Minutes since local midnight on the wall clock (07:20 → 440), also on
/// clock-change days, when the time since midnight differs by an hour.
int localMinuteOfDay(DateTime instant, String tzName) {
  final p = _zonedParts(instant, location(tzName));
  return p.h * 60 + p.m;
}

/// The user's day for an instant: the day starts at [rollover] (04:00).
String localDay(DateTime instant, String tzName, {String rollover = '04:00'}) {
  final p = _zonedParts(instant, location(tzName));
  final r = rollover.split(':').map(int.parse).toList();
  return p.h * 60 + p.m < r[0] * 60 + r[1] ? addDays(p.date, -1) : p.date;
}

/// Instant of a local date and time in [tzName]. A time that does not
/// exist (spring-forward gap) moves forward by the gap; an ambiguous time
/// (fall-back) takes the earlier instant.
DateTime zonedInstant(String date, String time, String tzName) {
  final loc = location(tzName);
  final hm = time.split(':').map(int.parse).toList();
  final wanted = toDays(date) * _dayMs + (hm[0] * 60 + hm[1]) * 60000;
  int offsetAt(int t) => loc.timeZone(t).offset;
  final candidates = [
    wanted - offsetAt(wanted - 12 * 3600000),
    wanted - offsetAt(wanted + 12 * 3600000),
  ]..sort();
  for (final t in candidates) {
    final instant = DateTime.fromMillisecondsSinceEpoch(t, isUtc: true);
    final p = _zonedParts(instant, loc);
    if (p.date == date && p.h == hm[0] && p.m == hm[1]) return instant;
  }
  // In a gap: the offset from before the gap lands after it.
  return DateTime.fromMillisecondsSinceEpoch(
    wanted - offsetAt(wanted - 12 * 3600000),
    isUtc: true,
  );
}
