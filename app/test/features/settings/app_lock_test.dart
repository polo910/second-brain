import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/features/settings/app_lock.dart';
import 'package:second_brain/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

class FakeAuthenticator implements Authenticator {
  var isAvailable = true;
  var answer = true;
  var asked = 0;

  @override
  Future<bool> available() async => isAvailable;

  @override
  Future<bool> authenticate(String reason) async {
    asked++;
    return answer;
  }
}

void main() {
  late FakeAuthenticator auth;
  late DateTime now;

  setUp(() {
    auth = FakeAuthenticator();
    now = DateTime(2026, 12, 6, 9);
  });

  Future<void> pumpGate(WidgetTester tester, {required bool locked}) async {
    SharedPreferences.setMockInitialValues({AppLockSetting.key: locked});
    await pumpThemed(
      tester,
      const AppLockGate(child: Text('Pulpit')),
      overrides: [
        authenticatorProvider.overrideWithValue(auth),
        lockClockProvider.overrideWithValue(() => now),
      ],
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lock off: the app opens straight away', (tester) async {
    await pumpGate(tester, locked: false);
    expect(find.text('Pulpit'), findsOneWidget);
    expect(auth.asked, 0);
  });

  testWidgets('lock on: unlock needed; a failed check keeps it locked', (
    tester,
  ) async {
    await pumpGate(tester, locked: true);
    expect(find.text('Pulpit'), findsNothing);
    expect(find.text('Apka jest zablokowana'), findsOneWidget);
    auth.answer = false;
    await tester.tap(find.text('Odblokuj'));
    await tester.pumpAndSettle();
    expect(find.text('Pulpit'), findsNothing);
    auth.answer = true;
    await tester.tap(find.text('Odblokuj'));
    await tester.pumpAndSettle();
    expect(find.text('Pulpit'), findsOneWidget);
  });

  testWidgets('locks again only after 5 minutes in the background', (
    tester,
  ) async {
    await pumpGate(tester, locked: true);
    await tester.tap(find.text('Odblokuj'));
    await tester.pumpAndSettle();

    void lifecycle(AppLifecycleState s) =>
        tester.binding.handleAppLifecycleStateChanged(s);

    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.hidden);
    lifecycle(AppLifecycleState.paused);
    now = now.add(const Duration(minutes: 2));
    lifecycle(AppLifecycleState.hidden);
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Pulpit'), findsOneWidget, reason: 'short break');

    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.hidden);
    lifecycle(AppLifecycleState.paused);
    now = now.add(const Duration(minutes: 6));
    lifecycle(AppLifecycleState.hidden);
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Apka jest zablokowana'), findsOneWidget);
  });

  testWidgets('the lock covers everything: other screens and open sheets, '
      'which are still there after unlocking', (tester) async {
    SharedPreferences.setMockInitialValues({AppLockSetting.key: true});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatorProvider.overrideWithValue(auth),
          lockClockProvider.overrideWithValue(() => now),
        ],
        child: SecondBrainApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: TextField()),
                ),
              ),
              child: const Text('Pulpit'),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Pulpit'), findsNothing, reason: 'not even one frame');
    await tester.pumpAndSettle();
    expect(find.text('Pulpit'), findsNothing);
    await tester.tap(find.text('Odblokuj'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pulpit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'w trakcie pisania');

    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    now = now.add(const Duration(minutes: 6));
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
    expect(find.text('Apka jest zablokowana'), findsOneWidget);
    expect(find.text('w trakcie pisania'), findsNothing);
    await tester.tap(find.text('Odblokuj'));
    await tester.pumpAndSettle();
    expect(find.text('w trakcie pisania'), findsOneWidget);
  });

  testWidgets('turning the lock on does not lock at once', (tester) async {
    await pumpGate(tester, locked: false);
    final container = ProviderScope.containerOf(
      tester.element(find.text('Pulpit')),
    );
    await container.read(appLockSettingProvider.notifier).set(true);
    await tester.pumpAndSettle();
    expect(find.text('Pulpit'), findsOneWidget);
  });

  group('settings switch', () {
    Future<ProviderContainer> pumpSwitch(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await pumpThemed(
        tester,
        const Scaffold(body: AppLockSwitch()),
        overrides: [authenticatorProvider.overrideWithValue(auth)],
      );
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(
        tester.element(find.byType(AppLockSwitch)),
      );
    }

    testWidgets('turning on needs one successful check; off is immediate', (
      tester,
    ) async {
      final container = await pumpSwitch(tester);
      auth.answer = false;
      await tester.tap(find.text('Blokada biometrią'));
      await tester.pumpAndSettle();
      expect(container.read(appLockSettingProvider).value, isFalse);

      auth.answer = true;
      await tester.tap(find.text('Blokada biometrią'));
      await tester.pumpAndSettle();
      expect(container.read(appLockSettingProvider).value, isTrue);
      expect(
        (await SharedPreferences.getInstance()).getBool(AppLockSetting.key),
        isTrue,
      );

      await tester.tap(find.text('Blokada biometrią'));
      await tester.pumpAndSettle();
      expect(container.read(appLockSettingProvider).value, isFalse);
      expect(auth.asked, 2);
    });

    testWidgets('no screen lock on the phone: says so, stays off', (
      tester,
    ) async {
      final container = await pumpSwitch(tester);
      auth.isAvailable = false;
      await tester.tap(find.text('Blokada biometrią'));
      await tester.pumpAndSettle();
      expect(find.textContaining('nie ma ustawionej blokady'), findsOneWidget);
      expect(container.read(appLockSettingProvider).value, isFalse);
      expect(auth.asked, 0);
    });
  });
}
