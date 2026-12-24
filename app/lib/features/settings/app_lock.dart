import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/prefs.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';

/// Biometric (or device PIN) check behind an interface; tests use a fake.
abstract class Authenticator {
  /// The device has biometrics or a screen lock the app can use.
  Future<bool> available();
  Future<bool> authenticate(String reason);
}

class DeviceAuthenticator implements Authenticator {
  final _auth = LocalAuthentication();

  @override
  Future<bool> available() async {
    try {
      return await _auth.isDeviceSupported();
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      // Device PIN is allowed as a fallback: nobody gets locked out.
      return await _auth.authenticate(localizedReason: reason);
    } on Object {
      return false;
    }
  }
}

final authenticatorProvider = Provider<Authenticator>(
  (ref) => DeviceAuthenticator(),
);

/// The lock is a setting of this phone, not of the account (spec 13, etap 6):
/// kept in shared preferences.
class AppLockSetting extends AsyncNotifier<bool> {
  static const key = 'app_lock';

  @override
  FutureOr<bool> build() {
    // Read before the app starts (main.dart): known in the first frame.
    final prefs = ref.read(prefsProvider);
    return prefs == null ? _load() : prefs.getBool(key) ?? false;
  }

  Future<bool> _load() async =>
      (await SharedPreferences.getInstance()).getBool(key) ?? false;

  Future<void> set(bool on) async {
    await (await SharedPreferences.getInstance()).setBool(key, on);
    state = AsyncData(on);
  }
}

final appLockSettingProvider = AsyncNotifierProvider<AppLockSetting, bool>(
  AppLockSetting.new,
);

/// How long the app may stay in the background before it locks again.
const relockAfter = Duration(minutes: 5);

/// Time source for the gate (tests move it forward).
final lockClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Shows [child] only after a successful check when the lock is on: at
/// start and after more than 5 minutes in the background. Placed above the
/// navigator, so it covers every screen; what was open stays as it was.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  bool _unlocked = false;

  /// [child] was shown before; until then it is not even built.
  bool _opened = false;
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final now = ref.read(lockClockProvider)();
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _leftAt ??= now;
    } else if (state == AppLifecycleState.resumed) {
      final left = _leftAt;
      _leftAt = null;
      if (left != null && now.difference(left) >= relockAfter) {
        setState(() => _unlocked = false);
      }
    }
  }

  Future<void> _unlock() async {
    final reason = AppLocalizations.of(context).lockReason;
    final ok = await ref.read(authenticatorProvider).authenticate(reason);
    if (ok && mounted) setState(() => _unlocked = true);
  }

  @override
  Widget build(BuildContext context) {
    final setting = ref.watch(appLockSettingProvider);
    // Not read yet: nothing of the app may flash before the lock.
    if (setting.isLoading && !setting.hasValue && !setting.hasError) {
      return ColoredBox(color: AppColors.of(context).bg);
    }
    // While it is off the app is open; turning it on (after a check) does
    // not lock at once.
    if (!(setting.value ?? false)) _unlocked = true;
    if (_unlocked) _opened = true;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_opened)
          ExcludeFocus(
            excluding: !_unlocked,
            child: Offstage(offstage: !_unlocked, child: widget.child),
          ),
        if (!_unlocked) LockScreen(onUnlock: _unlock),
      ],
    );
  }
}

class LockScreen extends StatelessWidget {
  const LockScreen({super.key, required this.onUnlock});
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    return Scaffold(
      backgroundColor: tokens.bg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 48, color: tokens.textMuted),
                const SizedBox(height: 16),
                Text(
                  l10n.lockTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton(onPressed: onUnlock, child: Text(l10n.lockUnlock)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Settings switch: turning the lock on needs one successful check first.
class AppLockSwitch extends ConsumerWidget {
  const AppLockSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final on = ref.watch(appLockSettingProvider).value ?? false;
    return SwitchListTile(
      title: Text(l10n.lockSetting, style: text.bodyMedium),
      subtitle: Text(l10n.lockSettingHint, style: text.bodySmall),
      value: on,
      onChanged: (value) async {
        final setting = ref.read(appLockSettingProvider.notifier);
        if (!value) return setting.set(false);
        final auth = ref.read(authenticatorProvider);
        final messenger = ScaffoldMessenger.of(context);
        if (!await auth.available()) {
          messenger.showSnackBar(SnackBar(content: Text(l10n.lockUnavailable)));
          return;
        }
        if (await auth.authenticate(l10n.lockReason)) await setting.set(true);
      },
    );
  }
}
