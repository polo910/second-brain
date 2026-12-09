import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/notifications/planner.dart';

final l10n = lookupAppLocalizations(const Locale('pl'));

/// Monday 2026-11-30, 10:00 in Warsaw.
final monday10 = DateTime.utc(2026, 11, 30, 9);

PlanRoutine daily(
  String id,
  String title, {
  String? time,
  Set<String> done = const {},
}) => PlanRoutine(
  id: id,
  title: title,
  scheduleKind: 'fixed',
  rrule: 'FREQ=DAILY',
  startsOn: '2026-11-01',
  timeOfDay: time,
  doneDays: done,
);

List<Planned> run({
  PlannerProfile profile = const PlannerProfile(),
  List<PlanRoutine> routines = const [],
  List<PlanTask> tasks = const [],
  DateTime? now,
}) => plan(
  profile: profile,
  routines: routines,
  tasks: tasks,
  now: now ?? monday10,
  l10n: l10n,
);

void main() {
  test('daily evening routine: 14 days, template text, stable unique ids', () {
    final p = run(routines: [daily('r1', 'Mycie włosów', time: 'evening')]);
    expect(p, hasLength(14));
    expect(p.first.at, DateTime.utc(2026, 11, 30, 18, 30));
    expect(p.first.title, 'Dziś wieczór: mycie włosów');
    expect(p.first.body, isNull);
    expect(p.first.refs, ['r1']);
    expect(p.map((x) => x.id).toSet(), hasLength(14));
    expect(
      run(routines: [daily('r1', 'Mycie włosów', time: 'evening')]).first.id,
      p.first.id,
    );
  });

  test('parts of the day; a time already past today starts tomorrow', () {
    final p = run(
      routines: [
        daily('r1', 'Zęby', time: 'morning'),
        daily('r2', 'Woda', time: 'afternoon'),
      ],
    );
    expect(p.first.at, DateTime.utc(2026, 11, 30, 13), reason: '14:00 today');
    expect(p.first.title, 'Dziś po południu: woda');
    final morning = p.firstWhere((x) => x.refs.contains('r1'));
    expect(
      morning.at,
      DateTime.utc(2026, 12, 1, 7, 30),
      reason: 'day_start + 30 min',
    );
    expect(morning.title, 'Dziś rano: zęby');
  });

  test('same moment → one notification with the list', () {
    final p = run(
      routines: [
        daily('r1', 'Zęby', time: 'evening'),
        daily('r2', 'Rozciąganie', time: 'evening'),
      ],
      tasks: const [
        PlanTask(
          id: 'i1',
          title: 'Pranie',
          dueDate: '2026-11-30',
          dueWindow: 'evening',
        ),
      ],
    );
    expect(p.first.title, '3 rzeczy na wieczór');
    expect(p.first.body, 'Zęby, Rozciąganie, Pranie');
    expect(p.first.refs, ['r1', 'r2', 'i1']);
  });

  test(
    'quiet hours move a notification to their end, except an exact time',
    () {
      const late = PlannerProfile(eveningStart: '23:00');
      final moved = run(
        profile: late,
        routines: [daily('r1', 'Zęby', time: 'evening')],
      );
      expect(
        moved.first.at,
        DateTime.utc(2026, 12, 1, 6, 30),
        reason: '07:30 next morning',
      );
      final exact = run(
        profile: late,
        routines: [daily('r1', 'Pranie', time: '23:00')],
      );
      expect(exact.first.at, DateTime.utc(2026, 11, 30, 22));
      expect(exact.first.title, 'Pranie');
      expect(exact.first.exact, isTrue, reason: 'may use an exact alarm');
      expect(moved.first.exact, isFalse);
    },
  );

  test('at most 4 local notifications a day', () {
    final tasks = [
      for (var h = 11; h <= 16; h++)
        PlanTask(
          id: 't$h',
          title: 'Zadanie $h',
          dueDate: '2026-11-30',
          dueTime: '$h:00',
        ),
    ];
    final p = run(tasks: tasks);
    expect(p, hasLength(4));
    expect(p.map((x) => x.title), [
      'Zadanie 11',
      'Zadanie 12',
      'Zadanie 13',
      'Zadanie 14',
    ]);
  });

  test('plans at most 48 (iOS keeps 64)', () {
    final p = run(
      routines: [
        daily('a', 'A', time: '09:00'),
        daily('b', 'B', time: '12:00'),
        daily('c', 'C', time: '15:00'),
        daily('d', 'D', time: '18:00'),
      ],
    );
    expect(p, hasLength(48));
    expect(p.last.at.isAfter(p.first.at), isTrue);
  });

  test(
    '200 tasks and 50 routines: within the limits, nearest first (41.7)',
    () {
      final tasks = [
        for (var i = 0; i < 200; i++)
          PlanTask(
            id: 'task$i',
            title: 'Zadanie $i ${'🧺' * (i % 3)}',
            dueDate: '2026-12-${(1 + i % 13).toString().padLeft(2, '0')}',
            dueTime: i % 4 == 0
                ? null
                : '${(8 + i % 13).toString().padLeft(2, '0')}:${(i % 4) * 15}'
                      .padRight(5, '0'),
            dueWindow: i % 4 == 0 ? 'evening' : null,
          ),
        // The nearest one: today 10:30, half an hour from now.
        const PlanTask(
          id: 'soon',
          title: 'Najbliższe',
          dueDate: '2026-11-30',
          dueTime: '10:30',
        ),
      ];
      final routines = [
        for (var i = 0; i < 50; i++)
          daily('r$i', 'Rutyna $i', time: ['morning', 'evening', null][i % 3]),
      ];
      final p = run(tasks: tasks, routines: routines);

      expect(p.length, lessThanOrEqualTo(maxPlanned));
      expect(p.first.title, 'Najbliższe');
      for (var i = 1; i < p.length; i++) {
        expect(
          p[i].at.isAfter(p[i - 1].at),
          isTrue,
          reason: 'sorted, no dupes',
        );
      }
      expect(p.every((x) => x.at.isAfter(monday10)), isTrue);
      expect({for (final x in p) x.id}, hasLength(p.length));
      final perDay = <String, int>{};
      for (final x in p) {
        final d = x.at.toIso8601String().substring(0, 10);
        perDay[d] = (perDay[d] ?? 0) + 1;
      }
      expect(perDay.values.every((n) => n <= localDailyBudget), isTrue);
      // A joined notification still lists everything it stands for.
      final grouped = p.where((x) => x.refs.length > 1);
      expect(grouped, isNotEmpty);
      for (final g in grouped) {
        expect(g.body!.split(', '), hasLength(g.refs.length));
      }
    },
  );

  test('done today, quota and past tasks give nothing today', () {
    final p = run(
      routines: [
        daily('r1', 'Zęby', time: 'evening', done: {'2026-11-30'}),
        const PlanRoutine(
          id: 'q',
          title: 'Bieganie',
          scheduleKind: 'quota',
          startsOn: '2026-11-01',
        ),
      ],
      tasks: const [
        PlanTask(
          id: 'i1',
          title: 'Wczoraj',
          dueDate: '2026-11-29',
          dueTime: '18:00',
        ),
      ],
    );
    expect(p.first.at, DateTime.utc(2026, 12, 1, 18, 30));
    expect(p.every((x) => x.refs.single == 'r1'), isTrue);
  });

  test('before/after the main block, or morning/afternoon without it', () {
    const withBlock = PlannerProfile(
      mainBlock: MainBlock(days: [1, 2, 3, 4, 5], from: '09:00', to: '16:00'),
    );
    final tue = run(
      profile: withBlock,
      tasks: const [
        PlanTask(
          id: 'a',
          title: 'Przed',
          dueDate: '2026-12-01',
          dueWindow: 'before_main',
        ),
        PlanTask(
          id: 'b',
          title: 'Po',
          dueDate: '2026-12-01',
          dueWindow: 'after_main',
        ),
      ],
    );
    expect(tue.map((x) => x.at), [
      DateTime.utc(2026, 12, 1, 7),
      DateTime.utc(2026, 12, 1, 15, 30),
    ]);
    final sat = run(
      profile: withBlock,
      tasks: const [
        PlanTask(
          id: 'a',
          title: 'Przed',
          dueDate: '2026-12-05',
          dueWindow: 'before_main',
        ),
      ],
    );
    expect(
      sat.single.at,
      DateTime.utc(2026, 12, 5, 7, 30),
      reason: 'no block on Saturday: morning',
    );
  });

  test('times follow the switch to summer time', () {
    final p = run(
      routines: [daily('r1', 'Zęby', time: 'evening')],
      now: DateTime.utc(2027, 3, 27, 9),
    );
    expect(p[0].at, DateTime.utc(2027, 3, 27, 18, 30));
    expect(p[1].at, DateTime.utc(2027, 3, 28, 17, 30));
  });

  group('per routine kind (9.1)', () {
    PlanRoutine hair(String due, {Set<String> done = const {}}) => PlanRoutine(
      id: 'h',
      title: 'Mycie włosów',
      scheduleKind: 'interval',
      startsOn: '2026-11-01',
      timeOfDay: 'evening',
      nextDueOn: due,
      doneDays: done,
    );
    List<String> days(List<Planned> p) =>
        p.map((x) => x.at.toIso8601String().substring(0, 10)).toList();

    test('interval due today: today and the next two days, then silence', () {
      expect(days(run(routines: [hair('2026-11-30')])), [
        '2026-11-30',
        '2026-12-01',
        '2026-12-02',
      ]);
    });

    test('interval due two days ago: only one reminder left', () {
      expect(days(run(routines: [hair('2026-11-28')])), ['2026-11-30']);
    });

    test('interval done after it was due: nothing until the next due date', () {
      expect(
        run(
          routines: [
            hair('2026-11-30', done: {'2026-11-30'}),
          ],
        ),
        isEmpty,
      );
    });

    test('interval due later: reminders start on the due day', () {
      expect(days(run(routines: [hair('2026-12-03')])), [
        '2026-12-03',
        '2026-12-04',
        '2026-12-05',
      ]);
    });

    test('fixed: a missed day lapses, the next one comes as planned', () {
      const saturdays = PlanRoutine(
        id: 'n',
        title: 'Paznokcie',
        scheduleKind: 'fixed',
        rrule: 'FREQ=WEEKLY;BYDAY=SA',
        startsOn: '2026-11-01',
        timeOfDay: 'morning',
        doneDays: {},
      );
      expect(days(run(routines: [saturdays])), ['2026-12-05', '2026-12-12']);
    });
  });

  test('hidden content: neutral title, no list on the lock screen', () {
    final p = run(
      profile: const PlannerProfile(hideContent: true),
      routines: [
        daily('r1', 'Leki', time: 'evening'),
        daily('r2', 'Zęby', time: 'evening'),
      ],
    );
    expect(p.first.title, 'Masz przypomnienie');
    expect(p.first.body, isNull);
    expect(p.first.refs, ['r1', 'r2'], reason: 'actions still know what it is');
  });

  test('a broken rule is skipped, others still planned', () {
    final p = run(
      routines: [
        const PlanRoutine(
          id: 'x',
          title: 'Zła',
          scheduleKind: 'fixed',
          rrule: 'FREQ=HOURLY',
          startsOn: '2026-11-01',
        ),
        daily('r1', 'Zęby', time: 'evening'),
      ],
    );
    expect(p.every((x) => x.refs.single == 'r1'), isTrue);
  });

  test('a task without time or window comes in the morning (spec 11)', () {
    final p = run(
      tasks: const [
        PlanTask(id: 'i1', title: 'Rachunki', dueDate: '2026-12-01'),
      ],
    );
    expect(p.single.refs, ['i1']);
    expect(p.single.title, 'Dziś rano: rachunki'); // decisions 2026-11-30
    // day_start 08:00 + 30 min, Warsaw (UTC+1).
    expect(p.single.at, DateTime.utc(2026, 12, 1, 7, 30));
  });

  test('notification texts: no exclamation marks, no "zapomniałeś" (11)', () {
    final arb = jsonDecode(
      File('lib/l10n/app_pl.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final texts = arb.entries.where((e) => e.key.startsWith('notif'));
    expect(texts, isNotEmpty);
    for (final e in texts) {
      final text = (e.value as String).toLowerCase();
      expect(text.contains('!'), isFalse, reason: e.key);
      expect(text.contains('zapomnia'), isFalse, reason: e.key);
    }
  });
}
