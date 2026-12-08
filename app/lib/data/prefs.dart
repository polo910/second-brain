import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shared preferences read once at start (main), so settings of this
/// phone (theme, reduce motion, haptics) are right from the first frame.
/// Null in tests and when storage is not available: settings then load
/// asynchronously or keep their defaults.
final prefsProvider = Provider<SharedPreferences?>((ref) => null);
