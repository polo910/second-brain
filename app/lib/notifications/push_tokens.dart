import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../data/auth_service.dart';

/// Where the device's push token comes from (FCM). Behind an interface
/// because Firebase needs the project's config files (google-services.json,
/// GoogleService-Info.plist), which are added by hand (see PROGRESS.md).
abstract class PushTokenSource {
  Future<String?> currentToken();
  Stream<String> get tokenRefresh;
}

/// Until Firebase is configured: no token, server pushes are skipped and
/// local reminders still work.
class NoPushTokenSource implements PushTokenSource {
  @override
  Future<String?> currentToken() async => null;

  @override
  Stream<String> get tokenRefresh => const Stream.empty();
}

/// Saves a token for the signed-in user (`push_tokens`, spec 9.2).
abstract class PushTokenStore {
  Future<void> save(String token, String platform);
}

class SupabasePushTokenStore implements PushTokenStore {
  SupabasePushTokenStore(this.userId);
  final String userId;

  @override
  Future<void> save(String token, String platform) =>
      sb.Supabase.instance.client.from('push_tokens').upsert({
        'token': token,
        'user_id': userId,
        'platform': platform,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
}

String get currentPlatform =>
    defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

/// Registers the token on start and whenever FCM rotates it. Failures are
/// quiet: the next start tries again.
class PushTokenRegistrar {
  PushTokenRegistrar(this.source, this.store, {String? platform})
    : platform = platform ?? currentPlatform;

  final PushTokenSource source;
  final PushTokenStore store;
  final String platform;
  String? _saved;

  Future<StreamSubscription<String>> start() async {
    try {
      await _save(await source.currentToken());
    } on Object {
      // No token yet (e.g. no Play services): a rotation may bring one.
    }
    return source.tokenRefresh.listen((t) => unawaited(_save(t)));
  }

  Future<void> _save(String? token) async {
    if (token == null || token.isEmpty || token == _saved) return;
    try {
      await store.save(token, platform);
      _saved = token;
    } on Object {
      // Offline or signed out: try again next time.
    }
  }
}

final pushTokenSourceProvider = Provider<PushTokenSource>(
  (ref) => NoPushTokenSource(),
);

/// Null in demo mode or signed out.
final pushTokenRegistrarProvider = Provider<PushTokenRegistrar?>((ref) {
  final user = ref.watch(authUserProvider).value;
  if (ref.watch(authServiceProvider) == null || user == null) return null;
  return PushTokenRegistrar(
    ref.watch(pushTokenSourceProvider),
    SupabasePushTokenStore(user.id),
  );
});
