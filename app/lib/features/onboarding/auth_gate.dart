import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../../data/local_db.dart';
import '../../data/local_import.dart';
import '../../data/on_device_db.dart';
import '../../l10n/app_localizations.dart';
import '../dashboard/dashboard_screen.dart';
import 'local_import_screen.dart';
import 'login_screen.dart';
import 'welcome_screen.dart';

/// Clears the local database when it holds another account's data
/// (spec 12); the gate shows nothing of the account until it is done.
final localDataOwnerProvider = FutureProvider.family<void, String>((
  ref,
  userId,
) async {
  await ref.watch(localDbProvider)?.keepOnlyUser(userId);
});

/// Shows the login screen until there is a session. Without a configured
/// backend (no `.env`) the app opens the dashboard in demo mode, or in
/// local mode with the data of this phone (no login).
/// A new account first sees the welcome flow (10.6).
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final local = ref.watch(localModeProvider);
    if (ref.watch(authServiceProvider) == null && !local) {
      return const DashboardScreen();
    }
    final user = ref.watch(authUserProvider);
    return switch (user) {
      AsyncData(value: final u?)
          when ref.watch(localDbProvider) != null &&
              ref.watch(localDataOwnerProvider(u.id)).isLoading =>
        const Scaffold(body: SizedBox.shrink()),
      // Data of local mode is on this phone: ask once, before anything else.
      AsyncData(value: _?) when !ref.watch(localImportProvider).hasValue =>
        const Scaffold(body: SizedBox.shrink()),
      AsyncData(value: _?)
          when ref.watch(localImportProvider).value?.ask ?? false =>
        const LocalImportScreen(),
      AsyncData(value: final u?) =>
        ref.watch(needsOnboardingProvider)
            ? const WelcomeScreen()
            : DashboardScreen(key: ValueKey(u.id)),
      AsyncData() ||
      AsyncError() => local ? const _DataUnavailable() : const LoginScreen(),
      _ => const Scaffold(body: SizedBox.shrink()),
    };
  }
}

/// Local mode when the database on the phone cannot be opened: says so
/// instead of showing an empty app, and tries again on demand.
class _DataUnavailable extends ConsumerWidget {
  const _DataUnavailable();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.localDataUnavailable, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => ref.invalidate(onDeviceUserProvider),
                child: Text(l10n.memoryRetry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
