// Local mode on screen (92.1): no login, no AI consent, no account; the
// chat says it needs an AI and can save the text.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/on_device_db.dart';
import 'package:second_brain/features/chat/chat_screen.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/onboarding/auth_gate.dart';
import 'package:second_brain/features/onboarding/login_screen.dart';
import 'package:second_brain/features/onboarding/welcome_screen.dart';
import 'package:second_brain/features/settings/settings_screen.dart';

import '../../helpers/local_mode.dart';
import '../../helpers/pump_app.dart';

Future<OnDeviceDb> pumpLocalApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = memoryOnDeviceDb();
  await pumpThemed(tester, const AuthGate(), overrides: localOverrides(db));
  await settle(tester);
  return db;
}

Future<void> finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('first start: name, then the empty dashboard; no login, no '
      'consent, no talk', (tester) async {
    final db = await pumpLocalApp(tester);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.textContaining('bez AI'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Ola');
    await tester.tap(find.text('Dalej'));
    await settle(tester);
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.text('Na dziś'), findsOneWidget);
    expect(find.text('Bare minimum'), findsOneWidget);
    expect(find.text('Siłownia'), findsNothing, reason: 'no sample data');
    final profile = await db.select(db.profiles).getSingle();
    expect(profile.displayName, 'Ola');
    expect(profile.onboardedAt, isNotNull);
    await finish(tester);
  });

  testWidgets('chat: says it needs an AI, saves the text to the inbox', (
    tester,
  ) async {
    final db = await pumpLocalApp(tester);
    await tester.tap(find.text('Pomiń na razie'));
    await settle(tester);
    await tester.tap(find.text('Rozmowa'));
    await settle(tester);
    expect(find.byType(ChatScreen), findsOneWidget, reason: 'no consent asked');
    expect(find.textContaining('wymagają podłączenia AI'), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byType(ChatScreen),
        matching: find.byType(TextField),
      ),
      'oddać książkę',
    );
    await tester.tap(find.byTooltip('Wyślij'));
    await settle(tester);
    expect(find.textContaining('wymaga podłączenia AI'), findsOneWidget);
    expect(find.text('Spróbuj ponownie'), findsNothing);
    await tester.tap(find.text('Zapisz do Skrzynki'));
    await settle(tester);
    expect(find.text('Zapisane w Skrzynce'), findsOneWidget);
    final item = await db.select(db.items).getSingle();
    expect((item.kind, item.title), ('inbox', 'oddać książkę'));
    await finish(tester);
  });

  testWidgets('settings: no consent, account, sign-out or physics tuning', (
    tester,
  ) async {
    final db = memoryOnDeviceDb();
    await db.ensureUser();
    tester.view.physicalSize = const Size(390, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      const SettingsScreen(),
      overrides: localOverrides(db),
    );
    await settle(tester);
    expect(find.text('Motyw'), findsOneWidget);
    expect(find.text('Blokada biometrią'), findsOneWidget);
    for (final hidden in [
      'Zgoda na AI',
      'Wyloguj się',
      'Usuń konto',
      'Strojenie fizyki',
      'Usuń historię chatu',
    ]) {
      expect(find.text(hidden), findsNothing, reason: hidden);
    }
    await finish(tester);
  });
}
