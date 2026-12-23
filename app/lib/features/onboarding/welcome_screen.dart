import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../../data/local_db.dart';
import '../../data/sync.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../../theme/radii.dart';
import '../../theme/tokens.dart';
import '../chat/chat_screen.dart';
import '../settings/settings_screen.dart' show themeName;
import 'ai_consent.dart';

/// The signed-in user's profile row (null until the first sync).
final profileProvider = StreamProvider<Profile?>((ref) {
  final db = ref.watch(localDbProvider);
  return db == null ? Stream.value(null) : db.watchProfile();
});

/// "Pomiń na razie" for this app session; the onboarding comes back on
/// the next start until something is saved (10.6).
class OnboardingDismissed extends Notifier<bool> {
  @override
  bool build() => false;

  void dismiss() => state = true;
}

final onboardingDismissedProvider = NotifierProvider<OnboardingDismissed, bool>(
  OnboardingDismissed.new,
);

/// True when the first-run flow should show instead of the dashboard.
final needsOnboardingProvider = Provider<bool>((ref) {
  final profile = ref.watch(profileProvider).value;
  return profile != null &&
      profile.onboardedAt == null &&
      !ref.watch(onboardingDismissedProvider);
});

/// First run, step 1 (10.6): name and theme. Then consent (step 2) and
/// the onboarding talk (step 3). Time zone and language come from the
/// device; the wake-up time from the talk.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    final name = _name.text.trim();
    final db = ref.read(localDbProvider);
    final userId = ref.read(authUserProvider).value?.id;
    if (name.isNotEmpty && db != null && userId != null) {
      await db.patchRow('profiles', userId, {'display_name': name});
      unawaited(ref.read(syncServiceProvider)?.syncNow());
    }
    if (ref.read(localModeProvider)) return _finishLocal();
    if (!mounted || !await ensureAiConsent(context, ref) || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ChatScreen(mode: 'onboarding'),
      ),
    );
    // Back from the talk: the dashboard, also when nothing was saved yet.
    ref.read(onboardingDismissedProvider.notifier).dismiss();
  }

  /// Local mode has no talk with the AI: the welcome is done.
  Future<void> _finishLocal() async {
    final userId = ref.read(authUserProvider).value?.id;
    if (userId == null) return;
    await ref.read(localDbProvider)?.patchRow('profiles', userId, {
      'onboarded_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final local = ref.watch(localModeProvider);
    final choice = ref.watch(themeChoiceProvider);
    return Scaffold(
      backgroundColor: tokens.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 24),
            Text(l10n.welcomeTitle, style: text.headlineSmall),
            const SizedBox(height: 8),
            Text(
              l10n.welcomeBody,
              style: text.bodyMedium!.copyWith(color: tokens.textMuted),
            ),
            if (local) ...[
              const SizedBox(height: 8),
              Text(
                l10n.welcomeLocal,
                style: text.bodyMedium!.copyWith(color: tokens.textMuted),
              ),
            ],
            const SizedBox(height: 24),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              maxLength: 40,
              decoration: InputDecoration(
                hintText: l10n.welcomeNameHint,
                counterText: '',
                filled: true,
                fillColor: tokens.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.field),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(l10n.settingsTheme, style: text.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final id in AppThemeId.values)
                  ChoiceChip(
                    label: Text(themeName(l10n, id)),
                    selected: choice == FixedTheme(id),
                    onSelected: (_) => ref
                        .read(themeChoiceProvider.notifier)
                        .select(FixedTheme(id)),
                  ),
              ],
            ),
            const SizedBox(height: 32),
            FilledButton(onPressed: _next, child: Text(l10n.welcomeNext)),
            const SizedBox(height: 8),
            TextButton(
              onPressed: local
                  ? _finishLocal
                  : ref.read(onboardingDismissedProvider.notifier).dismiss,
              child: Text(l10n.welcomeSkip),
            ),
          ],
        ),
      ),
    );
  }
}
