import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../dashboard/dashboard_screen.dart';
import 'login_screen.dart';
import 'welcome_screen.dart';

/// Shows the login screen until there is a session. Without a configured
/// backend (no `.env`) the app opens the dashboard in local demo mode.
/// A new account first sees the welcome flow (10.6).
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(authServiceProvider) == null) return const DashboardScreen();
    final user = ref.watch(authUserProvider);
    return switch (user) {
      AsyncData(value: final u?) =>
        ref.watch(needsOnboardingProvider)
            ? const WelcomeScreen()
            : DashboardScreen(key: ValueKey(u.id)),
      AsyncData() || AsyncError() => const LoginScreen(),
      _ => const Scaffold(body: SizedBox.shrink()),
    };
  }
}
