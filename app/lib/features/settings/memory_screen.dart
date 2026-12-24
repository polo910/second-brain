import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/memory_api.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../tile_detail/tile_detail_sheet.dart' show askForName;

/// "Co o mnie pamiętasz" (spec 12): every remembered fact, each one can be
/// removed. The assistant gets these facts with every message.
class MemoryScreen extends ConsumerStatefulWidget {
  const MemoryScreen({super.key});

  @override
  ConsumerState<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends ConsumerState<MemoryScreen> {
  List<MemoryFact>? _facts;
  bool _failed = false;

  MemoryApi? get _api => ref.read(memoryApiProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final facts = await _api?.list() ?? const <MemoryFact>[];
      if (mounted) setState(() => _facts = facts);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Local mode: a new fact, or another text of [f].
  Future<void> _write(LocalMemoryApi api, [MemoryFact? f]) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final text = await askForName(
      context,
      f?.fact ?? '',
      title: f == null ? l10n.memoryAdd : l10n.entryEdit,
      label: l10n.memoryFactLabel,
    );
    if (text == null) return;
    try {
      await (f == null ? api.add(text) : api.edit(f.id, text));
      await _load();
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.localSaveFailed)));
    }
  }

  Future<void> _delete(MemoryFact f) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.memoryDeleteTitle),
        content: Text(f.fact),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.memoryDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api?.delete(f.id);
      if (!mounted) return;
      setState(() => _facts = [...?_facts]..removeWhere((x) => x.id == f.id));
      messenger.showSnackBar(SnackBar(content: Text(l10n.memoryDeleted)));
    } on Object {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _api is LocalMemoryApi
                ? l10n.localActionFailed
                : l10n.settingsActionFailed,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final facts = _facts;
    final api = _api;
    final local = api is LocalMemoryApi ? api : null;
    Widget body;
    if (_failed) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.memoryLoadFailed, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _load, child: Text(l10n.memoryRetry)),
          ],
        ),
      );
    } else if (facts == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Text(
              local == null ? l10n.memoryIntro : l10n.memoryIntroLocal,
              style: text.bodyMedium!.copyWith(color: tokens.textMuted),
            ),
          ),
          if (facts.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l10n.memoryEmpty, style: text.bodyLarge),
            ),
          for (final f in facts)
            ListTile(
              title: Text(f.fact, style: text.bodyMedium),
              onTap: local == null ? null : () => _write(local, f),
              trailing: IconButton(
                tooltip: l10n.memoryDelete,
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(f),
              ),
            ),
        ],
      );
    }
    return Scaffold(
      backgroundColor: tokens.bg,
      appBar: AppBar(backgroundColor: tokens.bg, title: Text(l10n.memoryTitle)),
      body: SafeArea(child: body),
      floatingActionButton: local == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _write(local),
              backgroundColor: tokens.accent,
              foregroundColor: tokens.onAccent,
              label: Text(l10n.memoryAdd),
            ),
    );
  }
}
