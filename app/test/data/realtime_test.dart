import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/realtime.dart';

class FakeFeed implements ChangeFeed {
  final controller = StreamController<String>.broadcast(sync: true);
  String? subscribedFor;

  @override
  Stream<String> changes(String userId) {
    subscribedFor = userId;
    return controller.stream;
  }
}

void main() {
  test('server changes trigger one debounced pull', () {
    fakeAsync((async) {
      final feed = FakeFeed();
      var pulls = 0;
      final rt = RealtimeSync(feed: feed, pull: () async => pulls++)
        ..start('u1');
      expect(feed.subscribedFor, 'u1');

      feed.controller.add('items');
      feed.controller.add('tiles');
      async.elapse(const Duration(milliseconds: 200));
      feed.controller.add('items');
      expect(pulls, 0);
      async.elapse(const Duration(milliseconds: 400));
      expect(pulls, 1, reason: 'a burst becomes one pull');

      feed.controller.add('routines');
      async.elapse(const Duration(milliseconds: 400));
      expect(pulls, 2);
      rt.stop();
    });
  });

  test('stop cancels the subscription and pending pull', () {
    fakeAsync((async) {
      final feed = FakeFeed();
      var pulls = 0;
      final rt = RealtimeSync(feed: feed, pull: () async => pulls++)
        ..start('u1');
      feed.controller.add('items');
      rt.stop();
      async.elapse(const Duration(seconds: 1));
      feed.controller.add('items');
      async.elapse(const Duration(seconds: 1));
      expect(pulls, 0);
      expect(feed.controller.hasListener, isFalse);
    });
  });
}
