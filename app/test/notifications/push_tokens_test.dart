import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/notifications/push_tokens.dart';

class FakeSource implements PushTokenSource {
  FakeSource(this.token);
  String? token;
  var broken = false;
  // ignore: close_sinks, the fake lives as long as the test.
  final refresh = StreamController<String>();

  @override
  Future<String?> currentToken() async {
    if (broken) throw Exception('no Play services');
    return token;
  }

  @override
  Stream<String> get tokenRefresh => refresh.stream;
}

class FakeStore implements PushTokenStore {
  final saved = <(String, String)>[];
  var fail = false;

  @override
  Future<void> save(String token, String platform) async {
    if (fail) throw Exception('offline');
    saved.add((token, platform));
  }
}

void main() {
  test('no token now (FCM unavailable): rotations still register', () async {
    final source = FakeSource(null)..broken = true;
    final store = FakeStore();
    final sub = await PushTokenRegistrar(
      source,
      store,
      platform: 'android',
    ).start();
    addTearDown(sub.cancel);
    source.refresh.add('t2');
    await Future<void>.delayed(Duration.zero);
    expect(store.saved, [('t2', 'android')]);
  });

  test('saves the token on start and after every rotation', () async {
    final source = FakeSource('t1');
    final store = FakeStore();
    final sub = await PushTokenRegistrar(
      source,
      store,
      platform: 'android',
    ).start();
    addTearDown(sub.cancel);
    source.refresh.add('t1'); // same token: nothing new
    source.refresh.add('t2');
    await pumpEventQueue();
    expect(store.saved, [('t1', 'android'), ('t2', 'android')]);
  });

  test('no token (Firebase not configured) saves nothing', () async {
    final store = FakeStore();
    final sub = await PushTokenRegistrar(NoPushTokenSource(), store).start();
    addTearDown(sub.cancel);
    expect(store.saved, isEmpty);
  });

  test('a failed save is retried with the next token event', () async {
    final source = FakeSource('t1');
    final store = FakeStore()..fail = true;
    final sub = await PushTokenRegistrar(
      source,
      store,
      platform: 'ios',
    ).start();
    addTearDown(sub.cancel);
    expect(store.saved, isEmpty);
    store.fail = false;
    source.refresh.add('t1');
    await pumpEventQueue();
    expect(store.saved, [('t1', 'ios')]);
  });
}
