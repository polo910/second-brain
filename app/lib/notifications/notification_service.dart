import 'dart:async';
import 'dart:convert';

import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Locale;

import '../data/app_config.dart';
import '../data/local_db.dart';
import '../l10n/app_localizations.dart';
import '../schedule/schedule.dart' show localDay;
import 'actions.dart';
import 'planner.dart';
import 'scheduler.dart';

String _hhmm(String? t, String fallback) =>
    (t == null || t.length < 5) ? fallback : t.substring(0, 5);

/// Live events for the planner; a broken `remind_days_before` keeps the
/// default days.
List<PlanEvent> planEvents(List<Event> events) => [
  for (final e in events)
    if (e.deletedAt == null)
      PlanEvent(
        id: e.id,
        title: e.title,
        date: e.date,
        time: e.time == null ? null : _hhmm(e.time, ''),
        yearly: e.yearly,
        daysBefore: _daysBefore(e.remindDaysBefore),
      ),
];

List<int> _daysBefore(String json) {
  try {
    return [...(jsonDecode(json) as List).cast<int>()];
  } on Object {
    return const [7, 1, 0];
  }
}

/// Planner input from the local database (spec 8.6: it works offline).
({PlannerProfile profile, List<PlanRoutine> routines, List<PlanTask> tasks})
plannerInput(
  Profile? p,
  List<Routine> routines,
  List<RoutineLog> logs,
  List<Item> items,
) {
  MainBlock? block;
  bool hide = false;
  try {
    final mb = p?.mainBlock == null ? null : jsonDecode(p!.mainBlock!);
    if (mb is Map) {
      block = MainBlock(
        days: [...(mb['days'] as List).cast<int>()],
        from: mb['from'] as String,
        to: mb['to'] as String,
      );
    }
    final s = jsonDecode(p?.settings ?? '{}');
    hide = s is Map && s['hide_notification_content'] == true;
  } on Object {
    // A malformed field must not stop reminders.
  }
  final profile = PlannerProfile(
    timezone: p?.timezone ?? 'Europe/Warsaw',
    rollover: _hhmm(p?.dayRollover, '04:00'),
    dayStart: _hhmm(p?.dayStart, '08:00'),
    eveningStart: _hhmm(p?.eveningStart, '19:30'),
    quietFrom: _hhmm(p?.quietFrom, '22:30'),
    quietTo: _hhmm(p?.quietTo, '07:30'),
    mainBlock: block,
    hideContent: hide,
  );
  final done = <String, Set<String>>{};
  for (final l in logs) {
    (done[l.routineId] ??= {}).add(l.doneOn);
  }
  return (
    profile: profile,
    routines: [
      for (final r in routines)
        if (r.active && r.deletedAt == null)
          PlanRoutine(
            id: r.id,
            title: r.title,
            scheduleKind: r.scheduleKind,
            startsOn: r.startsOn,
            rrule: r.rrule,
            timeOfDay: r.timeOfDay,
            nextDueOn: r.nextDueOn,
            doneDays: done[r.id] ?? const {},
          ),
    ],
    tasks: [
      for (final i in items)
        if (i.dueDate != null && i.doneAt == null && i.deletedAt == null)
          PlanTask(
            id: i.id,
            title: i.title,
            dueDate: i.dueDate!,
            dueTime: i.dueTime == null ? null : _hhmm(i.dueTime, ''),
            dueWindow: i.dueWindow,
          ),
    ],
  );
}

/// Keeps the system's local notifications in line with the local database:
/// re-plans on start, on resume and after data changes (spec 11). Asks for
/// permission only once there is something to remind about (10.6).
class NotificationService {
  NotificationService(
    this.db,
    this.scheduler,
    this.l10n,
    this.clock, {
    this.explain,
  });

  final LocalDb db;
  final NotificationScheduler scheduler;
  final AppLocalizations l10n;
  final DateTime Function() clock;

  /// Says in the app why permission is needed, naming the first thing to
  /// remind about (10.6), before the system dialog. Not called when
  /// notifications are already allowed.
  final Future<void> Function(String title)? explain;
  bool _askedThisSession = false;
  bool _allowed = false;

  Future<void> _last = Future.value();

  /// Plans everything again; returns what was scheduled. Calls (start,
  /// resume, data changes) run one after another, so two `replaceAll`
  /// never interleave.
  Future<List<Planned>> refresh() {
    final run = _last.then((_) => _refresh());
    _last = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  Future<List<Planned>> _refresh() async {
    final profile = await db.select(db.profiles).getSingleOrNull();
    final routines = await db.select(db.routines).get();
    final items = await db.select(db.items).get();
    final events = planEvents(await db.select(db.events).get());
    final input = plannerInput(
      profile,
      routines,
      await db.select(db.routineLogs).get(),
      items,
    );
    final planned = plan(
      profile: input.profile,
      routines: input.routines,
      tasks: input.tasks,
      events: db.plansEventReminders ? events : const [],
      now: clock(),
      l10n: l10n,
    );
    if (planned.isNotEmpty && !_allowed && !_askedThisSession) {
      _askedThisSession = true;
      _allowed = await scheduler.hasPermission();
      if (!_allowed) {
        final first = planned.first.refs.first;
        final title = [
          for (final r in routines)
            if (r.id == first) r.title,
          for (final i in items)
            if (i.id == first) i.title,
          for (final e in events)
            if (e.id == first) e.title,
        ].firstOrNull;
        if (title != null) await explain?.call(title);
        _allowed = await scheduler.requestPermission();
      }
    }
    final today = localDay(
      clock(),
      input.profile.timezone,
      rollover: input.profile.rollover,
    );
    await scheduler.replaceAll(
      planned,
      input.profile.timezone,
      // Done, deleted or moved to another day: no snoozed reminder either.
      open: {
        for (final t in input.tasks)
          if (t.dueDate.compareTo(today) <= 0) t.id,
        for (final r in input.routines)
          if (!r.doneDays.contains(today)) r.id,
        for (final e in events) e.id,
      },
    );
    return planned;
  }

  /// Re-plans whenever routines, logs, items or the profile change
  /// (debounced, a burst of sync rows plans once).
  /// Cancelling the subscription also drops a pending re-plan.
  StreamSubscription<void> watch({
    Duration debounce = const Duration(seconds: 2),
  }) {
    Timer? timer;
    StreamSubscription<void>? source;
    late final StreamController<void> out;
    out = StreamController<void>(
      onListen: () {
        source = db.watchSources().listen((_) {
          timer?.cancel();
          timer = Timer(debounce, () => unawaited(refresh()));
        }, onDone: out.close);
      },
      onCancel: () {
        timer?.cancel();
        return source?.cancel();
      },
    );
    return out.stream.listen(null);
  }
}

/// A reminder button tapped while the app runs: the app's own database.
Future<void> handleAction(
  LocalDb db,
  NotificationScheduler scheduler,
  NotificationResponse r,
  DateTime Function() clock,
) async {
  final action = r.actionId;
  if (action == null) return; // a tap on the notification just opens the app
  final p = decodePayload(r.payload);
  await NotificationActions(
    db,
    scheduler,
    clock,
  ).handle(action, p.refs, title: p.title, body: p.body);
}

/// A reminder button tapped while the app is closed (spec 11): opens the
/// database in the background isolate, saves to it and the outbox, plans
/// again. Sync sends the change when the app next runs.
@pragma('vm:entry-point')
Future<void> notificationActionInBackground(NotificationResponse r) async {
  DartPluginRegistrant.ensureInitialized();
  final db = openDbFor(AppConfig.fromEnvironment().mode);
  try {
    final scheduler = LocalNotificationScheduler();
    await handleAction(db, scheduler, r, DateTime.now);
    await NotificationService(
      db,
      scheduler,
      lookupAppLocalizations(const Locale('pl')),
      DateTime.now,
    ).refresh();
  } finally {
    await db.close();
  }
}

/// The system scheduler; overridden with a fake in tests.
final notificationSchedulerProvider = Provider<NotificationScheduler>((ref) {
  late final LocalNotificationScheduler scheduler;
  scheduler = LocalNotificationScheduler(
    onAction: (r) async {
      final db = ref.read(localDbProvider);
      if (db != null) await handleAction(db, scheduler, r, DateTime.now);
    },
    onBackgroundAction: notificationActionInBackground,
  );
  return scheduler;
});
