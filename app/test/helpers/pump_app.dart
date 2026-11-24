import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/theme/app_theme.dart';
import 'package:second_brain/theme/tokens.dart';

/// Wraps [child] in a themed, localized MaterialApp.
Future<void> pumpThemed(
  WidgetTester tester,
  Widget child, {
  AppThemeId theme = AppThemeId.powder,
  List overrides = const [],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...overrides],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(themeTokens[theme]!),
        locale: const Locale('pl'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: child,
      ),
    ),
  );
}
