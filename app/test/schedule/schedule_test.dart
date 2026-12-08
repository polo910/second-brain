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
}
