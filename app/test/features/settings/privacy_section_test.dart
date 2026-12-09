import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/account_api.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/memory_api.dart';
import 'package:second_brain/features/settings/settings_screen.dart';

import '../../helpers/pump_app.dart';

class FakeAccountApi implements AccountApi {
  final calls = <String>[];
  var fail = false;

  Future<void> _maybeFail() async {
    if (fail) throw const AccountFailure();
  }

  @override
  Future<String> exportLink() async {
    calls.add('export');
    await _maybeFail();
    return 'https://example.test/export.json';
  }

  @override
  Future<void> deleteAccount() async {
    calls.add('delete');
    await _maybeFail();
  }

  @override
  Future<void> clearChat() async {
    calls.add('clearChat');
    await _maybeFail();
  }

  @override
  Future<void> deletePhotos() async {
    calls.add('deletePhotos');
    await _maybeFail();
  }
}

class FakeAuth implements AuthService {
  var signedOut = false;
  @override
  AuthUser? get currentUser => const AuthUser(id: 'u1');
  @override
  Stream<AuthUser?> get userChanges => const Stream.empty();
  @override
  Future<void> sendEmailCode(String email) async {}
  @override
  Future<void> verifyEmailCode(String email, String code) async {}
  @override
  Future<void> signInWithGoogle() async {}
  @override
  Future<void> signInWithApple() async {}
  @override
  Future<void> signOut() async => signedOut = true;
}

Future<(FakeAccountApi, FakeAuth)> pumpSignedIn(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = FakeAccountApi();
  final auth = FakeAuth();
  await pumpThemed(
    tester,
    const SettingsScreen(),
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      authUserProvider.overrideWithValue(const AsyncData(AuthUser(id: 'u1'))),
      localDbProvider.overrideWithValue(null),
      accountApiProvider.overrideWithValue(api),
      memoryApiProvider.overrideWithValue(_NoFacts()),
    ],
  );
  await tester.pump();
  return (api, auth);
}

class _NoFacts implements MemoryApi {
  @override
  Future<List<MemoryFact>> list() async => const [];
  @override
  Future<void> delete(String id) async {}
}

void main() {
  testWidgets('demo mode: no account section', (tester) async {
    await pumpThemed(tester, const SettingsScreen());
    expect(find.text('Usuń konto'), findsNothing);
    expect(find.text('Pobierz moje dane'), findsNothing);
  });

  testWidgets('"Co o mnie pamiętasz" opens the memory screen', (tester) async {
    await pumpSignedIn(tester);
    await tester.tap(find.text('Co o mnie pamiętasz'));
    await tester.pumpAndSettle();
    expect(find.textContaining('zapamiętał z rozmów'), findsOneWidget);
  });

  testWidgets('export shows the 15-minute link', (tester) async {
    final (api, _) = await pumpSignedIn(tester);
    expect(find.text('Ukryj treść powiadomień'), findsOneWidget);
    await tester.tap(find.text('Pobierz moje dane'));
    await tester.pumpAndSettle();
    expect(api.calls, ['export']);
    expect(find.textContaining('Link działa 15 minut'), findsOneWidget);
    expect(find.text('Kopiuj link'), findsOneWidget);
  });

  testWidgets('delete account asks first; confirming deletes and signs out', (
    tester,
  ) async {
    final (api, auth) = await pumpSignedIn(tester);
    await tester.tap(find.text('Usuń konto'));
    await tester.pumpAndSettle();
    expect(find.text('Usunąć konto i wszystkie dane?'), findsOneWidget);
    await tester.tap(find.text('Anuluj'));
    await tester.pumpAndSettle();
    expect(api.calls, isEmpty);

    await tester.tap(find.text('Usuń konto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usuń na zawsze'));
    await tester.pumpAndSettle();
    expect(api.calls, ['delete']);
    expect(auth.signedOut, isTrue);
  });

  testWidgets('clear chat history; failures are said plainly', (tester) async {
    final (api, auth) = await pumpSignedIn(tester);
    await tester.tap(find.text('Usuń historię chatu'));
    await tester.pumpAndSettle();
    expect(api.calls, ['clearChat']);
    expect(find.text('Historia chatu usunięta'), findsOneWidget);

    api.fail = true;
    await tester.tap(find.text('Usuń konto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usuń na zawsze'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nie udało się'), findsOneWidget);
    expect(
      auth.signedOut,
      isFalse,
      reason: 'still signed in when delete failed',
    );
  });

  test('hide notification content is stored in profile settings', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db.into(db.profiles).insert(ProfilesCompanion.insert(id: 'u1'));
    await setProfileSetting(db, 'u1', 'haptics', false);
    await setProfileSetting(db, 'u1', 'hide_notification_content', true);
    final settings = jsonDecode(
      (await db.select(db.profiles).getSingle()).settings,
    );
    expect(settings, {'haptics': false, 'hide_notification_content': true});
    final last = (await db.pendingOutbox()).last;
    expect(jsonDecode(last.payload), {
      'settings': {'haptics': false, 'hide_notification_content': true},
      'updated_at': isA<String>(),
    });
  });

  testWidgets('fridge photos can be deleted now (spec 12)', (tester) async {
    final (api, _) = await pumpSignedIn(tester);
    expect(find.textContaining('po 30 dniach'), findsOneWidget);
    await tester.tap(find.text('Usuń zdjęcia lodówki'));
    await tester.pumpAndSettle();
    expect(api.calls, ['deletePhotos']);
    expect(find.text('Zdjęcia usunięte'), findsOneWidget);

    api.fail = true;
    await tester.tap(find.text('Usuń zdjęcia lodówki'));
    await tester.pumpAndSettle();
    expect(find.text('Zdjęcia usunięte'), findsNothing);
    expect(find.textContaining('Nie udało się'), findsOneWidget);
  });
}
