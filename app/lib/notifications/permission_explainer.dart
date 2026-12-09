import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';

/// Shared-preferences key: the explanation was shown on this phone.
const notificationsExplainedPrefKey = 'notifications_explained';

/// Before the system dialog, says why the app wants notifications, naming
/// the first thing to remind about (spec 10.6). Shown once per phone: the
/// choice is remembered in [prefs]; without storage it is not shown, so it
/// cannot come back on every start.
Future<void> explainNotificationPermission(
  BuildContext context,
  SharedPreferences? prefs,
  String title,
) async {
  if (prefs == null ||
      (prefs.getBool(notificationsExplainedPrefKey) ?? false)) {
    return;
  }
  await prefs.setBool(notificationsExplainedPrefKey, true);
  if (!context.mounted) return;
  final l10n = AppLocalizations.of(context);
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(l10n.notifPermissionWhy(title)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.notifPermissionContinue),
        ),
      ],
    ),
  );
}
