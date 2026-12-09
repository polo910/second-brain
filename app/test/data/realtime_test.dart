import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/realtime.dart';
import 'package:second_brain/data/sync.dart';

import 'sync_test.dart' show FakeRemote;

class FakeFeed implements ChangeFeed {
  // ignore: close_sinks, the fake lives as long as the test.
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

  test('broadcast messages name the changed synced table', () {
    expect(userTopic('abc'), 'user:abc');
    // As realtime_client hands a message from realtime.broadcast_changes.
    expect(
      changedTable({
        'type': 'broadcast',
        'event': 'UPDATE',
        'payload': {
          'operation': 'UPDATE',
          'table': 'items',
          'schema': 'public',
          'record': {'id': '1', 'title': 'pranie'},
          'old_record': {'id': '1', 'title': 'zadanie'},
        },
      }),
      'items',
    );
    expect(changedTable({'table': 'routine_logs'}), 'routine_logs');
    expect(
      changedTable({
        'event': 'INSERT',
        'payload': {'table': 'messages'},
      }),
      isNull,
    );
    expect(changedTable({'event': 'INSERT', 'payload': 'x'}), isNull);
  });

  test('not a synced table, or no table: ignored', () {
    expect(changedTable({'table': 'messages'}), isNull);
    expect(
      changedTable({
        'payload': {'table': 'ai_usage'},
      }),
      isNull,
    );
    expect(changedTable({'payload': 'text'}), isNull);
    expect(changedTable({}), isNull);
    expect(changedTable({'table': 42}), isNull);
  });

  test('starting again replaces the old subscription', () {
    fakeAsync((async) {
      final feed = FakeFeed();
      var pulls = 0;
      final rt = RealtimeSync(feed: feed, pull: () async => pulls++)
        ..start('u1')
        ..start('u2');
      expect(feed.subscribedFor, 'u2');
      feed.controller.add('items');
      async.elapse(const Duration(seconds: 1));
      expect(pulls, 1, reason: 'one listener, one pull');
      rt.stop();
    });
  });

  group('realtimeSyncProvider', () {
    test('null without a signed-in user or sync (demo)', () {
      final c = ProviderContainer(
        overrides: [changeFeedProvider.overrideWithValue(FakeFeed())],
      );
      addTearDown(c.dispose);
      expect(c.read(realtimeSyncProvider), isNull);
    });

    test('subscribes for the user and stops when disposed', () {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = LocalDb(NativeDatabase.memory());
      addTearDown(db.close);
      final feed = FakeFeed();
      final c = ProviderContainer(
        overrides: [
          changeFeedProvider.overrideWithValue(feed),
          syncServiceProvider.overrideWithValue(SyncService(db, FakeRemote())),
          authUserProvider.overrideWithValue(
            const AsyncData(AuthUser(id: 'u7')),
          ),
        ],
      );
      expect(c.read(realtimeSyncProvider), isNotNull);
      expect(feed.subscribedFor, 'u7');
      expect(feed.controller.hasListener, isTrue);
      c.dispose();
      expect(feed.controller.hasListener, isFalse);
    });
  });
}
