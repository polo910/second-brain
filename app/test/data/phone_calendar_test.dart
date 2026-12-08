import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/data/phone_calendar.dart';
import 'package:second_brain/features/chat/chat_screen.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/settings/calendar_switch.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_chat_api.dart';
import '../helpers/pump_app.dart';

class FakeCalendar implements PhoneCalendar {
  FakeCalendar([this.entries = const []]);
  final List<CalendarEntry> entries;
  var granted = true;
  var asked = 0;
  (DateTime, DateTime)? range;

  @override
  Future<bool> requestAccess() async {
    asked++;
    return granted;
  }

  @override
  Future<List<CalendarEntry>> between(DateTime from, DateTime to) async {
    range = (from, to);
    return entries;
  }
}

final now = DateTime(2026, 12, 7, 9); // Monday

void main() {
  group('calendarJson', () {
    test('local dates and times, sorted, only the next 7 days', () {
      final json = calendarJson([
        CalendarEntry(
          title: '  Wykład z analizy ',
          start: DateTime(2026, 12, 8, 10, 15),
          end: DateTime(2026, 12, 8, 11, 45),
        ),
        CalendarEntry(
          title: 'Dentysta',
          start: DateTime(2026, 12, 7, 16),
          end: DateTime(2026, 12, 7, 16, 30),
        ),
        CalendarEntry(
          title: 'Za daleko',
          start: DateTime(2026, 12, 14, 9),
          end: DateTime(2026, 12, 14, 10),
        ),
        CalendarEntry(
          title: 'Wczoraj',
          start: DateTime(2026, 12, 6, 9),
          end: DateTime(2026, 12, 6, 10),
        ),
        CalendarEntry(
          title: '   ',
          start: DateTime(2026, 12, 7, 12),
          end: DateTime(2026, 12, 7, 13),
        ),
      ], now);
      expect(json, [
        {
          'title': 'Dentysta',
          'date': '2026-12-07',
          'start': '16:00',
          'end': '16:30',
        },
        {
          'title': 'Wykład z analizy',
          'date': '2026-12-08',
          'start': '10:15',
          'end': '11:45',
        },
      ]);
    });

    test('all-day events repeat on every day they cover; no times', () {
      final json = calendarJson([
        CalendarEntry(
          title: 'Wyjazd',
          start: DateTime(2026, 12, 5),
          end: DateTime(2026, 12, 9),
          allDay: true,
        ),
        CalendarEntry(
          title: 'Urodziny Ani',
          start: DateTime(2026, 12, 10),
          end: DateTime(2026, 12, 10),
          allDay: true,
        ),
      ], now);
      expect(json, [
        {'title': 'Wyjazd', 'date': '2026-12-07'},
        {'title': 'Wyjazd', 'date': '2026-12-08'},
        {'title': 'Urodziny Ani', 'date': '2026-12-10'},
      ]);
    });

    test('an event past midnight has no end; long titles and lists cut', () {
      final json = calendarJson([
        CalendarEntry(
          title: 'x' * 300,
          start: DateTime(2026, 12, 7, 23),
          end: DateTime(2026, 12, 8, 1),
        ),
        for (var i = 0; i < 100; i++)
          CalendarEntry(
            title: 'Spotkanie $i',
            start: DateTime(2026, 12, 9, 8),
            end: DateTime(2026, 12, 9, 9),
          ),
      ], now);
      expect(json.first['title'], hasLength(calendarMaxTitle));
      expect(json.first.containsKey('end'), isFalse);
      expect(json, hasLength(calendarMaxEntries));
    });
  });

  test('long titles are cut between characters, not inside an emoji', () {
    // The family emoji spans UTF-16 units calendarMaxTitle-1 .. +6.
    final title = '${'x' * (calendarMaxTitle - 1)}👨‍👩‍👧 dalej';
    final json = calendarJson([
      CalendarEntry(
        title: title,
        start: DateTime(2026, 12, 7, 10),
        end: DateTime(2026, 12, 7, 11),
      ),
    ], DateTime(2026, 12, 7, 8));
    final cut = json.single['title']! as String;
    expect(cut, '${'x' * (calendarMaxTitle - 1)}👨‍👩‍👧');
  });

  group('settings switch', () {
    Future<FakeCalendar> pumpSwitch(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final calendar = FakeCalendar();
      await pumpThemed(
        tester,
        const Scaffold(body: CalendarSwitch()),
        overrides: [phoneCalendarProvider.overrideWithValue(calendar)],
      );
      await tester.pumpAndSettle();
      return calendar;
    }

    testWidgets('off by default; on after access is granted', (tester) async {
      final calendar = await pumpSwitch(tester);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(calendar.asked, 1);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(CalendarSetting.key), isTrue);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(prefs.getBool(CalendarSetting.key), isFalse);
    });

    testWidgets('denied access keeps it off and says why', (tester) async {
      final calendar = await pumpSwitch(tester);
      calendar.granted = false;
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      expect(find.textContaining('Brak zgody na kalendarz'), findsOneWidget);
    });
  });

  group('chat request', () {
    final dentist = CalendarEntry(
      title: 'Dentysta',
      start: DateTime(2026, 12, 7, 16),
      end: DateTime(2026, 12, 7, 16, 30),
    );

    Future<(FakeChatApi, FakeCalendar)> pumpChat(
      WidgetTester tester, {
      required bool on,
    }) async {
      SharedPreferences.setMockInitialValues({CalendarSetting.key: on});
      final api = FakeChatApi();
      final calendar = FakeCalendar([dentist]);
      await pumpThemed(
        tester,
        const ChatScreen(),
        overrides: [
          chatApiProvider.overrideWithValue(api),
          phoneCalendarProvider.overrideWithValue(calendar),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'co mam dziś?');
      await tester.tap(find.byTooltip('Wyślij'));
      await tester.pumpAndSettle();
      return (api, calendar);
    }

    testWidgets('carries the next 7 days when the setting is on', (
      tester,
    ) async {
      final (api, calendar) = await pumpChat(tester, on: true);
      expect(api.requests.single.toJson()['calendar'], [
        {
          'title': 'Dentysta',
          'date': '2026-12-07',
          'start': '16:00',
          'end': '16:30',
        },
      ]);
      expect(calendar.range, (DateTime(2026, 12, 7), DateTime(2026, 12, 14)));
    });

    testWidgets('no calendar field when the setting is off', (tester) async {
      final (api, calendar) = await pumpChat(tester, on: false);
      expect(api.requests.single.toJson().containsKey('calendar'), isFalse);
      expect(calendar.range, isNull);
    });
  });

  test('button taps and photos never carry the calendar', () {
    const tap = ChatRequest(
      clientMsgId: 'a',
      confirmToken: 't',
      confirmAccept: true,
    );
    const photo = ChatRequest(clientMsgId: 'b', imagePath: 'u/p.jpg');
    const onboarding = ChatRequest(
      clientMsgId: 'c',
      text: 'hej',
      mode: 'onboarding',
    );
    const typed = ChatRequest(clientMsgId: 'd', text: 'hej');
    expect([tap, photo, onboarding, typed].map((r) => r.wantsCalendar), [
      false,
      false,
      false,
      true,
    ]);
  });
}
