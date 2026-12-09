import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/features/chat/chat_screen.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/onboarding/ai_consent.dart';
import 'package:second_brain/features/settings/settings_screen.dart';

import '../../helpers/pump_app.dart';

/// Tall phone so the whole consent text and checkbox are built.
void tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

ProviderContainer containerOf(WidgetTester tester, Type type) =>
    ProviderScope.containerOf(tester.element(find.byType(type)));

void main() {
  consentAt200Tests();
  testWidgets('consent screen explains what, to whom and why; unchecked', (
    tester,
  ) async {
    tall(tester);
    await pumpThemed(tester, const AiConsentScreen());
    expect(find.text('Co wysyłamy'), findsOneWidget);
    expect(find.text('Do kogo'), findsOneWidget);
    expect(find.text('Po co'), findsOneWidget);
    expect(find.textContaining(aiProviderName), findsOneWidget);
    expect(find.textContaining('zdrowiu'), findsWidgets);

    final checkbox = tester.widget<CheckboxListTile>(
      find.byKey(const Key('consent-checkbox')),
    );
    expect(checkbox.value, isFalse, reason: 'not pre-checked (spec 12)');
    final accept = find.widgetWithText(FilledButton, 'Dalej');
    expect(tester.widget<FilledButton>(accept).onPressed, isNull);

    await tester.tap(find.byKey(const Key('consent-checkbox')));
    await tester.pump();
    expect(tester.widget<FilledButton>(accept).onPressed, isNotNull);
  });

  testWidgets('"Rozmowa" asks for consent first; accepting stores it', (
    tester,
  ) async {
    tall(tester);
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
      ],
    );
    await tester.tap(find.text('Rozmowa'));
    await settle(tester);
    expect(find.byType(AiConsentScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('consent-checkbox')));
    await tester.pump();
    await tester.tap(find.text('Dalej'));
    await settle(tester);
    expect(find.byType(AiConsentScreen), findsNothing);
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(containerOf(tester, ChatScreen).read(aiConsentProvider), isNotNull);

    // With consent, the button opens the chat straight away.
    Navigator.of(tester.element(find.byType(ChatScreen))).pop();
    await settle(tester);
    await tester.tap(find.text('Rozmowa'));
    await settle(tester);
    expect(find.byType(AiConsentScreen), findsNothing);
    expect(find.byType(ChatScreen), findsOneWidget);
  });

  testWidgets('"Nie teraz" leaves without consent', (tester) async {
    tall(tester);
    await pumpThemed(tester, const SettingsScreen());
    await tester.tap(find.text('Zgoda na AI'));
    await settle(tester);
    await tester.tap(find.text('Nie teraz'));
    await settle(tester);
    expect(containerOf(tester, SettingsScreen).read(aiConsentProvider), isNull);
    expect(find.text('Bez zgody rozmowa z AI nie działa'), findsOneWidget);
  });

  test(
    'signed in: consent is saved to the profile and can be withdrawn',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = LocalDb(NativeDatabase.memory());
      addTearDown(db.close);
      await db.into(db.profiles).insert(ProfilesCompanion.insert(id: 'u1'));
      final container = ProviderContainer(
        overrides: [
          localDbProvider.overrideWithValue(db),
          authUserProvider.overrideWithValue(
            const AsyncData(AuthUser(id: 'u1')),
          ),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(aiConsentProvider, (_, _) {});
      addTearDown(sub.close);

      await container.read(aiConsentProvider.notifier).give();
      await pumpEventQueue();
      final profile = await db.select(db.profiles).getSingle();
      expect(profile.aiConsentAt, isNotNull);
      expect(profile.aiConsentVersion, aiConsentVersion);
      expect(container.read(aiConsentProvider), isNotNull);
      final outbox = await db.pendingOutbox();
      expect(outbox.single.target, 'profiles');

      await container.read(aiConsentProvider.notifier).withdraw();
      await pumpEventQueue();
      expect((await db.select(db.profiles).getSingle()).aiConsentAt, isNull);
      expect(container.read(aiConsentProvider), isNull);
    },
  );

  test('an older consent version counts as no consent', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.profiles)
        .insert(
          ProfilesCompanion.insert(
            id: 'u1',
            aiConsentAt: Value(DateTime.utc(2026, 1, 1)),
            aiConsentVersion: const Value('old'),
          ),
        );
    final container = ProviderContainer(
      overrides: [localDbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final sub = container.listen(aiConsentProvider, (_, _) {});
    addTearDown(sub.close);
    await pumpEventQueue();
    expect(container.read(aiConsentProvider), isNull);
  });
}

/// Robustness (stage 73): the consent screen at 200% system text on a small
/// phone — the whole text scrolls, the checkbox and "Dalej" are reachable.
void consentAt200Tests() {
  testWidgets('consent at 200% on a small phone: no overflow, all reachable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(tester, const AiConsentScreen(), textScale: 2);
    expect(tester.takeException(), isNull);
    final checkbox = find.byKey(const Key('consent-checkbox'));
    await tester.scrollUntilVisible(checkbox, 200);
    await tester.ensureVisible(checkbox);
    await tester.pump();
    await tester.tap(checkbox);
    await tester.pump();
    final accept = find.widgetWithText(FilledButton, 'Dalej');
    await tester.scrollUntilVisible(accept, 200);
    await tester.ensureVisible(accept);
    await tester.pump();
    expect(tester.widget<FilledButton>(accept).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
    final handle = tester.ensureSemantics();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });
}
