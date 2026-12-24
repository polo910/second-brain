import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'auth_service.dart';
import 'block_sources.dart' show isoDay, userDay;
import 'local_db.dart';
import 'on_device_db.dart';
import 'prefs.dart';
import 'row_json.dart';
import 'sync.dart';

/// Moves the data of local mode to an account after the first sign-in.
///
/// Every row gets a new id computed from its old id and the account (UUID
/// v5), so doing it again never doubles anything, and rows already sent to
/// one account never clash with a second one. Rows go to the account's
/// database and its outbox in one transaction; the local file is emptied
/// only after the server took every one of them.

/// Row in `sync_cursors` of the account's database that says an import is
/// on its way: `{"until": last outbox id, "refused": bool, "copied":
/// fingerprint of the local data that was moved}`.
const importMarker = 'local_import';

String importedId(String userId, String oldId) =>
    const Uuid().v5(Namespace.url.value, 'local-import:$userId:$oldId');

/// Changes whenever something is added, changed or deleted in the local
/// data: after an import is sent, only the copy that was moved may go.
Future<String> localFingerprint(LocalDb local) async {
  final all = [
    for (final table in [...syncedTables.keys, 'memory_facts'])
      if (table != 'profiles')
        for (final row in await rowsAsJson(local, table))
          // Recomputed every day, not a change by the user.
          [table, row..remove('next_due_on')],
  ];
  return sha256.convert(utf8.encode(jsonEncode(all))).toString();
}

const _fixedKeys = {'today', 'bare_minimum'};

/// Copies everything live from [local] into [account] (which must be in
/// sync with the server, so existing keys are known) and queues it.
/// A row already in [account] wins, unless it was changed on the phone later
/// (an import repeated after more use without an account).
Future<void> copyToAccount(
  OnDeviceDb local,
  LocalDb account,
  String userId,
  DateTime now,
) async {
  final profile = await local.select(local.profiles).getSingle();
  final stamp = now.toUtc().toIso8601String();
  Future<List<Map<String, dynamic>>> live(String table) async => [
    for (final r in await rowsAsJson(local, table))
      if (r['deleted_at'] == null) r,
  ];

  final copied = await localFingerprint(local);

  await account.transaction(() async {
    /// New id → when the row was last changed on the phone.
    final editedAt = <String, String>{};

    /// Inserts and queues [row], or queues what the account has under
    /// that id (an earlier import that was cut off).
    Future<void> put(String table, List<Map<String, dynamic>> rows) async {
      final there = {
        for (final r in await rowsAsJson(account, table)) r['id']: r,
      };
      for (final row in rows) {
        final id = row['id'] as String;
        var old = there[id];
        if (old != null && _isLater(editedAt[id], old['updated_at']))
          old = null;
        if (old == null && await account.applyRemoteRows(table, [row]) != 1) {
          throw StateError('$table row was not stored');
        }
        await account.enqueue(table, id, 'upsert', old ?? row);
      }
    }

    Map<String, dynamic> moved(Map<String, dynamic> row, String id) {
      if (row['updated_at'] case final String at) editedAt[id] = at;
      return {
        ...row,
        'id': id,
        'user_id': userId,
        // The time it reaches the account, so other devices pull it too.
        if (row.containsKey('updated_at')) 'updated_at': stamp,
      };
    }

    // Metrics are unique by key: one the account has is continued.
    final metricIds = <String, String>{}; // old id → new id
    final metricKeys = <String, String>{}; // old id → key
    final accountMetrics = {
      for (final m in await account.select(account.metrics).get()) m.key: m.id,
    };
    final metrics = <Map<String, dynamic>>[];
    for (final m in await live('metrics')) {
      final key = m['key'] as String;
      final id = metricIdFor(userId, key);
      metricKeys[m['id'] as String] = key;
      metricIds[m['id'] as String] = accountMetrics[key] ?? id;
      if (accountMetrics[key] == null || accountMetrics[key] == id) {
        metrics.add(moved(m, id));
      }
    }
    await put('metrics', metrics);

    // Tiles are unique by key too. Every account already has the two fixed
    // ones; any other tile stays separate, under a free key.
    final accountTiles = await rowsAsJson(account, 'tiles');
    final byKey = {for (final t in accountTiles) t['key']: t['id'] as String};
    final next = accountTiles.fold(0, (max, t) {
      final p = t['position'] as int;
      return p >= max ? p + 1 : max;
    });
    final tileIds = <String, String>{};
    final tiles = <Map<String, dynamic>>[];
    for (final t in await live('tiles')) {
      final old = t['id'] as String;
      final key = t['key'] as String;
      final id = importedId(userId, old);
      if (_fixedKeys.contains(key) && byKey[key] != null) {
        tileIds[old] = byKey[key]!;
        continue;
      }
      tileIds[old] = id;
      final taken = byKey[key] != null && byKey[key] != id;
      tiles.add({
        ...moved(t, id),
        'key': taken ? '${key}_${id.substring(0, 6)}' : key,
        'position': next + (t['position'] as int),
      });
    }
    await put('tiles', tiles);

    final routineIds = <String, String>{};
    Map<String, dynamic> onTile(Map<String, dynamic> row) => {
      ...moved(row, importedId(userId, row['id'] as String)),
      'tile_id': tileIds[row['tile_id']],
    };
    final routines = <Map<String, dynamic>>[];
    for (final r in await live('routines')) {
      routines.add(onTile(r));
      routineIds[r['id'] as String] = importedId(userId, r['id'] as String);
    }
    await put('routines', routines);
    await put('items', [for (final r in await live('items')) onTile(r)]);
    await put('events', [for (final r in await live('events')) onTile(r)]);
    await put('routine_logs', [
      for (final l in await live('routine_logs'))
        if (routineIds[l['routine_id']] case final routine?)
          {
            ...moved(l, routineLogId(routine, l['done_on'] as String)),
            'routine_id': routine,
          },
    ]);
    await put('metric_entries', [
      for (final e in await live('metric_entries'))
        if (metricIds[e['metric_id']] case final metric?)
          {
            ...moved(
              e,
              _entryId(e, metricKeys[e['metric_id']]!, profile, userId),
            ),
            'metric_id': metric,
          },
    ]);
    await put('pantry_items', [
      for (final p in await live('pantry_items'))
        moved(p, importedId(userId, p['id'] as String)),
    ]);
    // Facts of an account live only on the server.
    for (final f in await live('memory_facts')) {
      final id = importedId(userId, f['id'] as String);
      await account.enqueue('memory_facts', id, 'upsert', moved(f, id));
    }

    await _copyProfile(profile, account, userId, stamp);
    final last = await account
        .customSelect('SELECT max(id) AS id FROM outbox')
        .getSingle();
    await account.setCursor(
      importMarker,
      jsonEncode({
        'until': last.read<int>('id'),
        'refused': false,
        'copied': copied,
      }),
    );
  });
}

bool _isLater(String? a, Object? b) =>
    a != null && b is String && DateTime.parse(a).isAfter(DateTime.parse(b));

/// The slider keeps one entry per day under an id made of user, metric and
/// day; the account must get its own version of that id, so moving the
/// slider again that day changes this entry.
String _entryId(
  Map<String, dynamic> entry,
  String key,
  Profile profile,
  String userId,
) {
  final at = DateTime.parse(entry['recorded_at'] as String).toLocal();
  final day = isoDay(userDay(at, profile.dayRollover));
  return entry['id'] == sliderEntryId(profile.id, key, day)
      ? sliderEntryId(userId, key, day)
      : importedId(userId, entry['id'] as String);
}

/// Name, hours and the first-run flag, only for an account that was never
/// set up; a used account keeps its own.
Future<void> _copyProfile(
  Profile from,
  LocalDb account,
  String userId,
  String stamp,
) async {
  final to = await account.select(account.profiles).getSingle();
  if (to.onboardedAt != null) return;
  await account.patchRow('profiles', userId, {
    'display_name': ?from.displayName,
    'day_start': from.dayStart,
    'evening_start': from.eveningStart,
    'quiet_from': from.quietFrom,
    'quiet_to': from.quietTo,
    'settings': jsonDecode(from.settings),
    'onboarded_at': stamp,
  });
}

Future<Map<String, dynamic>?> _marker(LocalDb account) async {
  final text = await account.cursor(importMarker);
  return text == null ? null : jsonDecode(text) as Map<String, dynamic>;
}

/// Called when the server refused a queued change for good: an import with
/// such a row must not delete the copy on the phone.
Future<void> noteRefusedChange(LocalDb account, int outboxId) async {
  final marker = await _marker(account);
  if (marker == null || outboxId > (marker['until'] as int)) return;
  await account.setCursor(
    importMarker,
    jsonEncode({...marker, 'refused': true}),
  );
}

enum ImportResult { none, waiting, done, refused }

/// Whether the queued import reached the server. Ends it either way: the
/// marker goes away once nothing of the import is left in the outbox.
Future<ImportResult> importResult(LocalDb account) async {
  final marker = await _marker(account);
  if (marker == null) return ImportResult.none;
  final waiting = await account
      .customSelect(
        'SELECT 1 FROM outbox WHERE id <= ? LIMIT 1',
        variables: [Variable.withInt(marker['until'] as int)],
      )
      .get();
  if (waiting.isNotEmpty) return ImportResult.waiting;
  return marker['refused'] == true ? ImportResult.refused : ImportResult.done;
}

/// Set while the local-mode file holds data, so without it signing in
/// never even opens that file.
const localDataPrefKey = 'local_data';

/// "Nie teraz" was chosen by this account: ask no more on start, only
/// offer it in Settings.
String importLaterPrefKey(String userId) => 'local_import_later_$userId';

/// What the app shows about local data after signing in.
class LocalImportState {
  const LocalImportState({this.count = 0, this.ask = false});

  /// Entries on the phone that can be moved; 0 = nothing to move.
  final int count;

  /// Ask before the dashboard opens.
  final bool ask;
}

/// Opens the local-mode file; tests use a database in memory.
final openOnDeviceDbProvider = Provider<OnDeviceDb Function()>(
  (ref) => OnDeviceDb.open,
);

class LocalImport extends AsyncNotifier<LocalImportState> {
  static const _nothing = LocalImportState();
  StreamSubscription<void>? _watch;

  SharedPreferences? get _prefs => ref.read(prefsProvider);

  @override
  FutureOr<LocalImportState> build() {
    ref.onDispose(() => _watch?.cancel());
    final userId = ref.watch(authUserProvider).value?.id;
    final account = ref.watch(localDbProvider);
    if (ref.watch(authServiceProvider) == null ||
        userId == null ||
        account == null ||
        !(ref.watch(prefsProvider)?.getBool(localDataPrefKey) ?? false)) {
      return _nothing;
    }
    return _look(account, userId);
  }

  Future<LocalImportState> _look(LocalDb account, String userId) async {
    if (await _finish(account)) return _nothing;
    final count = await _withLocal(_countEntries);
    if (count == 0) {
      await _prefs?.remove(localDataPrefKey);
      return _nothing;
    }
    final later = _prefs?.getBool(importLaterPrefKey(userId)) ?? false;
    return LocalImportState(count: count, ask: !later);
  }

  Future<T> _withLocal<T>(Future<T> Function(OnDeviceDb) use) async {
    final db = ref.read(openOnDeviceDbProvider)();
    try {
      return await use(db);
    } finally {
      await db.close();
    }
  }

  static const _ownTiles =
      'SELECT count(*) FROM tiles WHERE key NOT IN '
      "('today', 'bare_minimum')";

  /// Entries, plus own tiles (the two fixed ones are not worth asking).
  static Future<int> _countEntries(OnDeviceDb db) async {
    final row = await db
        .customSelect(
          [
            for (final t in ['items', 'routines', 'events', 'metric_entries'])
              'SELECT count(*) AS n FROM $t WHERE deleted_at IS NULL',
            'SELECT count(*) FROM pantry_items',
            'SELECT count(*) FROM memory_facts',
            _ownTiles,
          ].join(' UNION ALL '),
        )
        .get();
    return row.fold<int>(0, (sum, r) => sum + r.read<int>('n'));
  }

  /// True while an import is under way or when it has just ended well: the
  /// copy on the phone is then removed. After a refusal the copy stays and
  /// the import can be repeated.
  Future<bool> _finish(LocalDb account) async {
    switch (await importResult(account)) {
      case ImportResult.none:
        return false;
      case ImportResult.waiting:
        _watch ??= account
            .tableUpdates(TableUpdateQuery.onTable(account.outbox))
            .listen((_) => unawaited(_check(account)));
        return true;
      case ImportResult.done:
        final copied = (await _marker(account))?['copied'];
        final emptied = await _withLocal((db) async {
          // Used again without an account meanwhile: something newer is
          // there, so nothing is deleted and moving is offered again.
          if (await localFingerprint(db) != copied) return false;
          await db.wipe();
          return true;
        });
        if (!emptied) {
          await account.clearCursor(importMarker);
          return false;
        }
        await _prefs?.remove(localDataPrefKey);
        await account.clearCursor(importMarker);
        return true;
      case ImportResult.refused:
        await account.clearCursor(importMarker);
        return false;
    }
  }

  bool _checking = false;

  /// After each change of the outbox: ended yet? Never asks again in the
  /// middle of the session; after a refusal the next start does.
  Future<void> _check(LocalDb account) async {
    if (_checking) return;
    _checking = true;
    try {
      if (await importResult(account) == ImportResult.waiting) return;
      await _watch?.cancel();
      _watch = null;
      if (await _finish(account)) return;
      final count = await _withLocal(_countEntries);
      if (ref.mounted) state = AsyncData(LocalImportState(count: count));
    } finally {
      _checking = false;
    }
  }

  /// Moves the data. Needs a connection; throws when there is none, with
  /// nothing changed. Sending goes on in the background after that.
  Future<void> start() async {
    final userId = ref.read(authUserProvider).value?.id;
    final account = ref.read(localDbProvider);
    final sync = ref.read(syncServiceProvider);
    if (userId == null || account == null || sync == null) return;
    // The account's tiles and metrics must be known first (unique keys).
    await sync.pull();
    if (await account.select(account.profiles).getSingleOrNull() == null) {
      throw StateError('no profile yet');
    }
    await _withLocal(
      (local) => copyToAccount(local, account, userId, DateTime.now()),
    );
    state = const AsyncData(_nothing);
    await _finish(account); // starts watching the outbox
    unawaited(sync.syncNow());
  }

  Future<void> later() async {
    final userId = ref.read(authUserProvider).value?.id;
    if (userId == null) return;
    await _prefs?.setBool(importLaterPrefKey(userId), true);
    state = AsyncData(LocalImportState(count: state.value?.count ?? 0));
  }
}

final localImportProvider =
    AsyncNotifierProvider<LocalImport, LocalImportState>(LocalImport.new);
