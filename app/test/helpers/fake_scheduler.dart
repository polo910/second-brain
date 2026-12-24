import 'package:second_brain/notifications/planner.dart';
import 'package:second_brain/notifications/scheduler.dart';

/// Records what would be handed to the system.
class FakeScheduler implements NotificationScheduler {
  final batches = <List<Planned>>[];
  final extra = <Planned>[];
  var permissionAsks = 0;

  /// Already allowed before any ask (e.g. granted in an earlier session).
  var granted = false;
  var allow = true;
  var exactAsks = 0;
  var allowExact = true;

  @override
  Future<void> replaceAll(
    List<Planned> planned,
    String timezone, {
    Set<String>? open,
  }) async {
    batches.add(planned);
    this.open = open;
  }

  /// What the last plan says is still open (snoozed reminders of the rest
  /// go away).
  Set<String>? open;

  @override
  Future<void> scheduleOne(Planned planned, String timezone) async =>
      extra.add(planned);

  @override
  Future<void> cancelAll() async => cancelled++;
  var cancelled = 0;

  @override
  Future<bool> requestPermission() async {
    permissionAsks++;
    return allow;
  }

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<bool> requestExactAlarms() async {
    exactAsks++;
    return allowExact;
  }
}
