import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// "Ogranicz ruch" switch in the app settings (kept in memory for now).
class ReduceMotionSetting extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final reduceMotionSettingProvider = NotifierProvider<ReduceMotionSetting, bool>(
  ReduceMotionSetting.new,
);

/// "Wibracje" switch in the app settings (spec 5.4): haptics can be
/// turned off. There are no sounds in the app.
class HapticsSetting extends Notifier<bool> {
  @override
  bool build() => true;

  void set(bool value) => state = value;
}

final hapticsSettingProvider = NotifierProvider<HapticsSetting, bool>(
  HapticsSetting.new,
);

/// Reduce motion is on when the system asks for it or the user turned it
/// on in the app (spec 5.3): no physics, only short opacity transitions.
bool reduceMotionOf(BuildContext context, WidgetRef ref) =>
    MediaQuery.disableAnimationsOf(context) ||
    ref.watch(reduceMotionSettingProvider);
