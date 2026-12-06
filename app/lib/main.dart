import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'data/app_config.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/settings/app_lock.dart';
import 'features/settings/motion.dart';
import 'features/onboarding/auth_gate.dart';
import 'l10n/app_localizations.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();
  assert(config.keyLooksPublishable, 'Only sb_publishable_ keys in the app');
  if (config.hasBackend) {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.publishableKey,
    );
  }
  runApp(const ProviderScope(child: SecondBrainApp(home: AuthGate())));
}

class SecondBrainApp extends ConsumerWidget {
  const SecondBrainApp({super.key, this.home = const DashboardScreen()});

  final Widget home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themes = themesFor(ref.watch(themeChoiceProvider));
    return MaterialApp(
      onGenerateTitle: (context) => 'Second Brain',
      theme: themes.theme,
      darkTheme: themes.darkTheme,
      themeMode: themes.mode,
      themeAnimationDuration: themeTransitionDuration,
      themeAnimationCurve: Curves.easeInOut,
      locale: const Locale('pl'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      // "Ogranicz ruch" in the app acts like the system switch everywhere,
      // also in widgets without access to providers (e.g. chart entry).
      builder: (context, child) => ref.watch(reduceMotionSettingProvider)
          ? MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            )
          : child!,
      home: AppLockGate(child: home),
    );
  }
}
