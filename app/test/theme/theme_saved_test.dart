import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/prefs.dart';
import 'package:second_brain/features/settings/motion.dart';
import 'package:second_brain/theme/app_theme.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Spec 6: the picked theme stays after a restart.
void main() {
  test('a picked theme is saved and read back by a new start', () async {
    SharedPreferences.setMockInitialValues({});
    final first = ProviderContainer();
    first.read(themeChoiceProvider);
    await pumpEventQueue();
    first
        .read(themeChoiceProvider.notifier)
        .select(const FixedTheme(AppThemeId.dark));
    await pumpEventQueue();
    first.dispose();

    final second = ProviderContainer();
    addTearDown(second.dispose);
    second.read(themeChoiceProvider);
    await pumpEventQueue();
    expect(second.read(themeChoiceProvider), const FixedTheme(AppThemeId.dark));
  });

  test('"według systemu" is remembered too', () async {
    SharedPreferences.setMockInitialValues({});
    final first = ProviderContainer();
    first.read(themeChoiceProvider.notifier).select(const FollowSystem());
    await pumpEventQueue();
    first.dispose();
    final second = ProviderContainer();
    addTearDown(second.dispose);
    second.read(themeChoiceProvider);
    await pumpEventQueue();
    expect(second.read(themeChoiceProvider), const FollowSystem());
  });

  test('read at start: the first value is already the saved one', () async {
    SharedPreferences.setMockInitialValues({
      ThemeChoiceNotifier.prefKey: 'warm',
      ReduceMotionSetting.prefKey: true,
      HapticsSetting.prefKey: false,
    });
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [prefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(c.dispose);
    expect(c.read(themeChoiceProvider), const FixedTheme(AppThemeId.warm));
    expect(c.read(reduceMotionSettingProvider), isTrue);
    expect(c.read(hapticsSettingProvider), isFalse);
  });

  test('unknown or missing value: Powder', () {
    expect(
      ThemeChoiceNotifier.parse(null),
      const FixedTheme(AppThemeId.powder),
    );
    expect(
      ThemeChoiceNotifier.parse('neon'),
      const FixedTheme(AppThemeId.powder),
    );
    for (final id in AppThemeId.values) {
      final c = FixedTheme(id);
      expect(ThemeChoiceNotifier.parse(ThemeChoiceNotifier.encode(c)), c);
    }
  });
}
