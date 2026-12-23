import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../../data/local_db.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../local_mode/local_settings.dart';
import '../onboarding/ai_consent.dart';
import '../onboarding/local_import_screen.dart';
import 'app_lock.dart';
import 'calendar_switch.dart';
import 'exact_alarms_switch.dart';
import 'motion.dart';
import 'physics_tuning.dart';
import 'privacy_section.dart';

String themeName(AppLocalizations l10n, AppThemeId id) => switch (id) {
  AppThemeId.powder => l10n.themePowder,
  AppThemeId.cool => l10n.themeCool,
  AppThemeId.warm => l10n.themeWarm,
  AppThemeId.cute => l10n.themeCute,
  AppThemeId.dark => l10n.themeDark,
};

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final choice = ref.watch(themeChoiceProvider);
    final themes = ref.read(themeChoiceProvider.notifier);
    final textTheme = Theme.of(context).textTheme;
    final choices = <(ThemeChoice, String)>[
      (const FollowSystem(), l10n.themeSystem),
      for (final id in AppThemeId.values) (FixedTheme(id), themeName(l10n, id)),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settingsTitle),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(l10n.settingsTheme, style: textTheme.labelLarge),
          ),
          RadioGroup<ThemeChoice>(
            groupValue: choice,
            onChanged: (c) {
              if (c != null) themes.select(c);
            },
            child: Column(
              children: [
                for (final (c, label) in choices)
                  RadioListTile<ThemeChoice>(
                    value: c,
                    title: Text(label, style: textTheme.bodyMedium),
                  ),
              ],
            ),
          ),
          const Divider(),
          SwitchListTile(
            title: Text(l10n.settingsReduceMotion, style: textTheme.bodyMedium),
            subtitle: Text(
              l10n.settingsReduceMotionHint,
              style: textTheme.bodySmall,
            ),
            value: ref.watch(reduceMotionSettingProvider),
            onChanged: ref.read(reduceMotionSettingProvider.notifier).set,
          ),
          SwitchListTile(
            title: Text(l10n.settingsHaptics, style: textTheme.bodyMedium),
            value: ref.watch(hapticsSettingProvider),
            onChanged: ref.read(hapticsSettingProvider.notifier).set,
          ),
          const ExactAlarmsSwitch(),
          // Hidden physics tuning, demo mode only (7.16).
          if (ref.watch(authServiceProvider) == null &&
              !ref.watch(localModeProvider))
            ListTile(
              title: Text(l10n.physicsTuningTitle, style: textTheme.bodyMedium),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PhysicsTuningScreen(),
                ),
              ),
            ),
          const AppLockSwitch(),
          const CalendarSwitch(),
          // Local mode has no AI to agree to.
          if (!ref.watch(localModeProvider)) ...[
            const Divider(),
            SwitchListTile(
              title: Text(l10n.settingsAiConsent, style: textTheme.bodyMedium),
              subtitle: Text(
                ref.watch(aiConsentProvider) != null
                    ? l10n.settingsAiConsentOn
                    : l10n.settingsAiConsentOff,
                style: textTheme.bodySmall,
              ),
              value: ref.watch(aiConsentProvider) != null,
              onChanged: (on) => on
                  ? ensureAiConsent(context, ref)
                  : ref.read(aiConsentProvider.notifier).withdraw(),
            ),
          ],
          const PrivacySection(),
          const LocalSettings(),
          const LocalImportTile(),
          if (ref.watch(authServiceProvider) case final auth?) ...[
            const Divider(),
            ListTile(
              title: Text(l10n.settingsSignOut, style: textTheme.bodyMedium),
              onTap: () async {
                Navigator.of(context).popUntil((r) => r.isFirst);
                // The local copy belongs to this account only.
                await ref.read(localDbProvider)?.clearAll();
                await auth.signOut();
              },
            ),
          ],
        ],
      ),
    );
  }
}
