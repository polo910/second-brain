// Local mode (92.1): picked in one place, real data in its own file, no
// network; demo and Supabase modes stay as they were.
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/account_api.dart';
import 'package:second_brain/data/app_config.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/on_device_db.dart';
import 'package:second_brain/data/photo.dart';
import 'package:second_brain/data/prefs.dart';
import 'package:second_brain/data/quick_add_api.dart';
import 'package:second_brain/data/realtime.dart';
import 'package:second_brain/data/sync.dart';
import 'package:second_brain/features/dashboard/quick_add.dart';
import 'package:second_brain/notifications/push_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/local_mode.dart';

ProviderContainer containerWith(List<Object> overrides) {
  final c = ProviderContainer(overrides: [...overrides.cast()]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('mode', () {
    const key = 'sb_publishable_x';
    AppMode mode(String url, String k, {bool local = false}) =>
        AppConfig(supabaseUrl: url, publishableKey: k, localMode: local).mode;

    test('Supabase wins over LOCAL_MODE; the flag only without a backend', () {
      expect(mode('https://x', key), AppMode.supabase);
      expect(mode('https://x', key, local: true), AppMode.supabase);
      expect(mode('', '', local: true), AppMode.local);
      expect(mode('https://x', '', local: true), AppMode.local);
      expect(mode('', ''), AppMode.demo);
      expect(const String.fromEnvironment('LOCAL_MODE'), isEmpty);
      expect(AppConfig.fromEnvironment().mode, AppMode.demo);
    });

    test('demo stays as it was: no database, no user, canned chat', () async {
      final c = containerWith([]);
      expect(c.read(localModeProvider), isFalse);
      expect(c.read(localDbProvider), isNull);
      final sub = c.listen(authUserProvider, (_, _) {});
      addTearDown(sub.close);
      await pumpEventQueue();
      expect(c.read(authUserProvider).value, isNull);
      expect(c.read(chatApiProvider), isA<DemoChatApi>());
      expect(await c.read(quickAddProvider).submit('mleko'), isNull);
    });

    test('Supabase stays as it was: server services and their own file', () {
      final c = containerWith([
        appConfigProvider.overrideWithValue(
          const AppConfig(
            supabaseUrl: 'https://x',
            publishableKey: key,
            localMode: true,
          ),
        ),
      ]);
      expect(c.read(localModeProvider), isFalse);
      expect(c.read(authServiceProvider), isA<SupabaseAuthService>());
      expect(c.read(quickAddApiProvider), isA<HttpQuickAddApi>());
      expect(c.read(chatApiProvider), isA<HttpChatApi>());
      expect(OnDeviceDb.fileName, isNot('second_brain'));
    });
  });

  test('the user, tiles and entries survive a restart of the app', () async {
    final dir = await Directory.systemTemp.createTemp('sb_local');
    addTearDown(() => dir.delete(recursive: true));
    OnDeviceDb open() =>
        OnDeviceDb(NativeDatabase(File('${dir.path}/local.sqlite')));

    var db = open();
    final id = await db.ensureUser();
    expect(await db.ensureUser(), id);
    final tiles = await db.allTiles();
    expect({for (final t in tiles) t.key}, {'today', 'bare_minimum'});
    expect(tiles.every((t) => t.userId == id && t.blocks.length >= 2), isTrue);
    await db.insertRow('items', {
      'id': 'i1',
      'user_id': id,
      'kind': 'inbox',
      'title': 'mleko',
    });
    await db.patchRow('items', 'i1', {'title': 'mleko i chleb'});
    await db.close();

    db = open();
    expect(await db.ensureUser(), id, reason: 'the id is permanent');
    expect((await db.allTiles()).length, 2);
    expect((await db.select(db.items).getSingle()).title, 'mleko i chleb');
    expect(await db.pendingOutbox(), isEmpty, reason: 'no server to send to');
    await db.close();
  });

  test('another account cannot clear the data of this phone', () async {
    final db = memoryOnDeviceDb();
    await db.ensureUser();
    expect(await db.keepOnlyUser('someone-else'), isFalse);
    expect((await db.allTiles()).length, 2);
  });

  test('a row that cannot be stored is an error, not lost quietly', () async {
    final db = memoryOnDeviceDb();
    await expectLater(
      db.insertRow('items', {'id': 'i1', 'title': 'bez user_id'}),
      throwsStateError,
    );
  });

  test('no part of the app that talks to a server exists; quick add saves '
      'to the inbox at once', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = memoryOnDeviceDb();
    final c = containerWith([
      ...localOverrides(db),
      prefsProvider.overrideWithValue(prefs),
    ]);
    final sub = c.listen(authUserProvider, (_, _) {});
    addTearDown(sub.close);
    while (c.read(authUserProvider).value == null) {
      await pumpEventQueue();
    }
    final id = (await db.select(db.profiles).getSingle()).id;
    expect(c.read(authUserProvider).value!.id, id);

    expect(c.read(authServiceProvider), isNull);
    expect(c.read(syncServiceProvider), isNull);
    expect(c.read(realtimeSyncProvider), isNull);
    expect(c.read(quickAddApiProvider), isNull);
    expect(c.read(accountApiProvider), isNull);
    expect(c.read(photoUploaderProvider), isNull);
    expect(c.read(pushTokenRegistrarProvider), isNull);
    expect(c.read(reportApiProvider), isA<NoReportApi>());
    expect(c.read(digestSourceProvider), isA<NoDigestSource>());
    final answer = await c
        .read(chatApiProvider)
        .send(const ChatRequest(clientMsgId: 'm1', text: 'hej'))
        .toList();
    expect((answer.single as ChatFailure).code, 'ai_required');

    // No HTTP client may be created at all.
    await HttpOverrides.runZoned(() async {
      final out = (await c.read(quickAddProvider).submit('kupić mleko'))!;
      expect(out.later, isFalse, reason: 'nothing will sort it by itself');
      final item = await db.select(db.items).getSingle();
      expect((item.kind, item.title), ('inbox', 'kupić mleko'));
      expect(item.userId, id);
      expect(await c.read(quickAddProvider).retryQueued(), isFalse);
      expect(prefs.getStringList(QuickAdd.pendingKey), isNull);
      expect(await db.pendingOutbox(), isEmpty);
      await out.undo();
      expect((await db.select(db.items).getSingle()).deletedAt, isNotNull);
    }, createHttpClient: (_) => throw StateError('network used in local mode'));
  });
}
