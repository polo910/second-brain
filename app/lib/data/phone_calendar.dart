import 'package:device_calendar_plus/device_calendar_plus.dart';
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'block_sources.dart' show isoDay;

/// One event from the phone's calendar, as sent to `chat` (8.5, `calendar`).
class CalendarEntry {
  const CalendarEntry({
    required this.title,
    required this.start,
    required this.end,
    this.allDay = false,
  });

  final String title;
  final DateTime start;
  final DateTime end;
  final bool allDay;
}

/// Read-only access to the phone's calendar (spec 13, etap 6), behind an
/// interface; tests use a fake.
abstract class PhoneCalendar {
  /// Asks for access when needed; false when the user said no.
  Future<bool> requestAccess();

  /// Events overlapping [from, to); empty without access.
  Future<List<CalendarEntry>> between(DateTime from, DateTime to);
}

class DevicePhoneCalendar implements PhoneCalendar {
  @override
  Future<bool> requestAccess() async {
    try {
      final status = await DeviceCalendar.instance.requestPermissions();
      return status == CalendarPermissionStatus.granted;
    } on Object {
      return false;
    }
  }

  @override
  Future<List<CalendarEntry>> between(DateTime from, DateTime to) async {
    try {
      final status = await DeviceCalendar.instance.hasPermissions();
      if (status != CalendarPermissionStatus.granted) return const [];
      final events = await DeviceCalendar.instance.listEvents(from, to);
      return [
        for (final e in events)
          CalendarEntry(
            title: e.title,
            start: e.startDate,
            end: e.endDate,
            allDay: e.isAllDay,
          ),
      ];
    } on Object {
      return const [];
    }
  }
}

final phoneCalendarProvider = Provider<PhoneCalendar>(
  (ref) => DevicePhoneCalendar(),
);

/// Whether the day plan may read the phone's calendar: a setting of this
/// phone, off by default (like the app lock).
class CalendarSetting extends AsyncNotifier<bool> {
  static const key = 'phone_calendar';

  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(key) ?? false;

  Future<void> set(bool on) async {
    await (await SharedPreferences.getInstance()).setBool(key, on);
    state = AsyncData(on);
  }
}

final calendarSettingProvider = AsyncNotifierProvider<CalendarSetting, bool>(
  CalendarSetting.new,
);

/// How far ahead the chat gets the calendar: a week plan (10.5) at most.
const calendarDays = 7;

/// Upper bounds of the `calendar` field (checked again by the backend).
const calendarMaxEntries = 60;
const calendarMaxTitle = 120;

String _hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// The `calendar` field of a chat request: one entry per day, local
/// dates and times; all-day events have no times and repeat on every day
/// they cover. Empty titles are skipped.
List<Map<String, Object?>> calendarJson(
  List<CalendarEntry> entries,
  DateTime now,
) {
  final first = DateTime(now.year, now.month, now.day);
  final out = <(DateTime, Map<String, Object?>)>[];
  for (final e in entries) {
    var title = e.title.trim();
    if (title.isEmpty) continue;
    // Cut between characters as people see them, never inside an emoji.
    if (title.length > calendarMaxTitle) {
      title = title.characters.take(calendarMaxTitle).toString();
    }
    for (var i = 0; i < calendarDays; i++) {
      final day = DateTime(first.year, first.month, first.day + i);
      final next = DateTime(day.year, day.month, day.day + 1);
      if (e.allDay) {
        final s = DateTime(e.start.year, e.start.month, e.start.day);
        var end = DateTime(e.end.year, e.end.month, e.end.day);
        if (!end.isAfter(s)) end = DateTime(s.year, s.month, s.day + 1);
        if (!s.isAfter(day) && end.isAfter(day)) {
          out.add((day, {'title': title, 'date': isoDay(day)}));
        }
      } else {
        final start = e.start.toLocal();
        if (start.isBefore(day) || !start.isBefore(next)) continue;
        final end = e.end.toLocal();
        out.add((
          start,
          {
            'title': title,
            'date': isoDay(day),
            'start': _hhmm(start),
            if (end.isAfter(start) && end.isBefore(next)) 'end': _hhmm(end),
          },
        ));
      }
    }
  }
  out.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, m) in out.take(calendarMaxEntries)) m];
}

/// Calendar for the next request (the caller checks the setting), or
/// null when it cannot be read.
Future<List<Map<String, Object?>>?> calendarForChat(
  Ref ref,
  DateTime now,
) async {
  try {
    final from = DateTime(now.year, now.month, now.day);
    final to = DateTime(from.year, from.month, from.day + calendarDays);
    final entries = await ref.read(phoneCalendarProvider).between(from, to);
    return calendarJson(entries, now);
  } on Object {
    return null; // the chat works without the calendar
  }
}
