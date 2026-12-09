import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/data/app_config.dart';
import 'package:second_brain/data/quick_add_api.dart';

const config = AppConfig(
  supabaseUrl: 'https://proj.supabase.co',
  publishableKey: 'sb_publishable_x',
);

/// `quick_add` over HTTP (spec 8.5): the request, the answer, and every
/// failure ending as [QuickAddUnavailable] so the entry goes to the inbox.
void main() {
  test('posts the entry with the token and reads the answer', () async {
    late http.Request sent;
    final api = HttpQuickAddApi(
      config,
      () => 'jwt-1',
      client: MockClient((req) async {
        sent = req;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'saved': [
                {
                  'table': 'items',
                  'id': 'i1',
                  'title': 'żółty ser',
                  'tile_id': 't1',
                  'tile_title': 'Zakupy',
                },
              ],
              'undo_ids': ['i1', 't1'],
              'fallback': false,
            }),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final res = await api.add('id-1', 'żółty ser');
    expect(sent.method, 'POST');
    expect(
      sent.url.toString(),
      'https://proj.supabase.co/functions/v1/quick_add',
    );
    expect(sent.headers['Authorization'], 'Bearer jwt-1');
    expect(sent.headers['apikey'], 'sb_publishable_x');
    expect(jsonDecode(sent.body), {
      'client_msg_id': 'id-1',
      'text': 'żółty ser',
    });
    expect(res.fallback, isFalse);
    expect(res.undoIds, ['i1', 't1']);
    final s = res.saved.single;
    expect(
      [s.table, s.id, s.title, s.tileId, s.tileTitle],
      ['items', 'i1', 'żółty ser', 't1', 'Zakupy'],
    );
  });

  test('missing fields read as empty; fallback flag kept', () {
    final r = QuickResult.fromJson({
      'saved': [
        {'table': 'items', 'id': 'i9'},
      ],
      'fallback': true,
    });
    expect(r.saved.single.title, '');
    expect(r.saved.single.tileTitle, isNull);
    expect(r.undoIds, isEmpty);
    expect(r.fallback, isTrue);
    expect(QuickResult.fromJson({}).saved, isEmpty);
  });

  test('no session sends an empty bearer (server answers 401)', () async {
    late http.Request sent;
    final api = HttpQuickAddApi(
      config,
      () => null,
      client: MockClient((req) async {
        sent = req;
        return http.Response('{"error":{"code":"unauthorized"}}', 401);
      }),
    );
    await expectLater(api.add('id', 'x'), throwsA(isA<QuickAddUnavailable>()));
    expect(sent.headers['Authorization'], 'Bearer ');
  });

  for (final (name, handler) in <(String, MockClientHandler)>[
    ('server error', (_) async => http.Response('oops', 500)),
    ('rate limited', (_) async => http.Response('{}', 429)),
    ('not JSON', (_) async => http.Response('<html>', 200)),
    ('JSON of the wrong shape', (_) async => http.Response('[1, 2]', 200)),
    ('no network', (_) async => throw http.ClientException('offline')),
  ]) {
    test('$name → QuickAddUnavailable', () async {
      final api = HttpQuickAddApi(
        config,
        () => 't',
        client: MockClient(handler),
      );
      await expectLater(
        api.add('id', 'x'),
        throwsA(isA<QuickAddUnavailable>()),
      );
    });
  }

  test('no answer within 15 s → QuickAddUnavailable', () {
    fakeAsync((async) {
      final api = HttpQuickAddApi(
        config,
        () => 't',
        client: MockClient((_) => Completer<http.Response>().future),
      );
      Object? error;
      unawaited(
        api.add('id', 'x').catchError((Object e) {
          error = e;
          return const QuickResult(saved: [], undoIds: [], fallback: false);
        }),
      );
      async.elapse(const Duration(seconds: 14));
      expect(error, isNull);
      async.elapse(const Duration(seconds: 2));
      expect(error, isA<QuickAddUnavailable>());
    });
  });
}
