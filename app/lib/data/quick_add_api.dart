import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'app_config.dart';
import 'auth_service.dart';

/// One record saved by `quick_add` (spec 8.5).
class QuickSaved {
  const QuickSaved({
    required this.table,
    required this.id,
    required this.title,
    this.tileId,
    this.tileTitle,
  });

  factory QuickSaved.fromJson(Map<String, dynamic> j) => QuickSaved(
    table: j['table'] as String,
    id: j['id'] as String,
    title: j['title'] as String? ?? '',
    tileId: j['tile_id'] as String?,
    tileTitle: j['tile_title'] as String?,
  );

  final String table;
  final String id;
  final String title;
  final String? tileId;
  final String? tileTitle;
}

class QuickResult {
  const QuickResult({
    required this.saved,
    required this.undoIds,
    required this.fallback,
  });

  factory QuickResult.fromJson(Map<String, dynamic> j) => QuickResult(
    saved: [
      for (final s in j['saved'] as List? ?? const [])
        QuickSaved.fromJson(s as Map<String, dynamic>),
    ],
    undoIds: [...(j['undo_ids'] as List? ?? const []).whereType<String>()],
    fallback: j['fallback'] as bool? ?? false,
  );

  final List<QuickSaved> saved;
  final List<String> undoIds;

  /// True when the entry went to `inbox` unsorted.
  final bool fallback;
}

/// The request did not get a usable answer (no network, server error).
class QuickAddUnavailable implements Exception {
  const QuickAddUnavailable();
}

abstract class QuickAddApi {
  /// Throws [QuickAddUnavailable] when the server cannot be used.
  Future<QuickResult> add(String clientMsgId, String text);
}

class HttpQuickAddApi implements QuickAddApi {
  HttpQuickAddApi(this.config, this.accessToken, {http.Client? client})
    : _client = client ?? http.Client();

  final AppConfig config;
  final String? Function() accessToken;
  final http.Client _client;

  @override
  Future<QuickResult> add(String clientMsgId, String text) async {
    try {
      final res = await _client
          .post(
            Uri.parse('${config.supabaseUrl}/functions/v1/quick_add'),
            headers: {
              'Authorization': 'Bearer ${accessToken() ?? ''}',
              'apikey': config.publishableKey,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'client_msg_id': clientMsgId, 'text': text}),
          )
          // The server falls back to inbox after 8 s; leave room for that.
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) throw const QuickAddUnavailable();
      return QuickResult.fromJson(
        jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>,
      );
    } on QuickAddUnavailable {
      rethrow;
    } on Object {
      throw const QuickAddUnavailable();
    }
  }
}

/// Null in demo mode (no backend).
final quickAddApiProvider = Provider<QuickAddApi?>((ref) {
  if (ref.watch(authServiceProvider) == null) return null;
  return HttpQuickAddApi(
    ref.watch(appConfigProvider),
    () => sb.Supabase.instance.client.auth.currentSession?.accessToken,
  );
});
