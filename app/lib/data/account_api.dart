import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'app_config.dart';
import 'auth_service.dart';
import 'local_db.dart';

/// The user's rights in the app (spec 12): export, delete the account,
/// delete the chat history.
abstract class AccountApi {
  /// A signed link to a JSON file with all data, valid 15 minutes.
  Future<String> exportLink();

  /// Deletes the account and all data (cannot be undone).
  Future<void> deleteAccount();

  /// Deletes all chat messages of the user.
  Future<void> clearChat();

  /// Deletes the user's fridge photos from Storage now, before the
  /// automatic 30 days (spec 12).
  Future<void> deletePhotos();
}

class AccountFailure implements Exception {
  const AccountFailure();
}

class HttpAccountApi implements AccountApi {
  HttpAccountApi(
    this.config,
    this.userId, {
    String? Function()? accessToken,
    http.Client? client,
  }) : accessToken =
           accessToken ??
           (() => sb.Supabase.instance.client.auth.currentSession?.accessToken),
       _client = client ?? http.Client();

  final AppConfig config;
  final String userId;

  /// The user's JWT; a function, so a refreshed token is used (as in chat).
  final String? Function() accessToken;
  final http.Client _client;

  sb.SupabaseClient get _sb => sb.Supabase.instance.client;

  Future<http.Response> _call(String action) async {
    try {
      final res = await _client
          .post(
            Uri.parse('${config.supabaseUrl}/functions/v1/account'),
            headers: {
              'Authorization': 'Bearer ${accessToken() ?? ''}',
              'apikey': config.publishableKey,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'action': action}),
          )
          .timeout(const Duration(seconds: 60));
      if (res.statusCode >= 300) throw const AccountFailure();
      return res;
    } on AccountFailure {
      rethrow;
    } on Object {
      throw const AccountFailure();
    }
  }

  @override
  Future<String> exportLink() async {
    final res = await _call('export');
    return (jsonDecode(res.body) as Map<String, dynamic>)['url'] as String;
  }

  @override
  Future<void> deleteAccount() => _call('delete');

  @override
  Future<void> clearChat() async {
    try {
      await _sb.from('messages').delete().eq('user_id', userId);
    } on Object {
      throw const AccountFailure();
    }
  }

  @override
  Future<void> deletePhotos() async {
    try {
      final bucket = _sb.storage.from('photos');
      // Own folder only (Storage policy "photos: delete own folder").
      while (true) {
        final files = await bucket.list(path: userId);
        if (files.isEmpty) return;
        await bucket.remove([for (final f in files) '$userId/${f.name}']);
      }
    } on Object {
      throw const AccountFailure();
    }
  }
}

/// Null in demo mode or signed out.
final accountApiProvider = Provider<AccountApi?>((ref) {
  final user = ref.watch(authUserProvider).value;
  if (ref.watch(authServiceProvider) == null || user == null) return null;
  return HttpAccountApi(ref.watch(appConfigProvider), user.id);
});

/// Sets one key of `profiles.settings` (JSON), locally and in the outbox.
Future<void> setProfileSetting(
  LocalDb db,
  String userId,
  String key,
  Object? value,
) async {
  final profile = await db.select(db.profiles).getSingleOrNull();
  if (profile == null) return;
  Map<String, dynamic> settings;
  try {
    settings = Map<String, dynamic>.from(jsonDecode(profile.settings) as Map);
  } on Object {
    settings = {};
  }
  settings[key] = value;
  await db.patchRow('profiles', userId, {'settings': settings});
}
