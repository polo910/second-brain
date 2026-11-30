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
}
