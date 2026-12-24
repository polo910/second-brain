import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/notifications/actions.dart';
import 'package:second_brain/notifications/planner.dart';
import 'package:second_brain/notifications/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

/// Records what the scheduler asks of the system plugin.
class FakePlugin extends Fake implements FlutterLocalNotificationsPlugin {
  FakePlugin(this.pending);

  final List<PendingNotificationRequest> pending;
  int initCalls = 0;

  /// Android took the exact-alarm permission back.
  var exactRefused = false;
  final cancelled = <int>[];
  final scheduled =
      <
        ({int id, tz.TZDateTime at, AndroidScheduleMode mode, String? payload})
      >[];

  @override
  Future<bool?> initialize(
    InitializationSettings initializationSettings, {
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async {
    initCalls++;
    return true;
  }

  @override
  Future<List<PendingNotificationRequest>>
  pendingNotificationRequests() async => pending;

  @override
  Future<void> cancel(int id, {String? tag}) async => cancelled.add(id);

  @override
  Future<void> zonedSchedule(
    int id,
    String? title,
    String? body,
    tz.TZDateTime scheduledDate,
    NotificationDetails notificationDetails, {
    required AndroidScheduleMode androidScheduleMode,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    // Same check as in the plugin.
    if (scheduledDate.isBefore(DateTime.now())) {
      throw ArgumentError.value(scheduledDate, 'scheduledDate', 'in the past');
    }
    if (exactRefused &&
        androidScheduleMode == AndroidScheduleMode.exactAllowWhileIdle) {
      throw PlatformException(code: 'exact_alarms_not_permitted');
    }
    scheduled.add((
      id: id,
      at: scheduledDate,
      mode: androidScheduleMode,
      payload: payload,
    ));
  }

  @override
  T? resolvePlatformSpecificImplementation<
    T extends FlutterLocalNotificationsPlatform
  >() => null;
}

Planned planned(int id, {bool exact = false, DateTime? at}) => Planned(
  id: id,
  at: at ?? DateTime.utc(2096, 12, 9, 19),
  title: 'Mycie włosów',
  body: null,
  refs: ['r$id'],
  exact: exact,
);

PendingNotificationRequest pendingOf(int id, {bool snooze = false}) =>
    PendingNotificationRequest(
      id,
      'x',
      null,
      encodePayload(planned(id), snooze: snooze),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('replaceAll keeps snoozed reminders and replaces the rest', () async {
    final plugin = FakePlugin([
      pendingOf(1),
      pendingOf(2, snooze: true),
      pendingOf(3),
    ]);
    final s = LocalNotificationScheduler(plugin: plugin);

    await s.replaceAll([planned(10), planned(11)], 'Europe/Warsaw');

    expect(plugin.cancelled, [1, 3]);
    expect(plugin.scheduled.map((e) => e.id), [10, 11]);
    // 19:00 UTC is 20:00 in Warsaw in December.
    expect(plugin.scheduled.first.at.hour, 20);
    expect(plugin.scheduled.first.at.location.name, 'Europe/Warsaw');
    final payload = decodePayload(plugin.scheduled.first.payload);
    expect(payload.refs, ['r10']);
    expect(payload.snooze, isFalse);
  });

  test('a snoozed reminder of something no longer open goes away', () async {
    final plugin = FakePlugin([
      pendingOf(1, snooze: true),
      pendingOf(2, snooze: true),
    ]);
    await LocalNotificationScheduler(plugin: plugin)
        .replaceAll([], 'UTC', open: {'r2'});
    expect(plugin.cancelled, [1]);
  });

  test('a pending reminder with a broken payload is replaced too', () async {
    final plugin = FakePlugin([
      const PendingNotificationRequest(5, 'x', null, '{'),
    ]);
    await LocalNotificationScheduler(plugin: plugin).replaceAll([], 'UTC');
    expect(plugin.cancelled, [5]);
  });

  test('exact alarms only for an exact time with the switch on', () async {
    var plugin = FakePlugin([]);
    await LocalNotificationScheduler(plugin: plugin)
        .replaceAll([planned(1, exact: true), planned(2)], 'UTC');
    expect(plugin.scheduled.map((e) => e.mode), [
      AndroidScheduleMode.inexactAllowWhileIdle,
      AndroidScheduleMode.inexactAllowWhileIdle,
    ]);

    SharedPreferences.setMockInitialValues({exactAlarmsPrefKey: true});
    plugin = FakePlugin([]);
    await LocalNotificationScheduler(plugin: plugin)
        .replaceAll([planned(1, exact: true), planned(2)], 'UTC');
    expect(plugin.scheduled.map((e) => e.mode), [
      AndroidScheduleMode.exactAllowWhileIdle,
      AndroidScheduleMode.inexactAllowWhileIdle,
    ]);
  });

  test(
    'a time that has just passed does not stop the later reminders',
    () async {
      final plugin = FakePlugin([]);
      await LocalNotificationScheduler(plugin: plugin).replaceAll([
        planned(1, at: DateTime.now().subtract(const Duration(seconds: 5))),
        planned(2),
      ], 'UTC');
      expect(plugin.scheduled.map((e) => e.id), [2]);
    },
  );

  test('exact alarms taken back in system settings: reminders still come, '
      'inexact', () async {
    SharedPreferences.setMockInitialValues({exactAlarmsPrefKey: true});
    final plugin = FakePlugin([])..exactRefused = true;
    await LocalNotificationScheduler(plugin: plugin)
        .replaceAll([planned(1, exact: true), planned(2)], 'UTC');
    expect(plugin.scheduled.map((e) => (e.id, e.mode)), [
      (1, AndroidScheduleMode.inexactAllowWhileIdle),
      (2, AndroidScheduleMode.inexactAllowWhileIdle),
    ]);
  });

  test('scheduleOne marks the reminder as snoozed and keeps others', () async {
    final plugin = FakePlugin([pendingOf(1)]);
    final s = LocalNotificationScheduler(plugin: plugin);

    await s.scheduleOne(planned(7), 'Europe/Warsaw');

    expect(plugin.cancelled, isEmpty);
    expect(plugin.scheduled.single.id, 7);
    expect(decodePayload(plugin.scheduled.single.payload).snooze, isTrue);
  });

  test('the plugin is initialised once', () async {
    final plugin = FakePlugin([]);
    final s = LocalNotificationScheduler(plugin: plugin);
    await s.replaceAll([], 'UTC');
    await s.scheduleOne(planned(1), 'UTC');
    expect(plugin.initCalls, 1);
  });

  test('without a platform implementation permissions are refused', () async {
    final s = LocalNotificationScheduler(plugin: FakePlugin([]));
    expect(await s.requestPermission(), isFalse);
    expect(await s.hasPermission(), isFalse);
    expect(await s.requestExactAlarms(), isFalse);
  });
}
