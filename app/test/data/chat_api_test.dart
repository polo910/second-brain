import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/data/app_config.dart';
import 'package:second_brain/data/chat_api.dart';

Stream<List<int>> chunks(List<String> parts) =>
    Stream.fromIterable(parts.map(utf8.encode));

const config = AppConfig(
  supabaseUrl: 'https://x.supabase.co',
  publishableKey: 'sb_publishable_test',
);

void main() {
  test(
    'SSE parser: events split across chunks, unknown and broken skipped',
    () async {
      final events = await parseChatSse(
        chunks([
          'event: delta\ndata: {"text":"Cze',
          'ść"}\n\nevent: tool\ndata: {"name":"add_items","status":"started"}\n\n',
          'event: future_event\ndata: {}\n\n',
          'event: delta\ndata: not json\n\n',
          'event: confirm\ndata: {"token":"t1","question":"Schować kafelek „Siłownia”?"}\n\n',
          'event: changes\ndata: {"tables":["items","tiles"],"undo_ids":["a"]}\n\n',
          'event: done\ndata: {"message_id":"m1"}\n\n',
        ]),
      ).toList();
      expect(events, hasLength(5));
      expect((events[0] as ChatDelta).text, 'Cześć');
      expect((events[1] as ChatTool).status, 'started');
      expect(
        (events[2] as ChatConfirm).question,
        'Schować kafelek „Siłownia”?',
      );
      expect((events[3] as ChatChanges).tables, ['items', 'tiles']);
      expect((events[4] as ChatDone).messageId, 'm1');
    },
  );

  test('SSE parser: confirm without a token is skipped, not a crash', () async {
    final events = await parseChatSse(
      chunks([
        'event: confirm\ndata: {"question":"Usunąć?"}\n\n',
        'event: delta\ndata: {"text":[1]}\n\n',
        'event: done\ndata: {"message_id":"m1"}\n\n',
      ]),
    ).toList();
    expect(events, hasLength(1));
    expect((events.single as ChatDone).messageId, 'm1');
  });

  test('SSE parser: error codes from the server; without a code it is '
      'llm_unavailable, retry only when the server says so', () async {
    final events = await parseChatSse(
      chunks([
        'event: error\ndata: {"code":"rate_limited","retryable":true}\n\n',
        'event: error\ndata: {}\n\n',
        'event: error\ndata: {"code":"invalid_input","retryable":false}\n\n',
      ]),
    ).toList();
    expect(
      [for (final e in events.cast<ChatFailure>()) '${e.code}:${e.retryable}'],
      ['rate_limited:true', 'llm_unavailable:false', 'invalid_input:false'],
    );
  });

  test('request body follows spec 8.5', () {
    expect(
      const ChatRequest(clientMsgId: 'c', text: 'hej', tileId: 't').toJson(),
      {'client_msg_id': 'c', 'text': 'hej', 'mode': 'chat', 'tile_id': 't'},
    );
    expect(
      const ChatRequest(
        clientMsgId: 'c',
        confirmToken: 'k',
        confirmAccept: true,
      ).toJson(),
      {
        'client_msg_id': 'c',
        'mode': 'chat',
        'confirm': {'token': 'k', 'accept': true},
      },
    );
  });

  test(
    'HTTP client: JWT and key headers, SSE body, JSON errors, offline',
    () async {
      late http.BaseRequest seen;
      final ok = HttpChatApi(
        config,
        () => 'jwt',
        client: MockClient.streaming((req, body) async {
          seen = req;
          return http.StreamedResponse(
            chunks(['event: delta\ndata: {"text":"ok"}\n\n']),
            200,
          );
        }),
      );
      final events = await ok
          .send(const ChatRequest(clientMsgId: 'c', text: 'x'))
          .toList();
      expect((events.single as ChatDelta).text, 'ok');
      expect(seen.url.toString(), 'https://x.supabase.co/functions/v1/chat');
      expect(seen.headers['Authorization'], 'Bearer jwt');
      expect(seen.headers['apikey'], 'sb_publishable_test');

      final limited = HttpChatApi(
        config,
        () => 'jwt',
        client: MockClient(
          (_) async => http.Response(
            '{"error":{"code":"rate_limited","retryable":true}}',
            429,
          ),
        ),
      );
      final err =
          (await limited
                  .send(const ChatRequest(clientMsgId: 'c', text: 'x'))
                  .single)
              as ChatFailure;
      expect([err.code, err.retryable], ['rate_limited', true]);

      final offline = HttpChatApi(
        config,
        () => 'jwt',
        client: MockClient(
          (_) async => throw http.ClientException('no network'),
        ),
      );
      final off =
          (await offline
                  .send(const ChatRequest(clientMsgId: 'c', text: 'x'))
                  .single)
              as ChatFailure;
      expect(off.code, 'offline');
    },
  );

  test('HTTP errors without a JSON body: 401 → unauthorized (no retry), '
      '5xx → llm_unavailable (retry)', () async {
    Future<ChatFailure> failWith(int status, String body) async =>
        (await HttpChatApi(
              config,
              () => null,
              client: MockClient((_) async => http.Response(body, status)),
            ).send(const ChatRequest(clientMsgId: 'c', text: 'x')).single)
            as ChatFailure;

    final unauthorized = await failWith(401, 'Invalid JWT');
    expect(
      [unauthorized.code, unauthorized.retryable],
      ['unauthorized', false],
    );
    final down = await failWith(503, '<html>Bad gateway</html>');
    expect([down.code, down.retryable], ['llm_unavailable', true]);
    final odd = await failWith(400, '{"error":"nope"}');
    expect([odd.code, odd.retryable], ['llm_unavailable', false]);
  });

  test('a stream cut off halfway keeps what came and ends with offline '
      '(retry with the same client_msg_id, 8.5)', () async {
    final api = HttpChatApi(
      config,
      () => 'jwt',
      client: MockClient.streaming((req, body) async {
        Stream<List<int>> broken() async* {
          yield utf8.encode('event: delta\ndata: {"text":"Zapisuję"}\n\n');
          throw http.ClientException('connection reset');
        }

        return http.StreamedResponse(broken(), 200);
      }),
    );
    final events = await api
        .send(const ChatRequest(clientMsgId: 'c', text: 'x'))
        .toList();
    expect((events.first as ChatDelta).text, 'Zapisuję');
    final last = events.last as ChatFailure;
    expect([last.code, last.retryable], ['offline', true]);
  });
}
