import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/chat_api.dart';
import '../../data/phone_calendar.dart';
import '../../data/photo.dart';
import '../../data/sync.dart';
import '../dashboard/dashboard_screen.dart' show clockProvider;
import '../dashboard/quick_add.dart';

/// One bubble in the chat.
class ChatEntry {
  const ChatEntry({
    required this.id,
    required this.fromUser,
    this.text = '',
    this.streaming = false,
    this.toolsRunning = 0,
    this.confirm,
    this.confirmAnswered = false,
    this.error,
    this.request,
    this.messageId,
    this.reported = false,
    this.photo,
    this.savedToInbox = false,
    this.toolSaved = false,
  });

  final String id;
  final bool fromUser;
  final String text;

  /// The prepared photo the user sent (shown as a thumbnail).
  final Uint8List? photo;

  /// The answer is still arriving.
  final bool streaming;

  /// Tools started and not finished yet ("Zapisuję…").
  final int toolsRunning;

  /// A question that waits for a button (spec 10.2).
  final ChatConfirm? confirm;
  final bool confirmAnswered;

  /// Error code from the server, or `offline`.
  final String? error;

  /// The request behind an answer, kept for "Spróbuj ponownie"
  /// (same client_msg_id: the server will not repeat tools).
  final ChatRequest? request;

  /// Server id of a finished answer (for "Zgłoś", spec 12).
  final String? messageId;
  final bool reported;

  /// The unsent text was saved to the inbox ("Zapisz do Skrzynki").
  final bool savedToInbox;

  /// A tool finished for this answer, so the server kept the message.
  final bool toolSaved;

  /// Nothing is lost (spec 1 pkt 6): without network, when the AI does
  /// not answer or may not be used (no consent, like quick add), and before
  /// any tool saved something, the text can go to the inbox. After a saved
  /// tool a retry replays the kept answer instead.
  bool get canSaveToInbox =>
      const {
        'offline',
        'llm_unavailable',
        'consent_required',
        'ai_required',
      }.contains(error) &&
      !toolSaved &&
      (request?.text?.isNotEmpty ?? false);

  ChatEntry copyWith({
    String? text,
    bool? streaming,
    int? toolsRunning,
    ChatConfirm? confirm,
    bool? confirmAnswered,
    String? error,
    bool clearError = false,
    String? messageId,
    bool? reported,
    bool? savedToInbox,
    bool? toolSaved,
  }) => ChatEntry(
    id: id,
    fromUser: fromUser,
    text: text ?? this.text,
    streaming: streaming ?? this.streaming,
    toolsRunning: toolsRunning ?? this.toolsRunning,
    confirm: confirm ?? this.confirm,
    confirmAnswered: confirmAnswered ?? this.confirmAnswered,
    error: clearError ? null : error ?? this.error,
    request: request,
    photo: photo,
    messageId: messageId ?? this.messageId,
    reported: reported ?? this.reported,
    savedToInbox: savedToInbox ?? this.savedToInbox,
    toolSaved: toolSaved ?? this.toolSaved,
  );
}

/// Longest message the server takes, in UTF-16 code units (chat.ts
/// `textMax`); the text field counts characters, so emoji could pass it.
const chatTextMax = 2000;

/// [text] cut to [chatTextMax] code units between characters as people
/// see them (never inside an emoji).
String fitChatText(String text) => fitCodeUnits(text, chatTextMax);

/// Chat of this app session. Messages live in memory; the server keeps the
/// history the model sees (spec 10.3).
class ChatController extends Notifier<List<ChatEntry>> {
  static const _uuid = Uuid();

  @override
  List<ChatEntry> build() {
    // Read the calendar setting early, so sending never waits for it.
    ref.read(calendarSettingProvider);
    return const [];
  }

  bool get busy => state.any((e) => e.streaming);

  /// Shows the app's own first question of the onboarding talk (10.6).
  void seed(String greeting) {
    if (state.isNotEmpty) return;
    state = [ChatEntry(id: _uuid.v4(), fromUser: false, text: greeting)];
  }

  /// Shows the evening summary as the assistant's message (spec 2 C),
  /// unless it is already the last one.
  void showDigest(String text) {
    if (state.isNotEmpty && state.last.text == text) return;
    state = [...state, ChatEntry(id: _uuid.v4(), fromUser: false, text: text)];
  }

  /// Sends [text]; [tileId] when opened from a tile ("Powiedz AI", 4.6);
  /// [mode] `onboarding` for the first talk (10.6).
  void send(String text, {String? tileId, String mode = 'chat'}) {
    final t = fitChatText(text.trim());
    if (t.isEmpty || busy) return;
    state = [...state, ChatEntry(id: _uuid.v4(), fromUser: true, text: t)];
    _ask(
      ChatRequest(clientMsgId: _uuid.v4(), text: t, tileId: tileId, mode: mode),
    );
  }

  /// Sends a photo (fridge, spec 10.5): prepared (1568 px, no EXIF),
  /// uploaded to Storage, then the chat gets only its path (8.5).
  /// [failedText] is shown when preparing or uploading fails.
  Future<void> sendPhoto(
    Uint8List raw, {
    String text = '',
    String? tileId,
    required String failedText,
  }) async {
    if (busy) return;
    final uploader = ref.read(photoUploaderProvider);
    final entryId = _uuid.v4();
    final waitId = _uuid.v4();
    state = [
      ...state,
      ChatEntry(id: entryId, fromUser: true, text: fitChatText(text.trim())),
      ChatEntry(id: waitId, fromUser: false, streaming: true),
    ];
    try {
      if (uploader == null) throw const PhotoFailure();
      final jpeg = await ref.read(photoPreparerProvider)(raw);
      _replace(
        entryId,
        (e) => ChatEntry(id: e.id, fromUser: true, text: e.text, photo: jpeg),
      );
      final path = await uploader.upload(jpeg);
      state = [
        for (final e in state)
          if (e.id != waitId) e,
      ];
      _ask(
        ChatRequest(
          clientMsgId: _uuid.v4(),
          text: text.trim().isEmpty ? null : fitChatText(text.trim()),
          tileId: tileId,
          imagePath: path,
        ),
      );
    } on Object {
      _replace(
        waitId,
        (e) => e.copyWith(streaming: false, text: failedText, error: 'photo'),
      );
    }
  }

  /// A tap on a confirmation button.
  void answer(ChatEntry entry, {required bool accept, required String label}) {
    final c = entry.confirm;
    if (c == null || entry.confirmAnswered || busy) return;
    _replace(entry.id, (e) => e.copyWith(confirmAnswered: true));
    state = [...state, ChatEntry(id: _uuid.v4(), fromUser: true, text: label)];
    _ask(
      ChatRequest(
        clientMsgId: _uuid.v4(),
        confirmToken: c.token,
        confirmAccept: accept,
      ),
    );
  }

  /// Sends the same request again for a failed answer.
  /// Without network nothing is lost (spec 1 pkt 6): the text behind an
  /// unanswered message becomes a local `inbox` item, sorted later.
  Future<void> saveToInbox(ChatEntry entry) async {
    final text = entry.request?.text;
    if (text == null || !entry.canSaveToInbox || entry.savedToInbox) return;
    final id = await ref.read(quickAddProvider).saveLocally(text);
    if (id != null) _replace(entry.id, (e) => e.copyWith(savedToInbox: true));
  }

  void retry(ChatEntry entry) {
    final r = entry.request;
    if (r == null || busy) return;
    state = [
      for (final e in state)
        if (e.id != entry.id) e,
    ];
    _ask(r);
  }

  /// "Zgłoś": [reason] is `off_target` or `inappropriate` (spec 12).
  Future<void> report(ChatEntry entry, String reason) async {
    final messageId = entry.messageId;
    if (messageId == null || entry.reported) return;
    _replace(entry.id, (e) => e.copyWith(reported: true));
    try {
      await ref.read(reportApiProvider).report(messageId, reason);
    } on Object {
      // Shown as reported anyway; a lost report is not worth an error.
    }
  }

  void _ask(ChatRequest request) {
    final id = _uuid.v4();
    state = [
      ...state,
      ChatEntry(id: id, fromUser: false, streaming: true, request: request),
    ];
    unawaited(_listen(id, request));
  }

  Future<void> _listen(String id, ChatRequest request) async {
    var finished = false;
    try {
      if (request.wantsCalendar &&
          ref.read(calendarSettingProvider).value == true) {
        final now = ref.read(clockProvider)();
        request = request.withCalendar(await calendarForChat(ref, now));
      }
      await for (final event in ref.read(chatApiProvider).send(request)) {
        switch (event) {
          case ChatDelta(:final text):
            _replace(id, (e) => e.copyWith(text: e.text + text));
          case ChatTool(:final status):
            _replace(
              id,
              (e) => e.copyWith(
                toolsRunning: status == 'started'
                    ? e.toolsRunning + 1
                    : (e.toolsRunning - 1).clamp(0, 99),
                toolSaved: e.toolSaved || status == 'done',
              ),
            );
          case ChatConfirm():
            _replace(id, (e) => e.copyWith(confirm: event));
          case ChatChanges(:final undoIds):
            // Pull what the assistant changed into the local database.
            unawaited(ref.read(syncServiceProvider)?.syncNow());
            if (undoIds.isNotEmpty) {
              ref.read(chatUndoOfferProvider.notifier).offer(undoIds);
            }
          case ChatDone(:final messageId):
            finished = true;
            _replace(
              id,
              (e) => e.copyWith(
                streaming: false,
                toolsRunning: 0,
                messageId: messageId,
              ),
            );
          case ChatFailure(:final code):
            finished = true;
            _replace(
              id,
              (e) => e.copyWith(streaming: false, toolsRunning: 0, error: code),
            );
        }
      }
    } on Object {
      finished = true;
      _replace(id, (e) => e.copyWith(error: 'llm_unavailable'));
    }
    // A stream that ended without done/error: the connection dropped
    // mid-answer, so offer a retry (same client_msg_id, spec 8.5).
    _replace(
      id,
      (e) => e.copyWith(
        streaming: false,
        toolsRunning: 0,
        error: finished ? e.error : 'offline',
      ),
    );
  }

  void _replace(String id, ChatEntry Function(ChatEntry) change) {
    if (!ref.mounted) return;
    state = [for (final e in state) e.id == id ? change(e) : e];
  }
}

final chatControllerProvider =
    NotifierProvider<ChatController, List<ChatEntry>>(ChatController.new);

/// The latest "Cofnij" the chat can offer (spec 4.6): ids from a `changes`
/// event. [serial] makes two equal offers in a row still show the bar.
typedef UndoOffer = ({int serial, List<String> ids});

class ChatUndoOffer extends Notifier<UndoOffer?> {
  @override
  UndoOffer? build() => null;

  void offer(List<String> ids) =>
      state = (serial: (state?.serial ?? 0) + 1, ids: ids);
}

final chatUndoOfferProvider = NotifierProvider<ChatUndoOffer, UndoOffer?>(
  ChatUndoOffer.new,
);
