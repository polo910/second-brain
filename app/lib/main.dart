import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'data/app_config.dart';
import 'data/prefs.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/onboarding/auth_gate.dart';
import 'features/settings/app_lock.dart';
import 'features/settings/motion.dart';
import 'l10n/app_localizations.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind the status and navigation bars; screens pad by the insets.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final config = AppConfig.fromEnvironment();
  assert(config.keyLooksPublishable, 'Only sb_publishable_ keys in the app');
  if (config.hasBackend) {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.publishableKey,
    );
  }
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } on Object {
    // Settings then keep their defaults.
  }
  runApp(
    ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs)],
      child: const SecondBrainApp(home: AuthGate()),
    ),
  );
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
      // Status/navigation bar icons follow the current theme (dark icons on
      // light themes), bars are transparent (edge to edge).
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemBarsStyle(AppColors.of(context)),
        // Above the navigator: the lock covers every screen and sheet.
        child: AppLockGate(
          child: ref.watch(reduceMotionSettingProvider)
              ? MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: true),
                  child: child!,
                )
              : child!,
        ),
      ),
      home: home,
    );
  }
}
