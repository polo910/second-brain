import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/schedule/schedule.dart';

/// The same vectors as the backend's schedule_test.ts (spec 9.1).
final vectors = jsonDecode(
  File('../supabase/functions/_shared/schedule_vectors.json')
      .readAsStringSync(),
) as Map<String, dynamic>;

List<Map<String, dynamic>> group(String name) =>
    (vectors[name] as List).cast<Map<String, dynamic>>();

void main() {
  for (final v in group('occurrences')) {
    test('occurrences: ${v['name']}', () {
      final rule = parseRRule(v['rrule'] as String);
      final got = <String>[];
      var from = v['from'] as String;
      for (var i = 0; i < (v['expect'] as List).length; i++) {
        final next = nextOccurrence(rule, v['starts_on'] as String, from)!;
        got.add(next);
        from = addDays(next, 1);
      }
      expect(got, v['expect']);
    });
  }

  test('rules outside the allowed subset are rejected', () {
    for (final r in (vectors['invalid'] as List).cast<String>()) {
      expect(() => parseRRule(r), throwsA(isA<RRuleError>()), reason: r);
    }
  });

  for (final v in group('next_due')) {
    test('next_due_on: ${v['name']}', () {
      final r = v['routine'] as Map<String, dynamic>;
      expect(
        nextDueOn(
          scheduleKind: r['schedule_kind'] as String,
          rrule: r['rrule'] as String?,
          startsOn: r['starts_on'] as String,
          intervalDays: r['interval_days'] as int?,
          today: v['today'] as String,
          lastDone: v['last_done'] as String?,
        ),
        v['expect'],
      );
    });
  }

  for (final v in group('local_day')) {
    test('local day: ${v['name']}', () {
      expect(
        localDay(
          DateTime.parse(v['instant'] as String),
          v['tz'] as String,
          rollover: v['rollover'] as String,
        ),
        v['expect'],
      );
    });
  }

  for (final v in group('zoned')) {
    test('zoned instant: ${v['name']}', () {
      expect(
        zonedInstant(
          v['date'] as String,
          v['time'] as String,
          v['tz'] as String,
        ).toIso8601String(),
        DateTime.parse(v['expect'] as String).toIso8601String(),
      );
    });
  }

  test('local day at the edges of the world and on DST days (30.5)', () {
    String at(String utc, String zone) => localDay(DateTime.parse(utc), zone);
    // UTC+14: New Year comes first; before 04:00 it is still the old day.
    expect(at('2026-12-31T10:00:00Z', 'Pacific/Kiritimati'), '2026-12-31');
    expect(at('2026-12-31T14:30:00Z', 'Pacific/Kiritimati'), '2027-01-01');
    // UTC−11 (the last inhabited zone; Etc/GMT+12 is not in the bundled
    // database): New Year comes last.
    expect(at('2027-01-01T14:00:00Z', 'Pacific/Pago_Pago'), '2026-12-31');
    expect(at('2027-01-01T15:00:00Z', 'Pacific/Pago_Pago'), '2027-01-01');
    // Warsaw, spring forward: 04:30 CEST is 02:30 UTC.
    expect(at('2026-03-29T02:30:00Z', 'Europe/Warsaw'), '2026-03-29');
    expect(at('2026-03-29T01:59:00Z', 'Europe/Warsaw'), '2026-03-28');
    // Warsaw, fall back: 03:59 and 04:00 CET.
    expect(at('2026-10-25T02:59:00Z', 'Europe/Warsaw'), '2026-10-24');
    expect(at('2026-10-25T03:00:00Z', 'Europe/Warsaw'), '2026-10-25');
  });
}
