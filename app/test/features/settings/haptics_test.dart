import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/settings/motion.dart';
import 'package:second_brain/features/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

/// Haptic calls sent to the platform during the test.
List<String> recordHaptics(WidgetTester tester) {
  final calls = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        calls.add(call.arguments as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return calls;
}

Future<ProviderContainer> pumpDashboard(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpThemed(
    tester,
    const DashboardScreen(),
    overrides: [
      clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
    ],
  );
  return ProviderScope.containerOf(
    tester.element(find.byType(DashboardScreen)),
  );
}

/// Taps a tile, then picks it up and drops it.
Future<void> tapAndDrag(WidgetTester tester) async {
  await tester.tap(find.text('Siłownia'));
  await settle(tester);
  Navigator.of(tester.element(find.text('Siłownia').first)).pop();
  await settle(tester);
  final gesture = await tester.startGesture(
    tester.getCenter(find.text('Siłownia')),
  );
  await tester.pump(const Duration(milliseconds: 500));
  await gesture.moveBy(const Offset(0, 40));
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
  await settle(tester);
}

void main() {
  // Saved settings must not leak between tests (any order passes).
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('haptics on tap, pick up and drop by default', (tester) async {
    final calls = recordHaptics(tester);
    await pumpDashboard(tester);
    await tapAndDrag(tester);
    expect(calls, contains('HapticFeedbackType.lightImpact'));
    expect(calls, contains('HapticFeedbackType.selectionClick'));
  });

  testWidgets('"Wibracje" off: no haptics at all (spec 5.4)', (tester) async {
    final calls = recordHaptics(tester);
    final c = await pumpDashboard(tester);
    c.read(hapticsSettingProvider.notifier).set(false);
    await tester.pump();
    await tapAndDrag(tester);
    expect(calls, isEmpty);
  });

  testWidgets('settings has the "Wibracje" switch', (tester) async {
    await pumpThemed(tester, const SettingsScreen());
    final c = ProviderScope.containerOf(
      tester.element(find.byType(SettingsScreen)),
    );
    expect(c.read(hapticsSettingProvider), isTrue);
    await tester.tap(find.text('Wibracje'));
    await tester.pump();
    expect(c.read(hapticsSettingProvider), isFalse);
  });

  group('remembered after restart', () {
    test('saved values are read back', () async {
      SharedPreferences.setMockInitialValues({
        ReduceMotionSetting.prefKey: true,
        HapticsSetting.prefKey: false,
      });
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(reduceMotionSettingProvider), isFalse);
      expect(c.read(hapticsSettingProvider), isTrue);
      await pumpEventQueue();
      expect(c.read(reduceMotionSettingProvider), isTrue);
      expect(c.read(hapticsSettingProvider), isFalse);
    });

    test('a change is saved and survives a new container', () async {
      SharedPreferences.setMockInitialValues({});
      final first = ProviderContainer();
      first.read(hapticsSettingProvider);
      first.read(reduceMotionSettingProvider);
      await pumpEventQueue();
      first.read(hapticsSettingProvider.notifier).set(false);
      first.read(reduceMotionSettingProvider.notifier).set(true);
      await pumpEventQueue();
      first.dispose();

      final second = ProviderContainer();
      addTearDown(second.dispose);
      second.read(hapticsSettingProvider);
      second.read(reduceMotionSettingProvider);
      await pumpEventQueue();
      expect(second.read(hapticsSettingProvider), isFalse);
      expect(second.read(reduceMotionSettingProvider), isTrue);
    });

    test('a change made while loading is not overwritten', () async {
      SharedPreferences.setMockInitialValues({HapticsSetting.prefKey: true});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(hapticsSettingProvider.notifier).set(false);
      await pumpEventQueue();
      expect(c.read(hapticsSettingProvider), isFalse);
    });
  });
}
