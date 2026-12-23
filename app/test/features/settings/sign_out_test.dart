// Signing out clears the phone: unsent changes go out first, and when they
// cannot, the user decides (stage 93).
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/sync.dart';
import 'package:second_brain/features/settings/settings_screen.dart';

import '../../data/sync_test.dart' show FakeRemote;
import '../../helpers/pump_app.dart';
import 'privacy_section_test.dart' show FakeAuth;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<(LocalDb, FakeRemote, FakeAuth)> pump(
    WidgetTester tester, {
    required bool online,
  }) async {
    tester.view.physicalSize = const Size(390, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = LocalDb(NativeDatabase.memory());
    final remote = FakeRemote()..online = online;
    final auth = FakeAuth();
    await db.insertRow('items', {
      'id': 'i1',
      'user_id': 'u1',
      'kind': 'inbox',
      'title': 'mleko',
    });
    await pumpThemed(
      tester,
      const SettingsScreen(),
      overrides: [
        authServiceProvider.overrideWithValue(auth),
        authUserProvider.overrideWithValue(const AsyncData(AuthUser(id: 'u1'))),
        localDbProvider.overrideWithValue(db),
        remoteStoreProvider.overrideWithValue(remote),
      ],
    );
    await settle(tester);
    await tester.tap(find.text('Wyloguj się'));
    await settle(tester);
    return (db, remote, auth);
  }

  Future<void> finish(WidgetTester tester, LocalDb db) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    await db.close();
  }

  testWidgets('online: sent, then signed out without a question', (
    tester,
  ) async {
    final (db, remote, auth) = await pump(tester, online: true);
    expect(auth.signedOut, isTrue);
    expect(remote.tables['items']!.keys, ['i1']);
    expect(await db.select(db.items).get(), isEmpty);
    await finish(tester, db);
  });

  testWidgets('offline: asks; "Anuluj" keeps everything', (tester) async {
    final (db, _, auth) = await pump(tester, online: false);
    expect(find.textContaining('1 zmiana nie dotarła'), findsOneWidget);
    await tester.tap(find.text('Anuluj'));
    await settle(tester);
    expect(auth.signedOut, isFalse);
    expect(await db.pendingOutbox(), hasLength(1));

    await tester.tap(find.text('Wyloguj się'));
    await settle(tester);
    await tester.tap(find.text('Wyloguj mimo to'));
    await settle(tester);
    expect(auth.signedOut, isTrue);
    expect(await db.select(db.items).get(), isEmpty);
    await finish(tester, db);
  });
}
