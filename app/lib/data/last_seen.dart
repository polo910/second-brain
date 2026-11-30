import 'local_db.dart';

/// Marks the user as active (`profiles.last_seen_at`, spec 8.2, 11): the
/// backend stops AI refreshes and digests for people away 7+ days and plans
/// a digest again when they come back. At most once an hour, so opening
/// the app often does not fill the outbox.
Future<bool> markSeen(LocalDb db, String userId, DateTime now) async {
  final profile = await db.select(db.profiles).getSingleOrNull();
  if (profile == null) return false; // first sync not done yet
  final last = profile.lastSeenAt;
  if (last != null && now.difference(last) < const Duration(hours: 1)) {
    return false;
  }
  await db.patchRow('profiles', userId, {
    'last_seen_at': now.toUtc().toIso8601String(),
  });
  return true;
}
