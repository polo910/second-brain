import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/features/chat/chat_screen.dart';
import 'package:second_brain/features/onboarding/ai_consent.dart';
import 'package:second_brain/features/onboarding/welcome_screen.dart';
import 'package:second_brain/theme/app_theme.dart';
import 'package:second_brain/theme/tokens.dart';

import '../../helpers/fake_chat_api.dart';
import '../../helpers/pump_app.dart';

void main() {
  test('welcome flow shows for a profile that is not onboarded yet', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    final c = ProviderContainer(
      overrides: [localDbProvider.overrideWithValue(db)],
    );
    addTearDown(c.dispose);
    final sub = c.listen(needsOnboardingProvider, (_, _) {});
    addTearDown(sub.close);

    await pumpEventQueue();
    expect(c.read(needsOnboardingProvider), isFalse, reason: 'no profile yet');

    await db.into(db.profiles).insert(ProfilesCompanion.insert(id: 'u1'));
    await pumpEventQueue();
    expect(c.read(needsOnboardingProvider), isTrue);

    c.read(onboardingDismissedProvider.notifier).dismiss();
    expect(c.read(needsOnboardingProvider), isFalse);

    final fresh = ProviderContainer(
      overrides: [localDbProvider.overrideWithValue(db)],
    );
    addTearDown(fresh.dispose);
    final sub2 = fresh.listen(needsOnboardingProvider, (_, _) {});
    addTearDown(sub2.close);
    await db
        .update(db.profiles)
        .write(
          ProfilesCompanion(onboardedAt: Value(DateTime.utc(2026, 11, 30))),
        );
    await pumpEventQueue();
    expect(
      fresh.read(needsOnboardingProvider),
      isFalse,
      reason: 'already onboarded',
    );
  });

  testWidgets('name and theme, skip for now', (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(tester, const WelcomeScreen());
    final c = ProviderScope.containerOf(
      tester.element(find.byType(WelcomeScreen)),
    );
    expect(find.text('Cześć! Jak masz na imię?'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Ciemny'));
    await tester.pump();
    expect(c.read(themeChoiceProvider), const FixedTheme(AppThemeId.dark));

    await tester.tap(find.text('Pomiń na razie'));
    await tester.pump();
    expect(c.read(onboardingDismissedProvider), isTrue);
  });

  testWidgets(
    '"Dalej" → onboarding talk: app asks first, replies go as onboarding',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = FakeChatApi();
      await pumpThemed(
        tester,
        const WelcomeScreen(),
        overrides: [chatApiProvider.overrideWithValue(api)],
      );
      final c = ProviderScope.containerOf(
        tester.element(find.byType(WelcomeScreen)),
      );
      await c.read(aiConsentProvider.notifier).give();

      await tester.enterText(find.byType(TextField), 'Ola');
      await tester.tap(find.text('Dalej'));
      await settle(tester);
      expect(find.byType(ChatScreen), findsOneWidget);
      expect(
        find.textContaining('O czym najczęściej zapominasz?'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), 'o kluczach');
      await tester.tap(find.byTooltip('Wyślij'));
      await tester.pump();
      expect(api.requests.single.mode, 'onboarding');
      expect(api.requests.single.toJson()['mode'], 'onboarding');
    },
  );

  testWidgets('a very long name with emoji at 200% text: limited to 40 '
      'characters without splitting an emoji, "Dalej" still reachable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(tester, const WelcomeScreen(), textScale: 2);
    expect(tester.takeException(), isNull);

    // The intro text takes most of the screen at 200%; scroll to the field.
    await tester.scrollUntilVisible(
      find.byType(TextField),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // 30 × "Ola👨‍👩‍👧" = 120 visible characters (a family emoji is one).
    await tester.enterText(find.byType(TextField), 'Ola👨‍👩‍👧' * 30);
    await tester.pump();
    final name = tester
        .widget<TextField>(find.byType(TextField))
        .controller!
        .text;
    expect(name.characters.length, 40);
    expect(name, 'Ola👨‍👩‍👧' * 10);
    expect(tester.takeException(), isNull);

    final next = find.text('Dalej');
    await tester.scrollUntilVisible(
      next,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(next.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
