// Settings of local mode (92.5): hours, facts, export, deleting all, the
// phone's calendar on "Na dziś".
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/file_saver.dart';
import 'package:second_brain/data/memory_api.dart';
import 'package:second_brain/data/on_device_db.dart';
import 'package:second_brain/data/phone_calendar.dart';
import 'package:second_brain/features/local_mode/calendar_today.dart';
import 'package:second_brain/features/local_mode/local_settings.dart';
import 'package:second_brain/features/local_mode/manual_entry.dart';
import 'package:second_brain/features/onboarding/auth_gate.dart';
import 'package:second_brain/features/onboarding/welcome_screen.dart';
import 'package:second_brain/features/settings/memory_screen.dart';
import 'package:second_brain/features/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_scheduler.dart';
import '../../helpers/local_mode.dart';
import '../../helpers/pump_app.dart';

final now = DateTime(2026, 12, 23, 10);

class FakeSaver implements FileSaver {
  FakeSaver({this.answer = true});
  final bool? answer;
  String? name;
  String? content;

  @override
  Future<bool> save(String name, String content) async {
    if (answer == null) throw Exception('disk');
    this.name = name;
    this.content = content;
    return answer!;
  }
}

class FakeCalendar implements PhoneCalendar {
  @override
  Future<bool> requestAccess() async => true;

  @override
  Future<List<CalendarEntry>> between(DateTime from, DateTime to) async => [
    CalendarEntry(
      title: 'Spotkanie',
      start: DateTime(2026, 12, 23, 13),
      end: DateTime(2026, 12, 23, 14),
    ),
    CalendarEntry(
      title: 'Wigilia',
      start: DateTime(2026, 12, 24, 17),
      end: DateTime(2026, 12, 24, 20),
    ),
    CalendarEntry(
      title: 'Urlop',
      start: DateTime(2026, 12, 23),
      end: DateTime(2026, 12, 24),
      allDay: true,
    ),
  ];
}

Future<OnDeviceDb> readyDb() async {
  final db = memoryOnDeviceDb(clock: () => now);
  final id = await db.ensureUser();
  await db.patchRow('profiles', id, {
    'onboarded_at': '2026-12-23T08:00:00.000Z',
  });
  return db;
}

Future<void> pumpTall(
  WidgetTester tester,
  Widget home,
  List<Object> overrides,
) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpThemed(tester, home, overrides: overrides);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await settle(tester);
}

Future<void> finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}

/// A database another process holds.
class _LockedDb extends OnDeviceDb {
  _LockedDb() : super(NativeDatabase.memory());

  @override
  Future<void> wipe() => Future.error(StateError('locked'));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('hours are saved to the profile', (tester) async {
    final db = await readyDb();
    await pumpTall(tester, const SettingsScreen(), localOverrides(db));
    expect(find.text('22:30'), findsOneWidget);
    await tapText(tester, 'Cisza nocna od');
    await tapText(tester, 'OK');
    await tapText(tester, 'Ukryj treść powiadomień');
    final p = await db.select(db.profiles).getSingle();
    expect(p.quietFrom, '22:30');
    expect(jsonDecode(p.settings), {'hide_notification_content': true});
    await finish(tester);
  });

  testWidgets('export: every table as real JSON; backing out is quiet, a '
      'failure is said', (tester) async {
    final db = await readyDb();
    final entry = ManualEntry(
      db,
      (await db.select(db.profiles).getSingle()).id,
      () => now,
    );
    await entry.save(
      const EntryDraft(
        kind: EntryKind.event,
        title: 'Urodziny Żanety',
        date: '1990-01-05',
        yearly: true,
      ),
    );
    final saver = FakeSaver();
    await pumpTall(tester, const SettingsScreen(), [
      ...localOverrides(db, clock: () => now),
      fileSaverProvider.overrideWithValue(saver),
    ]);
    await tapText(tester, 'Pobierz moje dane');
    expect(find.text('Plik zapisany'), findsOneWidget);
    expect(saver.name, 'second-brain-2026-12-23.json');
    final tables =
        (jsonDecode(saver.content!) as Map<String, dynamic>)['tables']
            as Map<String, dynamic>;
    expect(
      tables.keys,
      containsAll([
        'profiles',
        'tiles',
        'items',
        'routines',
        'routine_logs',
        'events',
        'metrics',
        'metric_entries',
        'pantry_items',
        'memory_facts',
      ]),
    );
    final event = (tables['events'] as List).single as Map<String, dynamic>;
    expect(event['title'], 'Urodziny Żanety');
    expect(event['yearly'], isTrue);
    expect(event['remind_days_before'], [7, 1, 0]);
    expect(event['created_at'], endsWith('Z'));
    await finish(tester);

    await pumpTall(tester, const SettingsScreen(), [
      ...localOverrides(db, clock: () => now),
      fileSaverProvider.overrideWithValue(FakeSaver(answer: null)),
    ]);
    await tapText(tester, 'Pobierz moje dane');
    expect(find.textContaining('Nie udało się zapisać'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('deleting everything asks first, then starts from zero', (
    tester,
  ) async {
    final db = await readyDb();
    final before = (await db.select(db.profiles).getSingle()).id;
    await ManualEntry(
      db,
      before,
      () => now,
    ).save(const EntryDraft(kind: EntryKind.task, title: 'pranie'));
    final scheduler = FakeScheduler();
    await pumpTall(
      tester,
      const AuthGate(),
      localOverrides(db, clock: () => now, scheduler: scheduler),
    );
    await tester.tap(find.byTooltip('Ustawienia'));
    await settle(tester);
    await tapText(tester, 'Usuń wszystkie dane');
    await tapText(tester, 'Anuluj');
    expect(await db.select(db.items).get(), hasLength(1));

    await tapText(tester, 'Usuń wszystkie dane');
    await tapText(tester, 'Usuń na zawsze');
    await settle(tester, frames: 60);
    expect(await db.select(db.items).get(), isEmpty);
    expect(scheduler.cancelled, 1);
    expect((await db.allTiles()).length, 2, reason: 'fresh start');
    expect((await db.select(db.profiles).getSingle()).id, isNot(before));
    expect(find.byType(WelcomeScreen), findsOneWidget);
    await finish(tester);
  });

  testWidgets('deleting everything that fails says so, reminders stay', (
    tester,
  ) async {
    final db = _LockedDb();
    addTearDown(db.close);
    await db.ensureUser();
    final scheduler = FakeScheduler();
    await pumpTall(
      tester,
      const SettingsScreen(),
      localOverrides(db, scheduler: scheduler),
    );
    await tapText(tester, 'Usuń wszystkie dane');
    await tapText(tester, 'Usuń na zawsze');
    expect(find.textContaining('Nie udało się'), findsOneWidget);
    expect(find.textContaining('połączenie'), findsNothing);
    expect(scheduler.cancelled, 0);
    await finish(tester);
  });

  testWidgets('facts by hand: add, edit, delete', (tester) async {
    final db = await readyDb();
    await pumpTall(tester, const MemoryScreen(), [
      ...localOverrides(db),
      memoryApiProvider.overrideWithValue(LocalMemoryApi(db, 'u1')),
    ]);
    expect(find.textContaining('wpisujesz samodzielnie'), findsOneWidget);
    await tapText(tester, 'Dodaj fakt');
    await tester.enterText(find.byType(TextField), 'Lubię herbatę');
    await tapText(tester, 'Zapisz');
    expect(find.text('Lubię herbatę'), findsOneWidget);
    await tapText(tester, 'Lubię herbatę');
    await tester.enterText(find.byType(TextField), 'Lubię kawę');
    await tapText(tester, 'Zapisz');
    expect((await db.select(db.memoryFacts).getSingle()).fact, 'Lubię kawę');
    await tester.tap(find.byTooltip('Usuń'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Usuń'));
    await settle(tester);
    expect(await db.select(db.memoryFacts).get(), isEmpty);
    await finish(tester);
  });

  testWidgets('calendar on "Na dziś": only today, only when turned on', (
    tester,
  ) async {
    final db = await readyDb();
    Future<void> pump({required bool on}) {
      SharedPreferences.setMockInitialValues({CalendarSetting.key: on});
      return pumpTall(tester, const Scaffold(body: CalendarToday()), [
        ...localOverrides(db, clock: () => now),
        phoneCalendarProvider.overrideWithValue(FakeCalendar()),
      ]);
    }

    await pump(on: false);
    expect(find.text('Z kalendarza telefonu'), findsNothing);
    await finish(tester);
    await pump(on: true);
    expect(find.text('13:00 · Spotkanie'), findsOneWidget);
    expect(find.text('cały dzień · Urlop'), findsOneWidget);
    expect(find.textContaining('Wigilia'), findsNothing);
    await finish(tester);
  });

  test('local settings do not exist outside local mode', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(memoryApiProvider), isNull);
    expect(const LocalSettings(), isA<ConsumerWidget>());
  });
}
