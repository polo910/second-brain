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
  double textScale = 1,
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
        builder: textScale == 1
            ? null
            : (context, app) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(textScale)),
                child: app!,
              ),
        home: child,
      ),
    ),
  );
}

/// Tiles that nudge or breathe animate forever, so pumpAndSettle never
/// ends: pump a fixed time instead (default 600 ms).
Future<void> settle(WidgetTester tester, {int frames = 30}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}
