import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/speech.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';

/// Own microphone button (spec 13, etap 6): speech goes into [controller]
/// after what is already typed; the user still taps send.
class MicButton extends ConsumerStatefulWidget {
  const MicButton({super.key, required this.controller});
  final TextEditingController controller;

  @override
  ConsumerState<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends ConsumerState<MicButton> {
  bool _listening = false;
  String _before = '';

  Future<void> _toggle() async {
    final speech = ref.read(speechInputProvider);
    if (_listening) {
      await speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    _before = widget.controller.text.trimRight();
    setState(() => _listening = true);
    final ok = await speech.start((text, isFinal) {
      if (!mounted) return;
      final joined = [
        _before,
        text.trim(),
      ].where((t) => t.isNotEmpty).join(' ');
      widget.controller.value = TextEditingValue(
        text: joined,
        selection: TextSelection.collapsed(offset: joined.length),
      );
      if (isFinal) setState(() => _listening = false);
    });
    if (!ok && mounted) {
      setState(() => _listening = false);
      messenger.showSnackBar(SnackBar(content: Text(l10n.micUnavailable)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    return IconButton(
      tooltip: _listening ? l10n.micStop : l10n.micStart,
      onPressed: _toggle,
      icon: Icon(
        _listening ? Icons.stop_circle_outlined : Icons.mic_none,
        color: _listening ? tokens.accentStrong : tokens.textMuted,
      ),
    );
  }
}
