import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/app_config.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/sync.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/onboarding/auth_gate.dart';
import 'package:second_brain/features/onboarding/login_screen.dart';

import '../../helpers/pump_app.dart';

class FakeAuth implements AuthService {
  final calls = <String>[];
  final _users = StreamController<AuthUser?>.broadcast();
  AuthUser? user;
  bool fail = false;

  void emit(AuthUser? u) {
    user = u;
    _users.add(u);
  }

  Future<void> _call(String name) async {
    calls.add(name);
    if (fail) throw Exception('nope');
  }

  @override
  AuthUser? get currentUser => user;
  @override
  Stream<AuthUser?> get userChanges => _users.stream;
  @override
  Future<void> sendEmailCode(String email) => _call('code:$email');
  @override
  Future<void> verifyEmailCode(String email, String code) async {
    await _call('verify:$email:$code');
    emit(AuthUser(id: 'u1', email: email));
  }

  @override
  Future<void> signInWithGoogle() => _call('google');
  @override
  Future<void> signInWithApple() => _call('apple');
  @override
  Future<void> signOut() async {
    await _call('signOut');
    emit(null);
  }
}

const configured = AppConfig(
  supabaseUrl: 'https://example.supabase.co',
  publishableKey: 'sb_publishable_test',
  googleWebClientId: 'web-id',
);

Future<void> pumpGate(
  WidgetTester tester,
  FakeAuth auth, {
  AppConfig config = configured,
  bool apple = false,
}) async {
  await pumpThemed(
    tester,
    apple ? const LoginScreen(showApple: true) : const AuthGate(),
    overrides: [
      appConfigProvider.overrideWithValue(config),
      authServiceProvider.overrideWithValue(config.hasBackend ? auth : null),
      // The dashboard's local database is tested in test/data.
      localDbProvider.overrideWithValue(null),
      clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
    ],
  );
  await tester.pump();
}

void main() {
  loginAt200Tests();

  testWidgets('another account signing in on the same phone does not see '
      'the previous account\'s tiles (session ended without signing out)', (
    tester,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.runAsync(
      () => db.saveTiles([
        const Tile(
          id: 'a1',
          userId: 'u1',
          key: 'secret',
          title: 'Terapia Ani',
          icon: 'sparkle',
          tint: TileTint.sky,
          size: TileSize.medium,
          position: 0,
          state: TileState.active,
          blocks: [Block(type: BlockType.status)],
        ),
      ]),
    );
    final auth = FakeAuth()..user = const AuthUser(id: 'u2');
    await pumpThemed(
      tester,
      const AuthGate(),
      overrides: [
        appConfigProvider.overrideWithValue(configured),
        authServiceProvider.overrideWithValue(auth),
        localDbProvider.overrideWithValue(db),
        // No server here: no sync, Realtime or push.
        syncServiceProvider.overrideWithValue(null),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
      ],
    );
    await tester.pump(); // the session is known
    // Nothing of the account shows until the local data is checked.
    expect(find.byType(DashboardScreen), findsNothing);
    expect(find.text('Terapia Ani'), findsNothing);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AuthGate)),
    );
    await tester.runAsync(
      () => container.read(localDataOwnerProvider('u2').future),
    );
    expect(await tester.runAsync(db.allTiles), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });
  test('AppConfig: backend only with url and key; publishable check', () {
    expect(
      const AppConfig(supabaseUrl: '', publishableKey: '').hasBackend,
      isFalse,
    );
    expect(configured.hasBackend, isTrue);
    expect(configured.keyLooksPublishable, isTrue);
    expect(
      const AppConfig(
        supabaseUrl: 'x',
        publishableKey: 'sb_secret_abc',
      ).keyLooksPublishable,
      isFalse,
    );
  });

  testWidgets('without backend config the dashboard opens (demo mode)', (
    tester,
  ) async {
    await pumpGate(
      tester,
      FakeAuth(),
      config: const AppConfig(supabaseUrl: '', publishableKey: ''),
    );
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('signed out → login; e-mail code signs in → dashboard', (
    tester,
  ) async {
    final auth = FakeAuth();
    await pumpGate(tester, auth);
    expect(find.byType(LoginScreen), findsOneWidget);

    await tester.enterText(find.byKey(const Key('email')), 'ola@example.com');
    await tester.tap(find.text('Wyślij kod'));
    await tester.pump();
    expect(auth.calls, ['code:ola@example.com']);
    expect(find.text('Wysłaliśmy kod na ola@example.com.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('code')), '123456');
    await tester.tap(find.text('Zaloguj'));
    await tester.pump();
    await tester.pump();
    expect(auth.calls.last, 'verify:ola@example.com:123456');
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('invalid e-mail is caught before sending', (tester) async {
    final auth = FakeAuth();
    await pumpGate(tester, auth);
    await tester.enterText(find.byKey(const Key('email')), 'nie-mail');
    await tester.tap(find.text('Wyślij kod'));
    await tester.pump();
    expect(auth.calls, isEmpty);
    expect(find.text('To nie wygląda na adres e-mail.'), findsOneWidget);
  });

  testWidgets('errors show a gentle message', (tester) async {
    final auth = FakeAuth()..fail = true;
    await pumpGate(tester, auth);
    await tester.tap(find.text('Kontynuuj z Google'));
    await tester.pump();
    expect(auth.calls, ['google']);
    expect(
      find.text('Nie udało się zalogować. Spróbuj jeszcze raz.'),
      findsOneWidget,
    );
  });

  testWidgets('Google hidden without client id; Apple when enabled', (
    tester,
  ) async {
    final auth = FakeAuth();
    await pumpGate(
      tester,
      auth,
      config: const AppConfig(
        supabaseUrl: 'https://x.supabase.co',
        publishableKey: 'sb_publishable_x',
      ),
      apple: true,
    );
    expect(find.text('Kontynuuj z Google'), findsNothing);
    await tester.tap(find.text('Kontynuuj z Apple'));
    await tester.pump();
    expect(auth.calls, ['apple']);
  });

  testWidgets('restored session goes straight to the dashboard; sign out', (
    tester,
  ) async {
    final auth = FakeAuth()..user = const AuthUser(id: 'u1');
    await pumpGate(tester, auth);
    expect(find.byType(DashboardScreen), findsOneWidget);
    auth.emit(null);
    await tester.pump();
    await tester.pump();
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}

/// Robustness (stage 73): the first screens everyone sees, at 200% system
/// text on a small phone, with a long e-mail address.
void loginAt200Tests() {
  testWidgets('login at 200% on a small phone: no overflow, all reachable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = FakeAuth();
    await pumpThemed(
      tester,
      const LoginScreen(showApple: true),
      textScale: 2,
      overrides: [
        appConfigProvider.overrideWithValue(configured),
        authServiceProvider.overrideWithValue(auth),
        localDbProvider.overrideWithValue(null),
      ],
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    const email =
        'bardzo.dluga.nazwa.skrzynki.pocztowej@przyklad-domeny.example.com';
    await tester.enterText(find.byKey(const Key('email')), email);
    await tester.ensureVisible(find.text('Wyślij kod'));
    await tester.pump();
    await tester.tap(find.text('Wyślij kod'));
    await tester.pump();
    expect(auth.calls, ['code:$email']);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Zaloguj'));
    await tester.pump();
    final handle = tester.ensureSemantics();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });
}
