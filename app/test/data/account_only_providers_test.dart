// Things that need an account (spec 8.1, 12) are off in demo mode and when
// signed out, and bound to the signed-in user otherwise: facts, photos,
// push tokens, the account screen and sync.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/account_api.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/memory_api.dart';
import 'package:second_brain/data/photo.dart';
import 'package:second_brain/data/sync.dart';
import 'package:second_brain/notifications/push_tokens.dart';

import '../features/settings/privacy_section_test.dart' show FakeAuth;

ProviderContainer containerFor({required bool backend, String? userId}) {
  final c = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(backend ? FakeAuth() : null),
      authUserProvider.overrideWithValue(
        AsyncData(userId == null ? null : AuthUser(id: userId)),
      ),
      // A real file database is not needed to check the gating.
      if (backend) localDbProvider.overrideWithValue(null),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('demo mode: every account-only service is off', () {
    final c = containerFor(backend: false, userId: 'u1');
    expect(c.read(memoryApiProvider), isNull);
    expect(c.read(photoUploaderProvider), isNull);
    expect(c.read(pushTokenRegistrarProvider), isNull);
    expect(c.read(accountApiProvider), isNull);
    expect(c.read(localDbProvider), isNull);
    expect(c.read(syncServiceProvider), isNull);
  });

  test('signed out: account-only services are off', () {
    final c = containerFor(backend: true);
    expect(c.read(memoryApiProvider), isNull);
    expect(c.read(photoUploaderProvider), isNull);
    expect(c.read(pushTokenRegistrarProvider), isNull);
    expect(c.read(accountApiProvider), isNull);
  });

  test('signed in: services exist and photos go to the user folder', () {
    final c = containerFor(backend: true, userId: 'u1');
    expect(c.read(memoryApiProvider), isA<SupabaseMemoryApi>());
    expect(c.read(pushTokenRegistrarProvider), isNotNull);
    expect(c.read(accountApiProvider), isNotNull);
    final uploader = c.read(photoUploaderProvider);
    expect(uploader, isA<StoragePhotoUploader>());
    expect((uploader! as StoragePhotoUploader).userId, 'u1');
    // `{user_id}/{uuid}.jpg`: the storage policy checks the first segment.
    expect(
      StoragePhotoUploader.pathFor('u1'),
      matches(RegExp(r'^u1/[0-9a-f-]{36}\.jpg$')),
    );
    expect(
      StoragePhotoUploader.pathFor('u1'),
      isNot(StoragePhotoUploader.pathFor('u1')),
    );
  });

  test('signing out turns the services off again', () async {
    final users = StreamController<AuthUser?>();
    addTearDown(users.close);
    final c = ProviderContainer(
      overrides: [
        authServiceProvider.overrideWithValue(FakeAuth()),
        authUserProvider.overrideWith((ref) => users.stream),
        localDbProvider.overrideWithValue(null),
      ],
    );
    addTearDown(c.dispose);
    final seen = <bool>[];
    c.listen(
      memoryApiProvider,
      (_, api) => seen.add(api != null),
      fireImmediately: true,
    );
    expect(seen, [false], reason: 'nothing before the first auth event');
    users.add(const AuthUser(id: 'u1'));
    await pumpEventQueue();
    expect(seen.last, isTrue);
    users.add(null);
    await pumpEventQueue();
    expect(seen.last, isFalse);
  });
}
