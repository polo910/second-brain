import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/notifications/permission_explainer.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pl'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox();
          },
        ),
      ),
    );
    return ctx;
  }

  testWidgets('explains once, names the thing, remembered on the phone '
      '(spec 10.6)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final ctx = await pumpHost(tester);

    var done = false;
    unawaited(
      explainNotificationPermission(
        ctx,
        prefs,
        'Mycie włosów',
      ).then((_) => done = true),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Żeby przypomnieć Ci „Mycie włosów”, potrzebuję zgody na powiadomienia.',
      ),
      findsOneWidget,
    );
    expect(done, isFalse, reason: 'the system dialog waits for the button');
    await tester.tap(find.text('Dalej'));
    await tester.pumpAndSettle();
    expect(done, isTrue);
    expect(prefs.getBool(notificationsExplainedPrefKey), isTrue);

    await explainNotificationPermission(ctx, prefs, 'Pranie');
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing, reason: 'only once');
  });

  testWidgets('without storage nothing is shown (it would come back on every '
      'start)', (tester) async {
    final ctx = await pumpHost(tester);
    await explainNotificationPermission(ctx, null, 'Pranie');
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });
}
