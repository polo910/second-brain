import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../schedule/schedule.dart' show location;
import 'local_db.dart';

/// The device's IANA time zone ("Europe/Warsaw"). Dart only knows the
/// abbreviation ("CET"), so the name comes from the platform.
abstract class DeviceTimezone {
  /// Null when unknown (no platform code, e.g. in tests).
  Future<String?> current();
}

/// Asks the host app over a method channel (`MainActivity.kt`,
/// `AppDelegate.swift`).
class PlatformDeviceTimezone implements DeviceTimezone {
  static const _channel = MethodChannel('second_brain/timezone');

  @override
  Future<String?> current() async {
    try {
      return await _channel.invokeMethod<String>('current');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}

final deviceTimezoneProvider = Provider<DeviceTimezone>(
  (ref) => PlatformDeviceTimezone(),
);

/// Spec 8.6: on start, compares the device's zone with `profiles.timezone`;
/// on a difference (travel) updates the profile locally and in the outbox.
/// Returns true when it changed, so the caller re-plans notifications.
/// An unknown or unrecognised zone changes nothing.
Future<bool> syncTimezone(
  LocalDb db,
  String userId,
  DeviceTimezone device,
) async {
  final profile = await db.select(db.profiles).getSingleOrNull();
  if (profile == null) return false; // first sync not done yet
  final zone = await device.current();
  if (zone == null || zone.isEmpty || zone == profile.timezone) return false;
  try {
    location(zone);
  } on Object {
    return false; // not in the bundled database; keep the old one
  }
  await db.patchRow('profiles', userId, {'timezone': zone});
  return true;
}
