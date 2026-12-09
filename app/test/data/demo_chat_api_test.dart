import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:second_brain/data/app_config.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/l10n/app_localizations.dart';

void main() {
  test('demo answer comes word by word and ends with done', () async {
    final events = await DemoChatApi('Ala ma kota')
        .send(const ChatRequest(clientMsgId: 'm1', text: 'hej'))
        .toList();

    expect(
      events.whereType<ChatDelta>().map((e) => e.text).join(),
      'Ala ma kota ',
    );
    expect(events.whereType<ChatDelta>(), hasLength(3));
    expect(events.last, isA<ChatDone>());
    expect((events.last as ChatDone).messageId, 'demo');
    expect(events.whereType<ChatFailure>(), isEmpty);
  });

  test(
    'without a backend the chat runs in demo mode with the l10n reply',
    () async {
      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(supabaseUrl: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(container.dispose);

      final api = container.read(chatApiProvider);
      expect(api, isA<DemoChatApi>());
      expect(
        (api as DemoChatApi).reply,
        lookupAppLocalizations(const Locale('pl')).chatDemoReply,
      );
    },
  );

  test('with a backend the chat calls the server', () {
    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(
            supabaseUrl: 'https://x.supabase.co',
            publishableKey: 'sb_publishable_test',
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    expect(container.read(chatApiProvider), isA<HttpChatApi>());
  });
}
