import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:second_brain/data/device_timezone.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/notifications/notification_service.dart';
import 'package:second_brain/notifications/planner.dart';

import '../helpers/fake_scheduler.dart';

class FakeZone implements DeviceTimezone {
  FakeZone(this.zone);
  String? zone;
  @override
  Future<String?> current() async => zone;
}

/// Remembers the zone each re-plan used.
class ZoneScheduler extends FakeScheduler {
  final zones = <String>[];
  @override
  Future<void> replaceAll(
    List<Planned> planned,
    String timezone, {
    Set<String>? open,
  }) async {
    zones.add(timezone);
    await super.replaceAll(planned, timezone);
  }
}

void main() {
  late LocalDb db;
  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = LocalDb(NativeDatabase.memory());
    await db.into(db.profiles).insert(ProfilesCompanion.insert(id: 'u1'));
  });
  tearDown(() => db.close());

  Future<String> zone() async =>
      (await db.select(db.profiles).getSingle()).timezone;

  test('different device zone: profile updated, queued, re-planned', () async {
    expect(await zone(), 'Europe/Warsaw');
    final s = ZoneScheduler();
    final service = NotificationService(
      db,
      s,
      lookupAppLocalizations(const Locale('pl')),
      () => DateTime.utc(2026, 11, 30, 9),
    );

    final changed = await syncTimezone(db, 'u1', FakeZone('America/New_York'));
    expect(changed, isTrue);
    if (changed) await service.refresh();

    expect(await zone(), 'America/New_York');
    final queued = await db.pendingOutbox();
    expect(queued.map((o) => '${o.target}:${o.op}'), ['profiles:patch']);
    expect(queued.single.payload, contains('America/New_York'));
    expect(s.zones, ['America/New_York']);
  });

  test('same zone, unknown or unrecognised zone: nothing happens', () async {
    for (final z in ['Europe/Warsaw', null, '', 'Mars/Olympus']) {
      expect(await syncTimezone(db, 'u1', FakeZone(z)), isFalse, reason: '$z');
    }
    expect(await zone(), 'Europe/Warsaw');
    expect(await db.pendingOutbox(), isEmpty);
  });

  test('no profile yet (before first sync): nothing happens', () async {
    await db.delete(db.profiles).go();
    expect(await syncTimezone(db, 'u1', FakeZone('Asia/Tokyo')), isFalse);
    expect(await db.pendingOutbox(), isEmpty);
  });

  test('platform without the channel gives null, not a crash', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(await PlatformDeviceTimezone().current(), isNull);
  });
}
