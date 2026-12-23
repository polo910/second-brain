import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:uuid/uuid.dart';

import 'auth_service.dart';
import 'local_db.dart' hide MemoryFacts;

/// One thing the assistant remembers about the user (`memory_facts`).
class MemoryFact {
  const MemoryFact({required this.id, required this.fact});
  final String id;
  final String fact;
}

class MemoryFailure implements Exception {
  const MemoryFailure();
}

/// "Co o mnie pamiętasz" (spec 12): the facts live only on the server
/// (they are not part of the local database), so this needs a connection.
abstract class MemoryApi {
  Future<List<MemoryFact>> list();
  Future<void> delete(String id);
}

class SupabaseMemoryApi implements MemoryApi {
  sb.SupabaseClient get _sb => sb.Supabase.instance.client;

  @override
  Future<List<MemoryFact>> list() async {
    try {
      final rows = await _sb
          .from('memory_facts')
          .select('id, fact')
          .order('updated_at', ascending: false);
      return [
        for (final r in rows)
          MemoryFact(id: r['id'] as String, fact: r['fact'] as String),
      ];
    } on Object {
      throw const MemoryFailure();
    }
  }

  @override
  Future<void> delete(String id) async {
    try {
      // RLS: only the user's own rows can be deleted.
      await _sb.from('memory_facts').delete().eq('id', id);
    } on Object {
      throw const MemoryFailure();
    }
  }
}

/// Local mode: facts the user writes, in the local database.
class LocalMemoryApi implements MemoryApi {
  LocalMemoryApi(this.db, this.userId);

  final LocalDb db;
  final String userId;

  @override
  Future<List<MemoryFact>> list() async {
    final rows = await (db.select(
      db.memoryFacts,
    )..orderBy([(f) => .desc(f.updatedAt)])).get();
    return [for (final r in rows) MemoryFact(id: r.id, fact: r.fact)];
  }

  Future<void> add(String fact) => db.insertRow('memory_facts', {
    'id': const Uuid().v4(),
    'user_id': userId,
    'fact': fact,
    'created_at': DateTime.now().toUtc().toIso8601String(),
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  });

  Future<void> edit(String id, String fact) =>
      db.patchRow('memory_facts', id, {'fact': fact});

  @override
  Future<void> delete(String id) => db.deleteRow('memory_facts', id);
}

/// Null in demo mode or signed out.
final memoryApiProvider = Provider<MemoryApi?>((ref) {
  final user = ref.watch(authUserProvider).value;
  if (ref.watch(localModeProvider)) {
    final db = ref.watch(localDbProvider);
    return db == null || user == null ? null : LocalMemoryApi(db, user.id);
  }
  if (ref.watch(authServiceProvider) == null || user == null) return null;
  return SupabaseMemoryApi();
});
