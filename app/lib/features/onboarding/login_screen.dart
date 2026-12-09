import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Sign-in (spec 8.1): e-mail with a 6-digit code, Google, Apple (iOS).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.showApple});

  /// Defaults to iOS only; Apple requires it there when Google is offered.
  final bool? showApple;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  String? _sentTo;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  AuthService get _auth => ref.read(authServiceProvider)!;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on Object catch (e) {
      // Logs carry no personal data (spec 12): only the error type.
      debugPrint('sign-in failed: ${e.runtimeType}');
      if (mounted) {
        setState(() => _error = AppLocalizations.of(context).loginError);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _sendCode() {
    final l10n = AppLocalizations.of(context);
    final email = _email.text.trim();
    if (!_emailPattern.hasMatch(email)) {
      setState(() => _error = l10n.loginInvalidEmail);
      return;
    }
    unawaited(
      _run(() async {
        await _auth.sendEmailCode(email);
        if (mounted) setState(() => _sentTo = email);
      }),
    );
  }

  void _verify() =>
      _run(() => _auth.verifyEmailCode(_sentTo!, _code.text.trim()));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final config = ref.watch(appConfigProvider);
    final showApple =
        widget.showApple ?? defaultTargetPlatform == TargetPlatform.iOS;
    final sentTo = _sentTo;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
          children: [
            Text(l10n.loginTitle, style: textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              l10n.loginSubtitle,
              style: textTheme.bodyMedium!.copyWith(color: tokens.textMuted),
            ),
            const SizedBox(height: 32),
            if (sentTo == null) ...[
              TextField(
                key: const Key('email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(labelText: l10n.loginEmailLabel),
                onSubmitted: (_) => _sendCode(),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _sendCode,
                child: Text(l10n.loginSendCode),
              ),
            ] else ...[
              Text(l10n.loginCodeSent(sentTo), style: textTheme.bodyMedium),
              const SizedBox(height: 12),
              TextField(
                key: const Key('code'),
                controller: _code,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                decoration: InputDecoration(labelText: l10n.loginCodeLabel),
                onSubmitted: (_) => _verify(),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _verify,
                child: Text(l10n.loginVerify),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _sentTo = null;
                        _code.clear();
                      }),
                child: Text(l10n.loginChangeEmail),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                key: const Key('login-error'),
                style: textTheme.bodyMedium!.copyWith(
                  color: tokens.accentStrong,
                ),
              ),
            ],
            if (config.hasGoogle || showApple) ...[
              const SizedBox(height: 24),
              Center(child: Text(l10n.loginOr, style: textTheme.bodySmall)),
              const SizedBox(height: 12),
            ],
            if (config.hasGoogle)
              OutlinedButton(
                onPressed: _busy ? null : () => _run(_auth.signInWithGoogle),
                child: Text(l10n.loginGoogle),
              ),
            if (showApple) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy ? null : () => _run(_auth.signInWithApple),
                child: Text(l10n.loginApple),
              ),
            ],
            const SizedBox(height: 32),
            Text(
              l10n.loginAdultNote,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
