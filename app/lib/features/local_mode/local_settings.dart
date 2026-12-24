import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../../data/block_sources.dart' show isoDay;
import '../../data/file_saver.dart';
import '../../data/local_db.dart';
import '../../data/on_device_db.dart';
import '../../data/row_json.dart';
import '../../l10n/app_localizations.dart';
import '../../notifications/notification_service.dart';
import '../dashboard/dashboard_screen.dart' show clockProvider;
import '../onboarding/welcome_screen.dart' show profileProvider;
import '../settings/memory_screen.dart';
import '../settings/privacy_section.dart' show HideContentSwitch;

/// Everything of the local database as one JSON file: rows by table, in
/// the same form as on the server.
Future<String> exportLocalData(LocalDb db, DateTime now) async {
  final tables = <String, Object?>{};
  for (final t in db.allTables) {
    final name = t.actualTableName;
    if (name == 'outbox' || name == 'sync_cursors') continue;
    tables[name] = await rowsAsJson(db, name);
  }
  return const JsonEncoder.withIndent('  ').convert({
    'app': 'second-brain',
    'format': 1,
    'exported_at': now.toUtc().toIso8601String(),
    'tables': tables,
  });
}

/// Settings of local mode: hours the reminders follow (signed in the
/// assistant changes them), facts, a file with all data, deleting all.
class LocalSettings extends ConsumerWidget {
  const LocalSettings({super.key});

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final now = ref.read(clockProvider)();
    try {
      final json = await exportLocalData(ref.read(localDbProvider)!, now);
      final saved = await ref
          .read(fileSaverProvider)
          .save('second-brain-${isoDay(now)}.json', json);
      if (!saved) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.settingsExportSaved)));
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.localSaveFailed)));
    }
  }

  Future<void> _wipe(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final db = ref.read(localDbProvider);
    final scheduler = ref.read(notificationSchedulerProvider);
    final container = ProviderScope.containerOf(context);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.settingsWipeTitle),
        content: SingleChildScrollView(child: Text(l10n.settingsWipeBody)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.settingsDeleteConfirm),
          ),
        ],
      ),
    );
    if (ok != true || db is! OnDeviceDb) return;
    try {
      await db.wipe();
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.localActionFailed)));
      return;
    }
    nav.popUntil((r) => r.isFirst);
    await scheduler.cancelAll();
    // Starts over with a new user and the two fixed tiles.
    container.invalidate(onDeviceUserProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(localDbProvider);
    final userId = ref.watch(authUserProvider).value?.id;
    final profile = ref.watch(profileProvider).value;
    if (!ref.watch(localModeProvider) || db == null || userId == null) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    Widget header(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(title, style: text.labelLarge),
    );
    Widget hour(String title, String column, String value) => ListTile(
      title: Text(title, style: text.bodyMedium),
      trailing: Text(value, style: text.bodyMedium),
      onTap: () async {
        final t = value.split(':').map(int.parse).toList();
        final picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: t[0], minute: t[1]),
        );
        if (picked == null) return;
        await db.patchRow('profiles', userId, {
          column:
              '${picked.hour.toString().padLeft(2, '0')}:'
              '${picked.minute.toString().padLeft(2, '0')}',
        });
      },
    );
    String hhmm(String? t, String fallback) =>
        t == null || t.length < 5 ? fallback : t.substring(0, 5);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        header(l10n.settingsDay),
        hour(
          l10n.settingsDayStart,
          'day_start',
          hhmm(profile?.dayStart, '08:00'),
        ),
        hour(
          l10n.settingsEveningStart,
          'evening_start',
          hhmm(profile?.eveningStart, '19:30'),
        ),
        hour(
          l10n.settingsQuietFrom,
          'quiet_from',
          hhmm(profile?.quietFrom, '22:30'),
        ),
        hour(l10n.settingsQuietTo, 'quiet_to', hhmm(profile?.quietTo, '07:30')),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(l10n.settingsDayHint, style: text.bodySmall),
        ),
        const Divider(),
        header(l10n.settingsPrivacy),
        const HideContentSwitch(),
        ListTile(
          title: Text(l10n.memoryTitle, style: text.bodyMedium),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const MemoryScreen())),
        ),
        ListTile(
          title: Text(l10n.settingsExport, style: text.bodyMedium),
          subtitle: Text(l10n.settingsExportLocalHint, style: text.bodySmall),
          onTap: () => _export(context, ref),
        ),
        ListTile(
          title: Text(l10n.settingsWipe, style: text.bodyMedium),
          onTap: () => _wipe(context, ref),
        ),
      ],
    );
  }
}
