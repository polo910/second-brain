import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../../data/local_db.dart';
import '../../data/sync.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';

/// Version of the consent text; a new version asks again.
const aiConsentVersion = '2026-11-v1';

/// AI provider named on the consent screen (spec 12).
const aiProviderName = 'Anthropic (Claude)';

/// When the user agreed to send data to the AI provider; null = no
/// consent. Signed in it follows `profiles.ai_consent_at`; the backend
/// checks the same field and answers `consent_required` without it.
class AiConsent extends Notifier<DateTime?> {
  @override
  DateTime? build() {
    final db = ref.watch(localDbProvider);
    if (db == null) return null;
    final sub = db.watchProfile().listen((p) {
      state = p?.aiConsentVersion == aiConsentVersion ? p?.aiConsentAt : null;
    });
    ref.onDispose(sub.cancel);
    return null;
  }

  Future<void> give() => _save(DateTime.now().toUtc());

  Future<void> withdraw() => _save(null);

  Future<void> _save(DateTime? at) async {
    state = at;
    final db = ref.read(localDbProvider);
    final userId = ref.read(authUserProvider).value?.id;
    if (db == null || userId == null) return;
    await db.patchRow('profiles', userId, {
      'ai_consent_at': at?.toIso8601String(),
      'ai_consent_version': at == null ? null : aiConsentVersion,
    });
    unawaited(ref.read(syncServiceProvider)?.syncNow());
  }
}

final aiConsentProvider = NotifierProvider<AiConsent, DateTime?>(AiConsent.new);

/// Returns true when consent exists or the user gives it now.
Future<bool> ensureAiConsent(BuildContext context, WidgetRef ref) async {
  if (ref.read(aiConsentProvider) != null) return true;
  final accepted = await Navigator.of(context)
      .push<bool>(MaterialPageRoute(builder: (_) => const AiConsentScreen()));
  return accepted ?? false;
}

/// Consent screen in plain language (spec 12): what goes to the AI, to
/// whom and why; the checkbox starts unchecked.
class AiConsentScreen extends ConsumerStatefulWidget {
  const AiConsentScreen({super.key});

  @override
  ConsumerState<AiConsentScreen> createState() => _AiConsentScreenState();
}

class _AiConsentScreenState extends ConsumerState<AiConsentScreen> {
  bool _checked = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    Widget section(String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.labelLarge),
          const SizedBox(height: 4),
          Text(body, style: text.bodyMedium),
        ],
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          children: [
            Text(l10n.consentTitle, style: text.headlineSmall),
            const SizedBox(height: 12),
            Text(l10n.consentIntro, style: text.bodyMedium),
            const SizedBox(height: 20),
            section(l10n.consentWhatTitle, l10n.consentWhat),
            section(l10n.consentWhoTitle, l10n.consentWho(aiProviderName)),
            section(l10n.consentWhyTitle, l10n.consentWhy),
            Text(
              l10n.consentHealth,
              style: text.bodyMedium!.copyWith(color: tokens.textMuted),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.consentWithdraw,
              style: text.bodyMedium!.copyWith(color: tokens.textMuted),
            ),
            const SizedBox(height: 16),
            CheckboxListTile(
              key: const Key('consent-checkbox'),
              value: _checked,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(l10n.consentCheckbox, style: text.bodyMedium),
              onChanged: (v) => setState(() => _checked = v ?? false),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _checked
                  ? () async {
                      final nav = Navigator.of(context);
                      await ref.read(aiConsentProvider.notifier).give();
                      nav.pop(true);
                    }
                  : null,
              child: Text(l10n.consentAccept),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.consentLater),
            ),
          ],
        ),
      ),
    );
  }
}
