import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../l10n/app_localizations.dart';
import '../schedule/schedule.dart' show location;
import 'actions.dart';
import 'planner.dart';

/// Called when a reminder button is tapped (spec 11). Set by the app; the
/// background entry point below opens its own database.
typedef ActionHandler = Future<void> Function(NotificationResponse response);

/// The system side of local notifications, behind an interface so tests
/// (and demo mode) use a fake.
abstract class NotificationScheduler {
  /// Replaces every planned notification with [planned]; snoozed one-off
  /// reminders ("Za godzinę", "Jutro") stay while one of their things is in
  /// [open] (null: all stay).
  Future<void> replaceAll(
    List<Planned> planned,
    String timezone, {
    Set<String>? open,
  });

  /// One extra reminder, e.g. after "Za godzinę" (spec 11).
  Future<void> scheduleOne(Planned planned, String timezone);

  /// Removes everything, also snoozed reminders (all data was deleted).
  Future<void> cancelAll();

  /// Asks for permission (Android 13+, iOS). True when allowed.
  Future<bool> requestPermission();

  /// Whether notifications are already allowed, without asking.
  Future<bool> hasPermission();

  /// Asks for exact alarms (Android 14+ settings screen). True when allowed.
  Future<bool> requestExactAlarms();
}

/// Shared-preferences key of the "Dokładne godziny" switch. Read by the
/// scheduler itself, so the background action handler follows it too.
const exactAlarmsPrefKey = 'exact_alarms';

/// Inexact by default (spec 11); exact only for a time the user gave
/// exactly, and only when they turned exact alarms on.
AndroidScheduleMode scheduleModeFor(Planned p, {required bool exactOn}) =>
    p.exact && exactOn
    ? AndroidScheduleMode.exactAllowWhileIdle
    : AndroidScheduleMode.inexactAllowWhileIdle;

/// flutter_local_notifications: inexact alarms on Android (spec 11: exact
/// alarms are off by default from Android 14), payload = ids for actions.
class LocalNotificationScheduler implements NotificationScheduler {
  LocalNotificationScheduler({
    FlutterLocalNotificationsPlugin? plugin,
    this.onAction,
    this.onBackgroundAction,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final ActionHandler? onAction;

  /// Must be a top-level function marked `@pragma('vm:entry-point')`.
  final void Function(NotificationResponse)? onBackgroundAction;
  bool _ready = false;
  static const _category = 'reminder';

  static final _l10n = lookupAppLocalizations(const Locale('pl'));

  static NotificationDetails get _details => NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      _l10n.notifChannel,
      actions: [
        AndroidNotificationAction(actionDone, _l10n.notifActionDone),
        AndroidNotificationAction(actionLater, _l10n.notifActionLater),
        AndroidNotificationAction(actionTomorrow, _l10n.notifActionTomorrow),
      ],
    ),
    iOS: const DarwinNotificationDetails(categoryIdentifier: _category),
  );

  Future<void> _init() async {
    if (_ready) return;
    await _plugin.initialize(
      InitializationSettings(
        android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          // Asked later, after the first routine or date (spec 10.6).
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          notificationCategories: [
            DarwinNotificationCategory(
              _category,
              actions: [
                DarwinNotificationAction.plain(
                  actionDone,
                  _l10n.notifActionDone,
                ),
                DarwinNotificationAction.plain(
                  actionLater,
                  _l10n.notifActionLater,
                ),
                DarwinNotificationAction.plain(
                  actionTomorrow,
                  _l10n.notifActionTomorrow,
                ),
              ],
            ),
          ],
        ),
      ),
      onDidReceiveNotificationResponse: (r) => onAction?.call(r),
      onDidReceiveBackgroundNotificationResponse: onBackgroundAction,
    );
    _ready = true;
  }

  Future<bool> _exactOn() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(
            exactAlarmsPrefKey,
          ) ??
          false;
    } on Object {
      return false;
    }
  }

  Future<void> _schedule(
    Planned p,
    tz.Location loc,
    String payload, {
    bool exactOn = false,
  }) => _plugin.zonedSchedule(
    p.id,
    p.title,
    p.body,
    tz.TZDateTime.from(p.at, loc),
    _details,
    androidScheduleMode: scheduleModeFor(p, exactOn: exactOn),
    payload: payload,
  );

  @override
  Future<void> replaceAll(
    List<Planned> planned,
    String timezone, {
    Set<String>? open,
  }) async {
    await _init();
    for (final pending in await _plugin.pendingNotificationRequests()) {
      final p = decodePayload(pending.payload);
      if (p.snooze && (open == null || p.refs.any(open.contains))) continue;
      await _plugin.cancel(pending.id);
    }
    final loc = location(timezone);
    final exactOn = await _exactOn();
    // The permission dialog may have waited for minutes since the plan was
    // made; the plugin refuses a time that has passed, and that must not
    // stop the later reminders.
    final soonest = DateTime.now().add(const Duration(seconds: 1));
    for (final p in planned) {
      if (p.at.isBefore(soonest)) continue;
      try {
        await _schedule(p, loc, encodePayload(p), exactOn: exactOn);
      } on PlatformException {
        if (!exactOn || !p.exact) rethrow;
        // Exact alarms were taken back in system settings: better a few
        // minutes late than never.
        await _schedule(p, loc, encodePayload(p));
      }
    }
  }

  @override
  Future<void> scheduleOne(Planned planned, String timezone) async {
    await _init();
    await _schedule(
      planned,
      location(timezone),
      encodePayload(planned, snooze: true),
    );
  }

  @override
  Future<void> cancelAll() async {
    await _init();
    await _plugin.cancelAll();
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

  @override
  Future<bool> hasPermission() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.areNotificationsEnabled() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return (await ios?.checkPermissions())?.isEnabled ?? false;
  }

  @override
  Future<bool> requestExactAlarms() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return false;
    if (await android.canScheduleExactNotifications() ?? false) return true;
    return await android.requestExactAlarmsPermission() ?? false;
  }
}
