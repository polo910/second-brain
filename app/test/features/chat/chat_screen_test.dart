import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/features/chat/chat_screen.dart';

import '../../helpers/fake_chat_api.dart';
import '../../helpers/pump_app.dart';

class FakeReportApi implements ReportApi {
  final reports = <(String, String)>[];

  @override
  Future<void> report(String messageId, String reason) async =>
      reports.add((messageId, reason));
}

final reportApi = FakeReportApi();

Future<FakeChatApi> pumpChat(WidgetTester tester) async {
  final api = FakeChatApi();
  await pumpThemed(
    tester,
    const ChatScreen(),
    overrides: [
      chatApiProvider.overrideWithValue(api),
      reportApiProvider.overrideWithValue(reportApi),
    ],
  );
  return api;
}

Future<void> type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.tap(find.byTooltip('Wyślij'));
  await tester.pump();
}

void main() {
  testWidgets('labelled as AI; empty state', (tester) async {
    await pumpChat(tester);
    expect(find.text('Asystent AI'), findsOneWidget);
    expect(find.textContaining('zapiszę i przypomnę'), findsOneWidget);
  });

  testWidgets('streams the answer and shows "Zapisuję…" while tools run', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'kup mleko');
    expect(find.text('kup mleko'), findsOneWidget);
    expect(api.requests.single.text, 'kup mleko');
    expect(find.byType(TextField), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );

    await api.emit(tester, [
      const ChatTool('add_items', 'started'),
    ], close: false);
    expect(find.text('Zapisuję…'), findsOneWidget);
    // Send is disabled while the answer is coming.
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).onPressed,
      isNull,
    );

    await api.emit(tester, [
      const ChatTool('add_items', 'done'),
      const ChatDelta('Dodane '),
      const ChatDelta('do Zakupów.'),
      const ChatChanges(['items'], ['i1']),
      const ChatDone('m1'),
    ]);
    expect(find.text('Zapisuję…'), findsNothing);
    expect(find.text('Dodane do Zakupów.'), findsOneWidget);
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('confirmation buttons send the decision once', (tester) async {
    final api = await pumpChat(tester);
    await type(tester, 'schowaj siłownię');
    await api.emit(tester, [
      const ChatConfirm('tok', 'Schować kafelek „Siłownia”?'),
      const ChatDelta('Pokazuję przyciski.'),
      const ChatDone('m1'),
    ]);
    expect(find.widgetWithText(FilledButton, 'Schowaj'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Zostaw'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Schowaj'));
    await tester.pump();
    final r = api.requests.last;
    expect([r.confirmToken, r.confirmAccept, r.text], ['tok', true, null]);
    expect(find.widgetWithText(FilledButton, 'Schowaj'), findsNothing);
    expect(find.text('Schowaj'), findsOneWidget); // the user's bubble

    await api.emit(tester, [const ChatDelta('Gotowe.'), const ChatDone('m2')]);
    expect(find.text('Gotowe.'), findsOneWidget);
  });

  testWidgets('offline: hint and retry with the same client_msg_id', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'hej');
    await api.emit(tester, [const ChatFailure('offline', retryable: true)]);
    expect(
      find.text('Brak połączenia — wrzuć to przez pulpit, posortuję później'),
      findsWidgets,
    );
    await tester.tap(find.text('Spróbuj ponownie'));
    await tester.pump();
    expect(api.requests, hasLength(2));
    expect(api.requests[1].clientMsgId, api.requests[0].clientMsgId);

    await api.emit(tester, [const ChatDelta('Jestem.'), const ChatDone('m')]);
    expect(find.text('Jestem.'), findsOneWidget);
    expect(find.text('Spróbuj ponownie'), findsNothing);
  });

  testWidgets('server errors in plain words; no retry without consent', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'a');
    await api.emit(tester, [
      const ChatFailure('rate_limited', retryable: true),
    ]);
    expect(
      find.text('Za dużo wiadomości naraz. Spróbuj za chwilę.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Spróbuj ponownie'));
    await tester.pump();
    await api.emit(tester, [const ChatFailure('consent_required')]);
    expect(find.textContaining('Bez zgody na AI'), findsOneWidget);
    expect(find.text('Spróbuj ponownie'), findsNothing);
  });

  testWidgets('"Zgłoś" under a finished answer sends the reason once', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'hej');
    await api.emit(tester, [const ChatDelta('Cześć.'), const ChatDone('m1')]);
    await tester.tap(find.text('Zgłoś'));
    await tester.pumpAndSettle();
    expect(find.text('Co jest nie tak z odpowiedzią?'), findsOneWidget);
    await tester.tap(find.text('Niewłaściwa'));
    await tester.pumpAndSettle();
    expect(reportApi.reports, [('m1', 'inappropriate')]);
    expect(find.text('Dziękuję, zgłoszone'), findsOneWidget);
    expect(find.text('Zgłoś'), findsNothing);
  });

  testWidgets('no "Zgłoś" while streaming or for failed answers', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'hej');
    await api.emit(tester, [const ChatDelta('Pisz')], close: false);
    expect(find.text('Zgłoś'), findsNothing);
    await api.emit(tester, [const ChatFailure('llm_unavailable')]);
    expect(find.text('Zgłoś'), findsNothing);
  });
}
