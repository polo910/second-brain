import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/features/chat/chat_controller.dart';
import 'package:second_brain/features/chat/chat_screen.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/fake_chat_api.dart';
import '../../helpers/pump_app.dart';

class _NoReports implements ReportApi {
  @override
  Future<void> report(String messageId, String reason) async {}
}

/// 41.4: blank messages are not sent; very long ones (emoji, no spaces)
/// fit the server limit and never overflow the screen.
void main() {
  setUpAll(loadAppFonts);

  Future<FakeChatApi> pumpChat(WidgetTester tester, double scale) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    final api = FakeChatApi();
    await pumpThemed(
      tester,
      const ChatScreen(),
      textScale: scale,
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

  testWidgets('spaces and new lines only: nothing is sent', (tester) async {
    final api = await pumpChat(tester, 1);
    await send(tester, '   \n\t  \n ');
    expect(api.requests, isEmpty);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('5000 characters with emoji, no spaces, at ${scale * 100}%', (
      tester,
    ) async {
      final api = await pumpChat(tester, scale);
      final long = List.filled(1250, 'ab😀👨‍👩‍👧').join();
      await send(tester, long);
      expect(api.requests, hasLength(1));
      final sent = api.requests.single.text!;
      // The server counts UTF-16 code units (chat.ts textMax 2000).
      expect(sent.length, lessThanOrEqualTo(chatTextMax));
      expect(sent, isNotEmpty);
      // Never cut inside an emoji.
      expect(long.startsWith(sent), isTrue);
      expect(sent.endsWith('‍'), isFalse);
      expect(
        RegExp(r'[\uD800-\uDBFF]$').hasMatch(sent),
        isFalse,
        reason: 'no lone high surrogate at the end',
      );
      await api.emit(tester, [ChatDelta(long), const ChatDone('m1')]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The history scrolls to the end without errors.
      await tester.drag(find.byType(ListView).first, const Offset(0, -20000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  test('fitChatText keeps short text and cuts long text at a character', () {
    expect(fitChatText('cześć'), 'cześć');
    final flags = List.filled(800, '🇵🇱').join(); // 4 code units each
    final cut = fitChatText(flags);
    expect(cut.length, lessThanOrEqualTo(chatTextMax));
    expect(cut.length % 4, 0);
  });
}
