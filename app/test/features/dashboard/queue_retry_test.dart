import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/prefs.dart';
import 'package:second_brain/data/sync.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/dashboard/quick_add.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/sync_test.dart' show FakeRemote;
import '../../helpers/pump_app.dart';

import 'package:second_brain/data/quick_add_api.dart';

import 'quick_add_test.dart'
    show
        FakeQuickAdd,
        SwitchingQuickAddApi,
        container,
        memoryDb,
        signedIn,
        sorted;

/// Spec 2 B and 3 ("synchronizacja po połączeniu"): what waits offline is
/// sent once the connection is back, also while the app stays open — not
/// only on start, on return to the app or with the next entry.
void main() {
  test('queued check-offs and offline entries go out once online; '
      'nothing waiting: no network call', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = memoryDb();
    final api = SwitchingQuickAddApi();
    final remote = FakeRemote()..online = false;
    final c = container([
      ...signedIn(db, api),
      prefsProvider.overrideWithValue(prefs),
      syncServiceProvider.overrideWithValue(SyncService(db, remote)),
    ]);
    final quick = c.read(quickAddProvider);
    await quick.submit('kupić wodę'); // offline: local inbox, queued
    expect(prefs.getStringList(QuickAdd.pendingKey), hasLength(1));

    // Still offline: tried, nothing lost.
    expect(await quick.retryQueued(), isTrue);
    expect(await db.pendingOutbox(), isNotEmpty);
    expect(prefs.getStringList(QuickAdd.pendingKey), hasLength(1));

    remote.online = true;
    api.online = true;
    expect(await quick.retryQueued(), isTrue);
    expect(api.calls.single.$2, 'kupić wodę');
    expect(prefs.getStringList(QuickAdd.pendingKey), isEmpty);
    expect(await db.pendingOutbox(), isEmpty);
    expect(remote.writes, greaterThan(0));

    remote.queries.clear();
    expect(await quick.retryQueued(), isFalse);
    expect(remote.queries, isEmpty);
    expect(api.calls, hasLength(1));

    // A check-off made offline, no entries waiting: the queue alone counts.
    remote.online = false;
    await db.patchRow('items', api.calls.single.$1, {'done_at': '2026-12-09'});
    expect(await quick.retryQueued(), isTrue);
    expect(await db.pendingOutbox(), hasLength(1));
    remote.online = true;
    expect(await quick.retryQueued(), isTrue);
    expect(await db.pendingOutbox(), isEmpty);
    expect(api.calls, hasLength(1));
  });

  test('overlapping retries on a slow network send each entry once '
      'and keep the waiting list right', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = memoryDb();
    final api = SlowQuickAddApi();
    final c = container([
      ...signedIn(db, api),
      prefsProvider.overrideWithValue(prefs),
    ]);
    final quick = c.read(quickAddProvider);
    await quick.submit('kupić wodę');
    await quick.submit('pomysł: rośliny');
    api.online = true;

    // The 30 s check and a return to the app start while the first is slow.
    final first = quick.retryPending();
    final second = quick.retryPending();
    await pumpEventQueue();
    api.release();
    await pumpEventQueue();
    api.release();
    await pumpEventQueue();
    api.release();
    await pumpEventQueue();
    api.release();
    await Future.wait([first, second]);
    expect(api.texts, ['kupić wodę', 'pomysł: rośliny']);
    expect(prefs.getStringList(QuickAdd.pendingKey), isEmpty);
  });

  test('an entry saved offline during a retry stays on the waiting '
      'list', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = memoryDb();
    final api = SlowQuickAddApi();
    final c = container([
      ...signedIn(db, api),
      prefsProvider.overrideWithValue(prefs),
    ]);
    final quick = c.read(quickAddProvider);
    await quick.submit('kupić wodę');
    api.online = true;
    final run = quick.retryPending();
    await pumpEventQueue();
    // Meanwhile the chat saves a text offline (it never calls the server).
    final late = await quick.saveLocally('zadzwonić do mamy');
    api.release();
    await run;
    expect(prefs.getStringList(QuickAdd.pendingKey), [late]);
  });

  testWidgets('the open dashboard retries every 30 s, not while in the '
      'background', (tester) async {
    final quick = CountingQuickAdd();
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
        quickAddProvider.overrideWith((ref) => quick..attach(ref)),
      ],
    );
    await tester.pump(const Duration(seconds: 29));
    expect(quick.retries, 0);
    await tester.pump(const Duration(seconds: 2));
    expect(quick.retries, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 61));
    expect(quick.retries, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 31));
    expect(quick.retries, 2);

    await tester.pumpWidget(const SizedBox());
  });
}

class CountingQuickAdd extends FakeQuickAdd {
  CountingQuickAdd()
    : super(
        QuickOutcome(tileTitles: const [], later: false, undo: () async {}),
      );

  int retries = 0;

  @override
  Future<bool> retryQueued() async {
    retries++;
    return false;
  }
}

/// Offline until [online]; once online each call waits for [release].
class SlowQuickAddApi implements QuickAddApi {
  bool online = false;
  final texts = <String>[];
  final _gates = <Completer<void>>[];

  void release() {
    for (final g in _gates) {
      if (!g.isCompleted) g.complete();
    }
  }

  @override
  Future<QuickResult> add(String clientMsgId, String text) async {
    if (!online) throw const QuickAddUnavailable();
    texts.add(text);
    final gate = Completer<void>();
    _gates.add(gate);
    await gate.future;
    return sorted;
  }
}
