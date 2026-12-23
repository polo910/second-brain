import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/app_config.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/on_device_db.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart'
    show clockProvider;
import 'package:second_brain/notifications/notification_service.dart';

import 'fake_scheduler.dart';

const localConfig = AppConfig(
  supabaseUrl: '',
  publishableKey: '',
  localMode: true,
);

/// An empty local-mode database in memory, closed after the test.
OnDeviceDb memoryOnDeviceDb({DateTime Function()? clock}) {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = OnDeviceDb(NativeDatabase.memory(), clock: clock ?? DateTime.now);
  addTearDown(db.close);
  return db;
}

/// Provider overrides that run the app in local mode on [db].
List<Object> localOverrides(
  LocalDb db, {
  DateTime Function()? clock,
  FakeScheduler? scheduler,
}) => [
  appConfigProvider.overrideWithValue(localConfig),
  localDbProvider.overrideWithValue(db),
  notificationSchedulerProvider.overrideWithValue(scheduler ?? FakeScheduler()),
  if (clock != null) clockProvider.overrideWithValue(clock),
];
