import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/features/chat/chat_screen.dart';

import '../helpers/app_fonts.dart';
import '../helpers/fake_chat_api.dart';
import '../helpers/pump_app.dart';

class _NoReports implements ReportApi {
  @override
  Future<void> report(String messageId, String reason) async {}
}

/// Spec 5.4 at 200% system text in the chat (Dziennik 25.2): the offline
/// buttons side by side, confirmation buttons and "Zgłoś" never overflow
/// and keep 48 pt touch targets.
void main() {
  setUpAll(loadAppFonts);

  Future<FakeChatApi> pumpChat200(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    final api = FakeChatApi();
    await pumpThemed(
      tester,
      const ChatScreen(),
      textScale: 2,
      overrides: [
        chatApiProvider.overrideWithValue(api),
        reportApiProvider.overrideWithValue(_NoReports()),
        localDbProvider.overrideWithValue(db),
        authUserProvider.overrideWithValue(const AsyncData(AuthUser(id: 'u1'))),
      ],
    );
    return api;
  }

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.tap(find.byTooltip('Wyślij'));
    await tester.pump();
  }

  Future<void> expectTargets(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    final handle = tester.ensureSemantics();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  }

  testWidgets('offline: retry and "Zapisz do Skrzynki" at 200%', (
    tester,
  ) async {
    final api = await pumpChat200(tester);
    await send(tester, 'kupić baterie do pilota i do wagi łazienkowej');
    await api.emit(tester, [const ChatFailure('offline', retryable: true)]);
    await tester.pump();
    expect(find.text('Spróbuj ponownie'), findsOneWidget);
    expect(find.text('Zapisz do Skrzynki'), findsOneWidget);
    await expectTargets(tester);
  });

  testWidgets(
    'AI not answering and no consent: inbox save at 200% (67.1–67.2)',
    (tester) async {
      final api = await pumpChat200(tester);
      await send(tester, 'pomysł: apka do podlewania roślin z przypomnieniem');
      await api.emit(tester, [
        const ChatFailure('llm_unavailable', retryable: true),
      ]);
      await tester.pump();
      expect(find.text('Asystent jest chwilowo niedostępny.'), findsOneWidget);
      expect(find.text('Spróbuj ponownie'), findsOneWidget);
      expect(find.text('Zapisz do Skrzynki'), findsOneWidget);
      await expectTargets(tester);

      await send(tester, 'kupić wodę');
      await api.emit(tester, [const ChatFailure('consent_required')]);
      await tester.pump();
      expect(find.text('Zapisz do Skrzynki'), findsNWidgets(2));
      await tester.tap(find.text('Zapisz do Skrzynki').last);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      expect(
        find.text('Zapisane w Skrzynce — posortuję później'),
        findsOneWidget,
      );
      await expectTargets(tester);
    },
  );

  testWidgets('confirmation buttons and "Zgłoś" at 200%', (tester) async {
    final api = await pumpChat200(tester);
    await send(tester, 'schowaj siłownię');
    await api.emit(tester, [
      const ChatConfirm('tok', 'Schować kafelek „Siłownia”?'),
      const ChatDelta('Pokazuję przyciski.'),
      const ChatDone('m1'),
    ]);
    await tester.pump();
    expect(find.text('Zgłoś'), findsOneWidget);
    await expectTargets(tester);
  });
}
