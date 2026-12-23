import 'dart:async';

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/account_api.dart';
import '../../data/auth_service.dart';
import '../../data/local_db.dart';
import '../../data/memory_api.dart';
import '../../l10n/app_localizations.dart';
import '../chat/chat_controller.dart';
import '../onboarding/welcome_screen.dart' show profileProvider;
import 'memory_screen.dart';

const hideContentKey = 'hide_notification_content';

/// Settings for notifications and privacy (spec 11, 12). Shown when
/// signed in; demo mode has no account and no reminders.
class PrivacySection extends ConsumerWidget {
  const PrivacySection({super.key});

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
    String? done,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    try {
      await action();
      if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
    } on Object {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.settingsActionFailed)),
      );
    }
  }

  Future<void> _export(BuildContext context, AccountApi api) async {
    final l10n = AppLocalizations.of(context);
    await _run(context, () async {
      final url = await api.exportLink();
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.settingsExport),
          content: Text(l10n.settingsExportReady),
          actions: [
            TextButton(
              onPressed: () => Clipboard.setData(ClipboardData(text: url)),
              child: Text(l10n.settingsCopyLink),
            ),
            FilledButton(
              onPressed: () {
                unawaited(
                  launchUrl(
                    Uri.parse(url),
                    mode: LaunchMode.externalApplication,
                  ),
                );
                Navigator.pop(context);
              },
              child: Text(l10n.settingsExportOpen),
            ),
          ],
        ),
      );
    }, null);
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    AccountApi api,
  ) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.settingsDeleteTitle),
        content: Text(l10n.settingsDeleteBody),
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
    if (ok != true || !context.mounted) return;
    await _run(context, () async {
      await api.deleteAccount();
      if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      await ref.read(localDbProvider)?.clearAll();
      await ref.read(authServiceProvider)?.signOut();
    }, null);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final api = ref.watch(accountApiProvider);
    final policy = ref.watch(appConfigProvider).privacyPolicyUrl;
    if (api == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(l10n.settingsPrivacy, style: text.labelLarge),
        ),
        const HideContentSwitch(),
        if (ref.watch(memoryApiProvider) != null)
          ListTile(
            title: Text(l10n.memoryTitle, style: text.bodyMedium),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const MemoryScreen()),
            ),
          ),
        ListTile(
          title: Text(l10n.settingsExport, style: text.bodyMedium),
          onTap: () => _export(context, api),
        ),
        ListTile(
          title: Text(l10n.settingsClearChat, style: text.bodyMedium),
          onTap: () => _run(context, () async {
            await api.clearChat();
            ref.invalidate(chatControllerProvider);
          }, l10n.settingsClearChatDone),
        ),
        ListTile(
          title: Text(l10n.settingsDeletePhotos, style: text.bodyMedium),
          subtitle: Text(l10n.settingsDeletePhotosHint, style: text.bodySmall),
          onTap: () =>
              _run(context, api.deletePhotos, l10n.settingsDeletePhotosDone),
        ),
        if (policy.isNotEmpty)
          ListTile(
            title: Text(l10n.settingsPrivacyPolicy, style: text.bodyMedium),
            onTap: () => launchUrl(
              Uri.parse(policy),
              mode: LaunchMode.externalApplication,
            ),
          ),
        ListTile(
          title: Text(l10n.settingsDeleteAccount, style: text.bodyMedium),
          onTap: () => _delete(context, ref, api),
        ),
      ],
    );
  }
}

/// "Ukryj treść powiadomień" (spec 11), also in local mode.
class HideContentSwitch extends ConsumerWidget {
  const HideContentSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final db = ref.watch(localDbProvider);
    final userId = ref.watch(authUserProvider).value?.id;
    var hidden = false;
    try {
      final s = jsonDecode(ref.watch(profileProvider).value?.settings ?? '{}');
      hidden = s is Map && s[hideContentKey] == true;
    } on Object {
      hidden = false;
    }

    return SwitchListTile(
      title: Text(l10n.settingsHideContent, style: text.bodyMedium),
      subtitle: Text(l10n.settingsHideContentHint, style: text.bodySmall),
      value: hidden,
      onChanged: db == null || userId == null
          ? null
          : (on) => setProfileSetting(db, userId, hideContentKey, on),
    );
  }
}
