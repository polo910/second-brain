import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/local_import.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';

/// After signing in, when the phone still has data from local mode: move
/// it to the account? Also opened from Settings.
class LocalImportScreen extends ConsumerStatefulWidget {
  const LocalImportScreen({super.key, this.onDone});

  /// Called after either choice (Settings closes the screen).
  final VoidCallback? onDone;

  @override
  ConsumerState<LocalImportScreen> createState() => _LocalImportScreenState();
}

class _LocalImportScreenState extends ConsumerState<LocalImportScreen> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref.read(localImportProvider.notifier).start();
      widget.onDone?.call();
    } on Object catch (e) {
      debugPrint('local import failed: ${e.runtimeType}');
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _later() async {
    await ref.read(localImportProvider.notifier).later();
    widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final count = ref.watch(localImportProvider).value?.count ?? 0;
    return Scaffold(
      backgroundColor: tokens.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
          children: [
            Text(l10n.importTitle, style: text.headlineSmall),
            const SizedBox(height: 12),
            Text(l10n.importBody(count), style: text.bodyMedium),
            const SizedBox(height: 12),
            Text(
              l10n.importFactsNote,
              style: text.bodyMedium!.copyWith(color: tokens.textMuted),
            ),
            if (_failed) ...[
              const SizedBox(height: 12),
              Text(
                l10n.importFailed,
                style: text.bodyMedium!.copyWith(color: tokens.accentStrong),
              ),
            ],
            const SizedBox(height: 32),
            FilledButton(
              onPressed: _busy ? null : _start,
              child: Text(l10n.importStart),
            ),
            TextButton(
              onPressed: _busy ? null : _later,
              child: Text(l10n.importLater),
            ),
          ],
        ),
      ),
    );
  }
}

/// Settings entry while there is something to move; otherwise nothing.
class LocalImportTile extends ConsumerWidget {
  const LocalImportTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if ((ref.watch(localImportProvider).value?.count ?? 0) == 0) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return ListTile(
      title: Text(l10n.importSetting, style: text.bodyMedium),
      subtitle: Text(l10n.importSettingHint, style: text.bodySmall),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) =>
              LocalImportScreen(onDone: () => Navigator.of(context).pop()),
        ),
      ),
    );
  }
}
