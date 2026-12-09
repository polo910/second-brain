import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'auth_service.dart';
import 'sync.dart';

/// Names of tables that changed on the server for one user.
abstract class ChangeFeed {
  Stream<String> changes(String userId);
}

/// Private Broadcast channel of one user (spec 8.1, 13): database triggers
/// send every change of a synced table there (`realtime.broadcast_changes`).
String userTopic(String userId) => 'user:$userId';

/// The table a Broadcast message from `realtime.broadcast_changes` is about;
/// null when it is not one of the synced tables.
String? changedTable(Map<String, dynamic> message) {
  final inner = message['payload'];
  final table = inner is Map ? inner['table'] : message['table'];
  return table is String && syncedTables.containsKey(table) ? table : null;
}

/// Supabase Realtime Broadcast on the user's private channel; RLS on
/// `realtime.messages` lets only the owner join it.
class SupabaseChangeFeed implements ChangeFeed {
  @override
  Stream<String> changes(String userId) {
    final client = sb.Supabase.instance.client;
    late final sb.RealtimeChannel channel;
    late final StreamController<String> out;
    out = StreamController<String>(
      onListen: () {
        channel = client.channel(
          userTopic(userId),
          opts: const sb.RealtimeChannelConfig(private: true),
        );
        channel.onBroadcast(
          event: '*',
          callback: (message) {
            final table = changedTable(message);
            if (table != null) out.add(table);
          },
        );
        channel.subscribe();
      },
      onCancel: () async {
        await client.removeChannel(channel);
        await out.close();
      },
    );
    return out.stream;
  }
}

/// Turns server change notices into a pull of the local database.
/// Bursts (e.g. the AI writing several rows) become one pull.
class RealtimeSync {
  RealtimeSync({
    required this.feed,
    required this.pull,
    this.debounce = const Duration(milliseconds: 400),
  });

  final ChangeFeed feed;
  final Future<void> Function() pull;
  final Duration debounce;
  StreamSubscription<String>? _sub;
  Timer? _timer;

  void start(String userId) {
    stop();
    _sub = feed.changes(userId).listen((_) {
      _timer?.cancel();
      _timer = Timer(debounce, pull);
    });
  }

  void stop() {
    _timer?.cancel();
    unawaited(_sub?.cancel());
    _sub = null;
  }
}

final changeFeedProvider = Provider<ChangeFeed>((ref) => SupabaseChangeFeed());

/// Active while a user is signed in and the backend is configured.
final realtimeSyncProvider = Provider<RealtimeSync?>((ref) {
  final sync = ref.watch(syncServiceProvider);
  final user = ref.watch(authUserProvider).value;
  if (sync == null || user == null) return null;
  final realtime = RealtimeSync(
    feed: ref.watch(changeFeedProvider),
    pull: sync.syncNow,
  )..start(user.id);
  ref.onDispose(realtime.stop);
  return realtime;
});
