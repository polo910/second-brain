import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/local_db.dart';
import '../../l10n/app_localizations.dart';
import '../../notifications/notification_service.dart';
import 'motion.dart';

/// "Dokładne godziny przypomnień" (spec 11), Android only: turning it on
/// asks the system for exact alarms first; denied → stays off.
class ExactAlarmsSwitch extends ConsumerWidget {
  const ExactAlarmsSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return SwitchListTile(
      title: Text(l10n.settingsExactAlarms, style: text.bodyMedium),
      subtitle: Text(l10n.settingsExactAlarmsHint, style: text.bodySmall),
      value: ref.watch(exactAlarmsSettingProvider),
      onChanged: (value) async {
        final setting = ref.read(exactAlarmsSettingProvider.notifier);
        final db = ref.read(localDbProvider);
        final allowed =
            value &&
            await ref.read(notificationSchedulerProvider).requestExactAlarms();
        setting.set(allowed);
        // Reminders already planned get the new kind of alarm.
        db?.readAgain();
      },
    );
  }
}
