import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../../data/block_sources.dart' show isoDay;
import '../../data/phone_calendar.dart';
import '../../l10n/app_localizations.dart';
import '../dashboard/dashboard_screen.dart' show clockProvider;

/// Today's events of the phone's calendar, or null when the switch in
/// Settings is off. Read again every time the view opens.
final calendarTodayProvider =
    FutureProvider.autoDispose<List<Map<String, Object?>>?>((ref) async {
      if (!await ref.watch(calendarSettingProvider.future)) return null;
      final now = ref.watch(clockProvider)();
      final from = DateTime(now.year, now.month, now.day);
      final to = DateTime(from.year, from.month, from.day + 1);
      final entries = await ref.watch(phoneCalendarProvider).between(from, to);
      // One day of the same list the chat gets: sorted, titles cut.
      return [
        for (final e in calendarJson(entries, now))
          if (e['date'] == isoDay(from)) e,
      ];
    });

/// Local mode: the phone's calendar in the view of "Na dziś", read only.
/// (Signed in, the assistant uses it for the day plan.)
class CalendarToday extends ConsumerWidget {
  const CalendarToday({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(localModeProvider)) return const SizedBox.shrink();
    final events = ref.watch(calendarTodayProvider).value;
    if (events == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.calendarToday, style: text.labelLarge),
          const SizedBox(height: 4),
          if (events.isEmpty)
            Text(l10n.calendarTodayEmpty, style: text.bodyMedium),
          for (final e in events)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '${e['start'] ?? l10n.calendarAllDay} · ${e['title']}',
                style: text.bodyMedium,
              ),
            ),
        ],
      ),
    );
  }
}
