import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/data/account_api.dart';
import 'package:second_brain/data/app_config.dart';

const config = AppConfig(
  supabaseUrl: 'https://example.supabase.co',
  publishableKey: 'sb_publishable_test',
);

HttpAccountApi apiWith(MockClientHandler handler, {String? token = 'jwt'}) =>
    HttpAccountApi(
      config,
      'user-1',
      accessToken: () => token,
      client: MockClient(handler),
    );

void main() {
  test('calls the account function with the JWT and the action', () async {
    late http.Request sent;
    final api = apiWith((req) async {
      sent = req;
      return http.Response(
        jsonEncode({'url': 'https://signed/export.json'}),
        200,
      );
    });

    expect(await api.exportLink(), 'https://signed/export.json');
    expect(sent.method, 'POST');
    expect(
      sent.url.toString(),
      'https://example.supabase.co/functions/v1/account',
    );
    expect(sent.headers['Authorization'], 'Bearer jwt');
    expect(sent.headers['apikey'], 'sb_publishable_test');
    expect(jsonDecode(sent.body), {'action': 'export'});
  });

  test('deleteAccount sends the delete action; 204 is success (8.5)', () async {
    late Map<String, dynamic> body;
    final api = apiWith((req) async {
      body = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response('', 204);
    });
    await api.deleteAccount();
    expect(body, {'action': 'delete'});
  });

  test('an error status becomes AccountFailure', () async {
    for (final status in [300, 401, 500]) {
      final api = apiWith((_) async => http.Response('nope', status));
      await expectLater(api.deleteAccount(), throwsA(isA<AccountFailure>()));
      await expectLater(api.exportLink(), throwsA(isA<AccountFailure>()));
    }
  });

  test('no connection becomes AccountFailure', () async {
    final api = apiWith((_) async => throw http.ClientException('offline'));
    await expectLater(api.exportLink(), throwsA(isA<AccountFailure>()));
  });

  test('without a session the header has an empty token', () async {
    late http.Request sent;
    final api = apiWith((req) async {
      sent = req;
      return http.Response('{}', 200);
    }, token: null);
    await api.deleteAccount();
    expect(sent.headers['Authorization'], 'Bearer ');
  });
}
