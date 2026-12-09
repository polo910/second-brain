import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/memory_api.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';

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
        SnackBar(content: Text(l10n.settingsActionFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final facts = _facts;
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
              l10n.memoryIntro,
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
    );
  }
}
