import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/features/chat/chat_screen.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart'
    show openFromPush;
import 'package:second_brain/features/onboarding/ai_consent.dart';

import '../../helpers/fake_chat_api.dart';
import '../../helpers/pump_app.dart';

class FakeDigestSource implements DigestSource {
  FakeDigestSource(this.text);
  final String? text;
  int calls = 0;

  @override
  Future<String?> latest() async {
    calls++;
    return text;
  }
}

const summary = 'Dziś zostało pranie. Przenieść je na jutro?';

void main() {
  // Spec 2 C: a tap on the evening summary opens the chat with it.
  testWidgets('push with type digest opens the chat with the summary first', (
    tester,
  ) async {
    final digests = FakeDigestSource(summary);
    late WidgetRef ref;
    await pumpThemed(
      tester,
      Consumer(
        builder: (context, r, _) {
          ref = r;
          return const Scaffold(body: SizedBox.expand());
        },
      ),
      overrides: [
        digestSourceProvider.overrideWithValue(digests),
        chatApiProvider.overrideWithValue(FakeChatApi()),
      ],
    );
    await ref.read(aiConsentProvider.notifier).give();
    final context = tester.element(find.byType(Scaffold));

    // Other pushes (events) just open the app.
    await openFromPush(context, ref, {'type': 'event'});
    await tester.pumpAndSettle();
    expect(find.byType(ChatScreen), findsNothing);

    unawaited(openFromPush(context, ref, {'type': 'digest'}));
    await tester.pumpAndSettle();
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(find.text(summary), findsOneWidget);
    expect(digests.calls, 1);
  });

  testWidgets('a normal chat does not fetch the summary', (tester) async {
    final digests = FakeDigestSource(null);
    await pumpThemed(
      tester,
      const ChatScreen(),
      overrides: [
        digestSourceProvider.overrideWithValue(digests),
        chatApiProvider.overrideWithValue(FakeChatApi()),
      ],
    );
    await tester.pumpAndSettle();
    expect(digests.calls, 0);
  });

  testWidgets('no summary yet: the chat opens empty', (tester) async {
    final digests = FakeDigestSource(null);
    await pumpThemed(
      tester,
      const ChatScreen(fromDigest: true),
      overrides: [
        digestSourceProvider.overrideWithValue(digests),
        chatApiProvider.overrideWithValue(FakeChatApi()),
      ],
    );
    await tester.pumpAndSettle();
    expect(digests.calls, 1);
    expect(
      find.text('Powiedz, co chcesz zapamiętać, a ja to zapiszę i przypomnę.'),
      findsOneWidget,
    );
  });
}
