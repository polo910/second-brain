import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/features/settings/exact_alarms_switch.dart';
import 'package:second_brain/features/settings/motion.dart';
import 'package:second_brain/notifications/notification_service.dart';
import 'package:second_brain/notifications/planner.dart';
import 'package:second_brain/notifications/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_scheduler.dart';
import '../../helpers/local_mode.dart';
import '../../helpers/pump_app.dart';

Planned planned({required bool exact}) => Planned(
  id: 1,
  at: DateTime.utc(2026, 12, 1, 22),
  title: 'Wyjąć pranie',
  body: null,
  refs: const ['i1'],
  exact: exact,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('exact alarms only for a time given exactly, and only when on', () {
    expect(
      scheduleModeFor(planned(exact: true), exactOn: true),
      AndroidScheduleMode.exactAllowWhileIdle,
    );
    for (final (exact, on) in [(true, false), (false, true), (false, false)]) {
      expect(
        scheduleModeFor(planned(exact: exact), exactOn: on),
        AndroidScheduleMode.inexactAllowWhileIdle,
        reason: 'exact $exact, on $on',
      );
    }
    expect(ExactAlarmsSetting.prefKey, exactAlarmsPrefKey);
  });

  Future<(FakeScheduler, ProviderContainer)> pumpSwitch(
    WidgetTester tester, {
    bool allow = true,
  }) async {
    final fake = FakeScheduler()..allowExact = allow;
    await pumpThemed(
      tester,
      const Scaffold(body: ExactAlarmsSwitch()),
      overrides: [notificationSchedulerProvider.overrideWithValue(fake)],
    );
    return (
      fake,
      ProviderScope.containerOf(tester.element(find.byType(Scaffold))),
    );
  }

  testWidgets('switching it plans the reminders again', (tester) async {
    final db = memoryOnDeviceDb();
    await pumpThemed(
      tester,
      const Scaffold(body: ExactAlarmsSwitch()),
      overrides: [
        notificationSchedulerProvider.overrideWithValue(FakeScheduler()),
        localDbProvider.overrideWithValue(db),
      ],
    );
    var changes = 0;
    final sub = db.watchSources().listen((_) => changes++);
    await tester.tap(find.byType(SwitchListTile));
    await settle(tester);
    expect(changes, 1);
    await tester.tap(find.byType(SwitchListTile));
    await settle(tester);
    expect(changes, 2);
    unawaited(sub.cancel());
    await tester.pump(const Duration(seconds: 1));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('off by default; on after the system allows it', (tester) async {
    final (fake, c) = await pumpSwitch(tester);
    expect(c.read(exactAlarmsSettingProvider), isFalse);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(fake.exactAsks, 1);
    expect(c.read(exactAlarmsSettingProvider), isTrue);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(c.read(exactAlarmsSettingProvider), isFalse);
    expect(fake.exactAsks, 1, reason: 'turning off asks nothing');
  });

  testWidgets('denied by the system: stays off', (tester) async {
    final (fake, c) = await pumpSwitch(tester, allow: false);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(fake.exactAsks, 1);
    expect(c.read(exactAlarmsSettingProvider), isFalse);
  });

  testWidgets('not shown on iOS', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await pumpSwitch(tester);
    expect(find.byType(Switch), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });
}
