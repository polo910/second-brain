import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../../data/chat_api.dart';
import '../../data/local_db.dart';
import '../../data/photo.dart';
import '../../data/sync.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../../theme/radii.dart';
import '../../tiles/icons.dart';
import '../tile_detail/tile_detail_sheet.dart' show undoDuration;
import 'chat_controller.dart';
import 'chat_undo.dart';
import 'mic_button.dart';

/// Chat with the assistant (spec 5.3, 8.5, 12). The title says it is an AI.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    super.key,
    this.tileId,
    this.mode = 'chat',
    this.fromDigest = false,
  });

  /// Set when opened from a tile ("Powiedz AI", 4.6).
  final String? tileId;

  /// `onboarding` for the first talk (10.6), otherwise `chat`.
  final String mode;

  /// Opened from the evening summary's notification: the summary comes
  /// first, so the user can answer what to move to tomorrow (spec 2 C).
  final bool fromDigest;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();

  /// The chat's own messenger: the "Cofnij" bar belongs to the chat and
  /// does not follow to the dashboard (like the dashboard's own, 9.3).
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  /// "Cofnij" (4.6): fetch what the assistant saved first, so the rows
  /// are local, then reverse them and send the changes.
  Future<void> _undo(List<String> ids) async {
    final db = ref.read(localDbProvider);
    if (db == null) return;
    final sync = ref.read(syncServiceProvider);
    await sync?.syncNow();
    await undoChatChanges(db, ids);
    await sync?.syncNow();
  }

  Future<void> _showDigest() async {
    String? text;
    try {
      text = await ref.read(digestSourceProvider).latest();
    } on Object {
      return; // offline: the chat just opens
    }
    if (!mounted || text == null || text.trim().isEmpty) return;
    ref.read(chatControllerProvider.notifier).showDigest(text);
  }

  @override
  void initState() {
    super.initState();
    if (widget.mode == 'onboarding') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(chatControllerProvider.notifier)
            .seed(AppLocalizations.of(context).onboardingGreeting);
      });
    }
    if (widget.fromDigest) unawaited(_showDigest());
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send() {
    final controller = ref.read(chatControllerProvider.notifier);
    if (_input.text.trim().isEmpty || controller.busy) return;
    controller.send(_input.text, tileId: widget.tileId, mode: widget.mode);
    _input.clear();
  }

  Future<void> _photo() async {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(chatControllerProvider.notifier);
    if (controller.busy) return;
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(l10n.chatPhotoCamera),
              onTap: () => Navigator.pop(context, PhotoSource.camera),
            ),
            ListTile(
              title: Text(l10n.chatPhotoGallery),
              onTap: () => Navigator.pop(context, PhotoSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final bytes = await ref.read(photoPickerProvider).pick(source);
    if (bytes == null || !mounted) return;
    final text = _input.text;
    _input.clear();
    await controller.sendPhoto(
      bytes,
      text: text,
      tileId: widget.tileId,
      failedText: l10n.chatPhotoFailed,
    );
  }

  /// The same bubble instance while its entry is unchanged: a streamed
  /// answer replaces only its own entry, so only that bubble rebuilds on
  /// each fragment, not the whole history (6. wydajność, 40.1).
  final _bubbles = <String, _Bubble>{};

  _Bubble _bubbleFor(ChatEntry e) {
    final old = _bubbles[e.id];
    if (old != null && identical(old.entry, e)) return old;
    return _bubbles[e.id] = _Bubble(key: ValueKey(e.id), entry: e);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    final entries = ref.watch(chatControllerProvider);
    if (_bubbles.length > entries.length) {
      final ids = {for (final e in entries) e.id};
      _bubbles.removeWhere((id, _) => !ids.contains(id));
    }
    ref.listen(chatUndoOfferProvider, (_, offer) {
      if (offer == null) return;
      _messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: undoDuration,
            content: Text(l10n.quickSaved),
            action: SnackBarAction(
              label: l10n.undo,
              onPressed: () => _undo(offer.ids),
            ),
          ),
        );
    });
    final canPhoto =
        ref.watch(photoUploaderProvider) != null && widget.mode == 'chat';
    final busy = entries.any((e) => e.streaming);
    final offline = entries.isNotEmpty && entries.last.error == 'offline';
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        backgroundColor: tokens.bg,
        appBar: AppBar(backgroundColor: tokens.bg, title: Text(l10n.chatTitle)),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            ref.watch(localModeProvider)
                                ? l10n.chatEmptyLocal
                                : l10n.chatEmpty,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge!
                                .copyWith(color: tokens.textMuted),
                          ),
                        ),
                      )
                    : ListView(
                        reverse: true,
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        children: [
                          for (final e in entries.reversed) _bubbleFor(e),
                        ],
                      ),
              ),
              if (offline)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    l10n.chatOffline,
                    style: Theme.of(context).textTheme.bodySmall!
                        .copyWith(color: tokens.textMuted),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 8, 12),
                child: Row(
                  children: [
                    if (canPhoto)
                      IconButton(
                        tooltip: l10n.chatPhoto,
                        onPressed: busy ? null : _photo,
                        icon: Icon(
                          Icons.photo_camera_outlined,
                          color: tokens.textMuted,
                        ),
                      ),
                    Expanded(
                      child: TextField(
                        controller: _input,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: 2000,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: l10n.chatHint,
                          counterText: '',
                          filled: true,
                          fillColor: tokens.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadii.field),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    MicButton(controller: _input),
                    IconButton(
                      tooltip: l10n.chatSend,
                      onPressed: busy ? null : _send,
                      // Accent as an icon color is accentStrong (spec 6).
                      icon: Icon(
                        AppIcons.paperPlane,
                        color: busy ? tokens.textMuted : tokens.accentStrong,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bubble builds per entry id, for the performance test (40.1).
@visibleForTesting
final debugBubbleBuilds = <String, int>{};

class _Bubble extends ConsumerWidget {
  const _Bubble({super.key, required this.entry});

  final ChatEntry entry;

  String? _errorText(AppLocalizations l10n) => switch (entry.error) {
    null => null,
    'offline' => l10n.chatOffline,
    'rate_limited' => l10n.chatRateLimited,
    'consent_required' => l10n.chatConsentNeeded,
    'unauthorized' => l10n.chatSignedOut,
    'ai_required' => l10n.chatAiRequired,
    'invalid_input' => l10n.chatInvalid,
    _ => l10n.chatUnavailable,
  };

  Future<void> _report(BuildContext context, ChatController controller) async {
    final l10n = AppLocalizations.of(context);
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.chatReportTitle),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'off_target'),
            child: Text(l10n.chatReportOffTarget),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'inappropriate'),
            child: Text(l10n.chatReportInappropriate),
          ),
        ],
      ),
    );
    if (reason != null) await controller.report(entry, reason);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    assert(() {
      debugBubbleBuilds[entry.id] = (debugBubbleBuilds[entry.id] ?? 0) + 1;
      return true;
    }());
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final mine = entry.fromUser;
    final error = _errorText(l10n);
    final controller = ref.read(chatControllerProvider.notifier);
    final confirm = entry.confirm;
    final acceptLabel = confirm == null
        ? ''
        // The server's fixed questions (tools.ts); kept in sync by
        // supabase/tests/functions/confirm_labels_test.ts.
        : confirm.question.startsWith(l10n.confirmArchiveQuestionStart)
        ? l10n.confirmArchive
        : confirm.question.startsWith(l10n.confirmDeleteQuestionStart)
        ? l10n.confirmDelete
        : l10n.confirmYes;

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: mine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              if (entry.photo != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Semantics(
                    label: l10n.chatPhotoLabel,
                    image: true,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.photo),
                      child: Image.memory(
                        entry.photo!,
                        width: 180,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ),
              if (entry.text.isNotEmpty || entry.streaming)
                Semantics(
                  label: mine ? l10n.chatYou : l10n.chatTitle,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: mine ? tokens.accent : tokens.surface,
                      borderRadius: BorderRadius.circular(AppRadii.bubble),
                    ),
                    child: Text(
                      entry.text.isEmpty ? '…' : entry.text,
                      style: text.bodyMedium!.copyWith(
                        color: mine ? tokens.onAccent : tokens.text,
                      ),
                    ),
                  ),
                ),
              if (entry.toolsRunning > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: tokens.textMuted,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        l10n.chatSaving,
                        style: text.bodySmall!.copyWith(
                          color: tokens.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              if (confirm != null && !entry.confirmAnswered)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      FilledButton(
                        onPressed: () => controller.answer(
                          entry,
                          accept: true,
                          label: acceptLabel,
                        ),
                        child: Text(acceptLabel),
                      ),
                      OutlinedButton(
                        onPressed: () => controller.answer(
                          entry,
                          accept: false,
                          label: l10n.confirmKeep,
                        ),
                        child: Text(l10n.confirmKeep),
                      ),
                    ],
                  ),
                ),
              if (!mine && !entry.streaming && entry.messageId != null)
                entry.reported
                    ? Padding(
                        padding: const EdgeInsets.only(top: 4, left: 4),
                        child: Text(
                          l10n.chatReported,
                          style: text.bodySmall!.copyWith(
                            color: tokens.textMuted,
                          ),
                        ),
                      )
                    : TextButton(
                        onPressed: () => _report(context, controller),
                        child: Text(
                          l10n.chatReport,
                          style: text.bodySmall!.copyWith(
                            color: tokens.textMuted,
                          ),
                        ),
                      ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        error,
                        style: text.bodySmall!.copyWith(
                          color: tokens.textMuted,
                        ),
                      ),
                      if (entry.savedToInbox)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            switch (entry.error) {
                              'offline' => l10n.chatSavedToInbox,
                              'ai_required' => l10n.chatSavedToInboxLocal,
                              _ => l10n.chatSavedToInboxLater,
                            },
                            style: text.bodySmall!.copyWith(
                              color: tokens.textMuted,
                            ),
                          ),
                        )
                      else
                        Wrap(
                          children: [
                            if (!const {
                              'consent_required',
                              'unauthorized',
                              'ai_required',
                            }.contains(entry.error))
                              TextButton(
                                onPressed: () => controller.retry(entry),
                                child: Text(l10n.chatRetry),
                              ),
                            if (entry.canSaveToInbox &&
                                ref.watch(localDbProvider) != null)
                              TextButton(
                                onPressed: () => controller.saveToInbox(entry),
                                child: Text(l10n.chatSaveToInbox),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
