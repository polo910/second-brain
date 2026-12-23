import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../l10n/app_localizations.dart';
import 'app_config.dart';
import 'auth_service.dart';

/// Events of the `chat` stream (spec 8.5).
sealed class ChatEvent {
  const ChatEvent();
}

class ChatDelta extends ChatEvent {
  const ChatDelta(this.text);
  final String text;
}

class ChatTool extends ChatEvent {
  const ChatTool(this.name, this.status);
  final String name;

  /// started / done / failed
  final String status;
}

class ChatConfirm extends ChatEvent {
  const ChatConfirm(this.token, this.question);
  final String token;
  final String question;
}

class ChatChanges extends ChatEvent {
  const ChatChanges(this.tables, this.undoIds);
  final List<String> tables;
  final List<String> undoIds;
}

class ChatDone extends ChatEvent {
  const ChatDone(this.messageId);
  final String messageId;
}

class ChatFailure extends ChatEvent {
  const ChatFailure(this.code, {this.retryable = false});

  /// rate_limited, consent_required, llm_unavailable, invalid_input,
  /// unauthorized, or `offline` when the request did not reach the server.
  final String code;
  final bool retryable;
}

/// Parses a Server-Sent Events byte stream into chat events.
/// Unknown events are skipped (an older app keeps working).
Stream<ChatEvent> parseChatSse(Stream<List<int>> bytes) async* {
  String? event;
  final data = StringBuffer();
  await for (final line
      in bytes.transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.isEmpty) {
      if (event != null && data.isNotEmpty) {
        final e = _toEvent(event, data.toString());
        if (e != null) yield e;
      }
      event = null;
      data.clear();
    } else if (line.startsWith('event:')) {
      event = line.substring(6).trim();
    } else if (line.startsWith('data:')) {
      if (data.isNotEmpty) data.write('\n');
      data.write(line.substring(5).trimLeft());
    }
  }
}

ChatEvent? _toEvent(String event, String raw) {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    return null;
  }
  if (decoded is! Map<String, dynamic>) return null;
  final d = decoded;
  List<String> strings(Object? v) =>
      v is List ? v.whereType<String>().toList() : const [];
  // A field of the wrong type skips the event instead of ending the stream.
  String? str(String key) => d[key] is String ? d[key] as String : null;
  return switch (event) {
    'delta' => str('text') == null ? null : ChatDelta(str('text')!),
    'tool' => ChatTool(str('name') ?? '', str('status') ?? ''),
    'confirm' => switch ((str('token'), str('question'))) {
      (final String token, final String question) => ChatConfirm(
        token,
        question,
      ),
      _ => null,
    },
    'changes' => ChatChanges(strings(d['tables']), strings(d['undo_ids'])),
    'done' => ChatDone(str('message_id') ?? ''),
    'error' => ChatFailure(
      str('code') ?? 'llm_unavailable',
      retryable: d['retryable'] == true,
    ),
    _ => null,
  };
}

/// Request to `chat` (spec 8.5).
class ChatRequest {
  const ChatRequest({
    required this.clientMsgId,
    this.text,
    this.mode = 'chat',
    this.tileId,
    this.confirmToken,
    this.confirmAccept,
    this.imagePath,
    this.calendar,
  });

  final String clientMsgId;
  final String? text;

  /// Storage path of an uploaded photo (8.5), e.g. `{user_id}/{uuid}.jpg`.
  final String? imagePath;
  final String mode;
  final String? tileId;
  final String? confirmToken;
  final bool? confirmAccept;

  /// Events from the phone's calendar for the next days (spec 13, read
  /// only), when the user turned it on; see `phone_calendar.dart`.
  final List<Map<String, Object?>>? calendar;

  /// Whether this request may carry the phone's calendar: typed chat
  /// messages only, not button taps, photos or onboarding.
  bool get wantsCalendar =>
      mode == 'chat' && confirmToken == null && imagePath == null;

  ChatRequest withCalendar(List<Map<String, Object?>>? calendar) => ChatRequest(
    clientMsgId: clientMsgId,
    text: text,
    mode: mode,
    tileId: tileId,
    confirmToken: confirmToken,
    confirmAccept: confirmAccept,
    imagePath: imagePath,
    calendar: calendar,
  );

  Map<String, Object?> toJson() => {
    'client_msg_id': clientMsgId,
    'text': ?text,
    'mode': mode,
    'tile_id': ?tileId,
    'image_path': ?imagePath,
    'calendar': ?calendar,
    if (confirmToken != null)
      'confirm': {'token': confirmToken, 'accept': confirmAccept ?? false},
  };
}

abstract class ChatApi {
  /// The answer as a stream; ends after `done` or an error event.
  Stream<ChatEvent> send(ChatRequest request);
}

/// Calls the `chat` Edge Function with the user's JWT.
class HttpChatApi implements ChatApi {
  HttpChatApi(this.config, this.accessToken, {http.Client? client})
    : _client = client ?? http.Client();

  final AppConfig config;
  final String? Function() accessToken;
  final http.Client _client;

  @override
  Stream<ChatEvent> send(ChatRequest request) async* {
    final http.StreamedResponse res;
    try {
      final req =
          http.Request(
              'POST',
              Uri.parse('${config.supabaseUrl}/functions/v1/chat'),
            )
            ..headers.addAll({
              'Authorization': 'Bearer ${accessToken() ?? ''}',
              'apikey': config.publishableKey,
              'Content-Type': 'application/json',
              'Accept': 'text/event-stream',
            })
            ..body = jsonEncode(request.toJson());
      res = await _client.send(req).timeout(const Duration(seconds: 30));
    } on Object {
      // No connection, DNS failure, timeout: the server never saw it.
      yield const ChatFailure('offline', retryable: true);
      return;
    }
    if (res.statusCode != 200) {
      yield await _errorOf(res);
      return;
    }
    // `await for`, not `yield*`: errors of a `yield*` stream are forwarded
    // to the listener and never reach this catch, so a connection cut
    // mid-answer surfaced as an exception instead of "offline" (39.1).
    try {
      await for (final event in parseChatSse(res.stream)) {
        yield event;
      }
    } on Object {
      yield const ChatFailure('offline', retryable: true);
    }
  }

  Future<ChatFailure> _errorOf(http.StreamedResponse res) async {
    try {
      final body = jsonDecode(await res.stream.bytesToString());
      final e = (body as Map<String, dynamic>)['error'] as Map<String, dynamic>;
      return ChatFailure(
        e['code'] as String,
        retryable: e['retryable'] as bool? ?? false,
      );
    } on Object {
      return ChatFailure(
        res.statusCode == 401 ? 'unauthorized' : 'llm_unavailable',
        retryable: res.statusCode >= 500,
      );
    }
  }
}

/// Demo mode (no backend): a canned answer, so the screen can be seen.
class DemoChatApi implements ChatApi {
  DemoChatApi(this.reply);

  /// The canned answer, from l10n (`chatDemoReply`).
  final String reply;

  @override
  Stream<ChatEvent> send(ChatRequest request) async* {
    for (final word in reply.split(' ')) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      yield ChatDelta('$word ');
    }
    yield const ChatDone('demo');
  }
}

/// Local mode: there is no AI, and the app says so. The text can still be
/// saved to the inbox from the answer.
class NoAiChatApi implements ChatApi {
  const NoAiChatApi();

  @override
  Stream<ChatEvent> send(ChatRequest request) =>
      Stream.value(const ChatFailure('ai_required'));
}

final chatApiProvider = Provider<ChatApi>((ref) {
  final config = ref.watch(appConfigProvider);
  if (ref.watch(localModeProvider)) return const NoAiChatApi();
  if (ref.watch(authServiceProvider) == null) {
    return DemoChatApi(
      lookupAppLocalizations(const Locale('pl')).chatDemoReply,
    );
  }
  return HttpChatApi(
    config,
    () => sb.Supabase.instance.client.auth.currentSession?.accessToken,
  );
});

/// "Zgłoś" under an AI answer (spec 12): stored in messages.meta.report.
abstract class ReportApi {
  Future<void> report(String messageId, String reason);
}

class SupabaseReportApi implements ReportApi {
  @override
  Future<void> report(String messageId, String reason) =>
      sb.Supabase.instance.client.rpc(
        'report_message',
        params: {'p_message_id': messageId, 'p_reason': reason},
      );
}

/// Demo mode: nothing to store.
class NoReportApi implements ReportApi {
  @override
  Future<void> report(String messageId, String reason) async {}
}

final reportApiProvider = Provider<ReportApi>(
  (ref) => ref.watch(authServiceProvider) == null
      ? NoReportApi()
      : SupabaseReportApi(),
);

/// The latest evening summary (`messages` with channel `digest`, spec 11),
/// shown first when a tap on its notification opens the chat (spec 2 C).
abstract class DigestSource {
  Future<String?> latest();
}

class SupabaseDigestSource implements DigestSource {
  @override
  Future<String?> latest() async {
    final row = await sb.Supabase.instance.client
        .from('messages')
        .select('content')
        .eq('channel', 'digest')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row?['content'] as String?;
  }
}

/// Demo mode: no summaries.
class NoDigestSource implements DigestSource {
  @override
  Future<String?> latest() async => null;
}

final digestSourceProvider = Provider<DigestSource>(
  (ref) => ref.watch(authServiceProvider) == null
      ? NoDigestSource()
      : SupabaseDigestSource(),
);
