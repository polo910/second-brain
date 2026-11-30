import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../schedule/schedule.dart' show location;
import 'planner.dart';

/// The system side of local notifications, behind an interface so tests
/// (and demo mode) use a fake.
abstract class NotificationScheduler {
  /// Replaces every planned notification with [planned].
  Future<void> replaceAll(List<Planned> planned, String timezone);

  /// Asks for permission (Android 13+, iOS). True when allowed.
  Future<bool> requestPermission();
}

/// flutter_local_notifications: inexact alarms on Android (spec 11: exact
/// alarms are off by default from Android 14), payload = ids for actions.
class LocalNotificationScheduler implements NotificationScheduler {
  LocalNotificationScheduler([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const _channel = AndroidNotificationDetails(
    'reminders',
    'Przypomnienia',
    channelDescription: 'Rutyny i zadania z terminem',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  Future<void> _init() async {
    if (_ready) return;
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          // Asked later, after the first routine or date (spec 10.6).
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  @override
  Future<void> replaceAll(List<Planned> planned, String timezone) async {
    await _init();
    await _plugin.cancelAll();
    final loc = location(timezone);
    for (final p in planned) {
      await _plugin.zonedSchedule(
        p.id,
        p.title,
        p.body,
        tz.TZDateTime.from(p.at, loc),
        const NotificationDetails(
          android: _channel,
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: p.refs.join(','),
      );
    }
  }

  @override
  Future<bool> requestPermission() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }
}
