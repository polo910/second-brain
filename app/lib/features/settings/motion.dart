import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/prefs.dart';
import '../../notifications/scheduler.dart' show exactAlarmsPrefKey;

/// An on/off setting of this phone, remembered in shared preferences
/// (like the app lock). Read at once when [prefsProvider] has them;
/// otherwise starts with [fallback] and switches to the saved value as
/// soon as it is read.
abstract class SavedSwitch extends Notifier<bool> {
  String get key;
  bool get fallback;

  bool _changed = false;

  @override
  bool build() {
    if (ref.read(prefsProvider) case final prefs?) {
      return prefs.getBool(key) ?? fallback;
    }
    unawaited(_load());
    return fallback;
  }

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getBool(key);
      // A change made while loading wins over the old saved value.
      if (saved != null && !_changed && ref.mounted) state = saved;
    } on Object {
      // No storage (e.g. in tests): keep the default.
    }
  }

  void set(bool value) {
    _changed = true;
    state = value;
    SharedPreferences.getInstance().then((p) => p.setBool(key, value)).ignore();
  }
}

/// "Ogranicz ruch" switch in the app settings.
class ReduceMotionSetting extends SavedSwitch {
  static const prefKey = 'reduce_motion';

  @override
  String get key => prefKey;

  @override
  bool get fallback => false;
}

final reduceMotionSettingProvider = NotifierProvider<ReduceMotionSetting, bool>(
  ReduceMotionSetting.new,
);

/// "Wibracje" switch in the app settings (spec 5.4): haptics can be
/// turned off. There are no sounds in the app.
class HapticsSetting extends SavedSwitch {
  static const prefKey = 'haptics';

  @override
  String get key => prefKey;

  @override
  bool get fallback => true;
}

final hapticsSettingProvider = NotifierProvider<HapticsSetting, bool>(
  HapticsSetting.new,
);

/// Reduce motion is on when the system asks for it or the user turned it
/// on in the app (spec 5.3): no physics, only short opacity transitions.
bool reduceMotionOf(BuildContext context, WidgetRef ref) =>
    MediaQuery.disableAnimationsOf(context) ||
    ref.watch(reduceMotionSettingProvider);

/// "Dokładne godziny" switch (spec 11, Android): off by default; when on,
/// reminders at a time the user gave exactly use exact alarms. Turning it
/// on asks the system first; denied → stays off.
class ExactAlarmsSetting extends SavedSwitch {
  static const prefKey = exactAlarmsPrefKey;

  @override
  String get key => prefKey;

  @override
  bool get fallback => false;
}

final exactAlarmsSettingProvider = NotifierProvider<ExactAlarmsSetting, bool>(
  ExactAlarmsSetting.new,
);
