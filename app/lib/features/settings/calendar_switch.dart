import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../../data/phone_calendar.dart';
import '../../l10n/app_localizations.dart';

/// Settings switch: turning the phone calendar on asks for access first.
class CalendarSwitch extends ConsumerWidget {
  const CalendarSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final local = ref.watch(localModeProvider);
    final on = ref.watch(calendarSettingProvider).value ?? false;
    return SwitchListTile(
      title: Text(
        local ? l10n.calendarSettingLocal : l10n.calendarSetting,
        style: text.bodyMedium,
      ),
      subtitle: Text(
        local ? l10n.calendarSettingHintLocal : l10n.calendarSettingHint,
        style: text.bodySmall,
      ),
      value: on,
      onChanged: (value) async {
        final setting = ref.read(calendarSettingProvider.notifier);
        if (!value) return setting.set(false);
        final messenger = ScaffoldMessenger.of(context);
        if (await ref.read(phoneCalendarProvider).requestAccess()) {
          await setting.set(true);
        } else {
          messenger.showSnackBar(SnackBar(content: Text(l10n.calendarDenied)));
        }
      },
    );
  }
}
