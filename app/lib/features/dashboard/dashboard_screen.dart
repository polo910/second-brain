import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../../data/device_timezone.dart';
import '../../data/last_seen.dart';
import '../../data/local_db.dart';
import '../../data/prefs.dart';
import '../../data/realtime.dart';
import '../../data/sync.dart';
import '../../data/tile.dart';
import '../../data/today_widget.dart';
import '../../l10n/app_localizations.dart';
import '../../notifications/notification_service.dart';
import '../../notifications/permission_explainer.dart';
import '../../notifications/push_tokens.dart';
import '../../theme/app_theme.dart';
import '../../theme/radii.dart';
import '../../theme/tokens.dart';
import '../../tiles/block_data.dart';
import '../../tiles/blocks.dart';
import '../../tiles/icons.dart';
import '../../tiles/soft_body.dart';
import '../../tiles/soft_body_simulator.dart';
import '../../tiles/soft_tile.dart';
import '../../tiles/soft_tile_painter.dart' show SoftBodyHandle;
import '../../tiles/tile_card.dart';
import '../../tiles/tile_semantics.dart';
import '../chat/chat_screen.dart';
import '../chat/mic_button.dart';
import '../local_mode/inbox.dart';
import '../local_mode/tile_forms.dart';
import '../onboarding/ai_consent.dart';
import '../settings/motion.dart';
import '../settings/physics_tuning.dart';
import '../settings/settings_screen.dart';
import '../tile_detail/tile_detail_sheet.dart';
import 'block_values.dart';
import 'grid_layout.dart';
import 'quick_add.dart';
import 'reorder.dart';
import 'sample_tiles.dart';

/// Tiles shown on the dashboard. Signed in: read from and written to the
/// local database (spec 8.6). Demo mode: sample tiles in memory.
class DashboardTiles extends Notifier<List<Tile>> {
  DashboardTiles([this.initial]);
  final List<Tile>? initial;
  LocalDb? _db;

  @override
  List<Tile> build() {
    if (initial != null) return initial!;
    final db = _db = ref.watch(localDbProvider);
    if (db == null) return sampleTiles;
    final sub = db.watchTiles().listen((tiles) => state = tiles);
    ref.onDispose(sub.cancel);
    return const [];
  }

  /// Shows [next] at once and saves the tiles that changed.
  void _commit(List<Tile> next) {
    final before = {for (final t in state) t.id: t};
    state = next;
    final changed = [
      for (final t in next)
        if (!identical(before[t.id], t)) t,
    ];
    final db = _db;
    if (changed.isEmpty || db == null) return;
    unawaited(
      db
          .saveTiles(changed, previous: before)
          .then((_) => ref.read(syncServiceProvider)?.syncNow()),
    );
  }

  /// New order of draggable tiles after a drop or "Przesuń wyżej/niżej".
  /// Saved locally and sent as one `reorder_tiles(ids)` call (spec 4.5).
  void reorder(List<String> ids, String movedId) {
    final before = {for (final t in state) t.id: t};
    state = applyReorder(state, ids, movedId);
    final db = _db;
    if (db == null) return;
    final changed = [
      for (final t in state)
        if (!identical(before[t.id], t)) t,
    ];
    unawaited(
      db
          .saveReorder(changed, ids)
          .then((_) => ref.read(syncServiceProvider)?.syncNow()),
    );
  }

  void _update(String id, Tile Function(Tile) f) =>
      _commit([for (final t in state) t.id == id ? f(t) : t]);

  void rename(String id, String title) =>
      _update(id, (t) => t.copyWith(title: title));

  void setTint(String id, TileTint tint) =>
      _update(id, (t) => t.copyWith(tint: tint));

  void setSize(String id, TileSize size) =>
      _update(id, (t) => t.copyWith(size: size));

  void setTileState(String id, TileState value) =>
      _update(id, (t) => t.copyWith(state: value));

  /// Moves a draggable tile one place up (-1) or down (+1); the button
  /// alternative to dragging (spec 4.6, WCAG 2.5.7).
  void moveBy(String id, int delta) {
    final order = draggableOrder(state);
    final i = order.indexOf(id);
    final j = i + delta;
    if (i < 0 || j < 0 || j >= order.length) return;
    reorder(moveTo(order, id, j), id);
  }
}

final dashboardTilesProvider = NotifierProvider<DashboardTiles, List<Tile>>(
  DashboardTiles.new,
);

/// Long press before a tile can be dragged (spec 4.5).
const dragDelay = Duration(milliseconds: 400);

/// How often the open dashboard retries what waits offline (spec 2 B).
const queueRetryInterval = Duration(seconds: 30);

/// Autoscroll while dragging: zone at the list's top and bottom edge and
/// the fastest step per 16 ms tick (~750 px/s at the very edge).
const autoScrollEdge = 72.0;
const autoScrollMaxStep = 12.0;

/// How fast a long-pressed tile grows when picked up and shrinks on drop.
const liftDuration = Duration(milliseconds: 180);

/// Spring-like move of tiles to new slots after a reorder or drop.
const reorderDuration = Duration(milliseconds: 420);

/// Current time; overridden in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Parts of the day the greeting follows (spec 4.5).
enum DayPart { morning, afternoon, evening, night }

DayPart dayPartOf(DateTime now) => switch (now.hour) {
  >= 4 && < 12 => DayPart.morning,
  >= 12 && < 18 => DayPart.afternoon,
  >= 18 && < 22 => DayPart.evening,
  _ => DayPart.night,
};

/// Greeting by time of day.
String greetingFor(DateTime now, AppLocalizations l10n) =>
    switch (dayPartOf(now)) {
      DayPart.morning => l10n.greetingMorning,
      DayPart.afternoon => l10n.greetingAfternoon,
      DayPart.evening => l10n.greetingEvening,
      DayPart.night => l10n.greetingNight,
    };

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => DashboardScreenState();
}

class DashboardScreenState extends ConsumerState<DashboardScreen>
    with SingleTickerProviderStateMixin {
  late final simulator = SoftBodySimulator(this);

  /// Last computed layout (for finding neighbors of a touched tile).
  GridLayout? layout;

  late final AppLifecycleListener _lifecycle;
  NotificationService? _notifications;
  StreamSubscription<void>? _notificationWatch;
  StreamSubscription<String>? _pushTokens;
  Timer? _tick;

  /// The time the clock-dependent state (block values, widget data,
  /// greeting) was last brought up to date. Set on the first build and by
  /// the clock check only — an unrelated rebuild after 04:00 (e.g. the
  /// nightly refresh changing tiles) must not hide the new day from it.
  DateTime? _shownAt;

  @override
  void initState() {
    super.initState();
    // Catch up with the server on start and whenever the app comes back.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.read(localDbProvider)?.readAgain();
        _sync();
      },
    );
    // What waits offline goes out once the connection is back, also while
    // the app stays open (spec 2 B, 3); a no-op when nothing waits.
    // Also catches up with the clock: a new day, an expired AI text (4.2).
    _tick = Timer.periodic(queueRetryInterval, (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state != null && state != AppLifecycleState.resumed) return;
      unawaited(ref.read(quickAddProvider).retryQueued());
      unawaited(_catchUpWithClock());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sync();
      _startNotifications();
    });
  }

  /// Recomputes what depends on the clock alone once a new user day
  /// began or an AI text expired since the last build (spec 4.2), and
  /// rebuilds for a new part of the day (greeting, 4.5) — nothing
  /// changes in the database then, so nothing else would.
  Future<void> _catchUpWithClock() async {
    final from = _shownAt;
    final db = ref.read(localDbProvider);
    final profile = await db?.select(db.profiles).getSingleOrNull();
    if (!mounted || from == null) return;
    final now = ref.read(clockProvider)();
    final tiles = ref.read(dashboardTilesProvider);
    final rollover = profile?.dayRollover ?? '04:00';
    final stale = timeBoundaryPassed(from, now, rollover, tiles);
    if (!stale && dayPartOf(from) == dayPartOf(now)) return;
    if (stale && db != null) {
      await db.newDay();
      if (!mounted) return;
      ref.invalidate(computedBlockValuesProvider);
      // The home screen widget shows the new day too (spec 3, stage 6).
      ref.invalidate(todayWidgetSyncProvider);
    }
    setState(() => _shownAt = now);
  }

  void _sync() {
    if (!mounted) return;
    unawaited(_catchUpWithClock());
    final db = ref.read(localDbProvider);
    final userId = ref.read(authUserProvider).value?.id;
    if (db != null && userId != null) {
      // Active again: the backend refreshes tiles and plans digests (11).
      unawaited(markSeen(db, userId, ref.read(clockProvider)()));
      // Travel or a new zone: update the profile and re-plan (8.6).
      unawaited(
        syncTimezone(db, userId, ref.read(deviceTimezoneProvider)).then((
          changed,
        ) {
          if (changed && mounted) unawaited(_notifications?.refresh());
        }),
      );
    }
    unawaited(ref.read(syncServiceProvider)?.syncNow());
    // Entries saved offline get sorted once the server answers (spec 2 B).
    unawaited(ref.read(quickAddProvider).retryPending());
    unawaited(_notifications?.refresh());
  }

  /// Local reminders (spec 11), only with a local database (not in demo).
  void _startNotifications() {
    final db = ref.read(localDbProvider);
    if (!mounted || db == null) return;
    final service = NotificationService(
      db,
      ref.read(notificationSchedulerProvider),
      AppLocalizations.of(context),
      ref.read(clockProvider),
      explain: (title) => mounted
          ? explainNotificationPermission(
              context,
              ref.read(prefsProvider),
              title,
            )
          : Future.value(),
    );
    _notifications = service;
    _notificationWatch = service.watch();
    unawaited(service.refresh());
    // Server pushes (events, digest) need the device token (spec 11).
    final tokens = ref.read(pushTokenRegistrarProvider)?.start();
    unawaited(
      tokens?.then((sub) {
        if (mounted) {
          _pushTokens = sub;
        } else {
          unawaited(sub.cancel());
        }
      }),
    );
  }

  @override
  void dispose() {
    unawaited(_notificationWatch?.cancel());
    unawaited(_pushTokens?.cancel());
    _lifecycle.dispose();
    _tick?.cancel();
    _settle?.cancel();
    _autoScroll?.cancel();
    scroll.dispose();
    simulator.dispose();
    super.dispose();
  }

  /// Gives [tileId] and its neighbors soft bodies; returns them by id.
  /// Set on every build from system + app setting (spec 5.3).
  bool reduceMotion = false;

  Map<String, SoftBody> activateAround(String tileId) {
    final current = layout;
    if (current == null || reduceMotion) return {};
    final ids = {tileId, ...neighborsOf(current, tileId)};
    return {
      for (final p in current.placements)
        if (ids.contains(p.tile.id))
          p.tile.id: simulator.activate(
            p.tile.id,
            p.rect.size,
            tileRadius(p.size),
          ),
    };
  }

  /// Tile being dragged and the tentative order of draggable tiles.
  String? draggingId;
  List<String>? dragOrder;

  /// Tile just dropped: still painted on top while it slides into its
  /// slot, so it does not dive under a neighbor mid-way (D1).
  String? settlingId;
  Timer? _settle;
  List<String>? _orderAtStart;
  Offset _dragTopLeft = Offset.zero;
  Offset _startTopLeft = Offset.zero;
  Offset _fingerStart = Offset.zero;
  Offset _lastTopLeft = Offset.zero;
  Offset _lastVelocity = Offset.zero;
  Duration _lastMoveTime = Duration.zero;

  /// The dashboard list; scrolls by itself while a dragged tile is held
  /// near its top or bottom edge (Dziennik 0.11: autoscroll).
  final scroll = ScrollController();
  final _listKey = GlobalKey();
  Timer? _autoScroll;
  double _scrollAtStart = 0;
  Offset _finger = Offset.zero;

  double get _scrollOffset => scroll.hasClients ? scroll.offset : 0;

  /// Scroll step for one 16 ms tick: up to [autoScrollMaxStep] px, more the
  /// deeper the finger is in the [autoScrollEdge] zone; 0 outside it.
  double _autoScrollStep() {
    final box = _listKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return 0;
    final top = box.localToGlobal(Offset.zero).dy;
    final bottom = top + box.size.height;
    final y = _finger.dy;
    if (y < top + autoScrollEdge) {
      return -autoScrollMaxStep *
          ((top + autoScrollEdge - y) / autoScrollEdge).clamp(0, 1);
    }
    if (y > bottom - autoScrollEdge) {
      return autoScrollMaxStep *
          ((y - (bottom - autoScrollEdge)) / autoScrollEdge).clamp(0, 1);
    }
    return 0;
  }

  void _tickAutoScroll(Timer t) {
    if (draggingId == null || !scroll.hasClients || !mounted) {
      t.cancel();
      _autoScroll = null;
      return;
    }
    final step = _autoScrollStep();
    if (step == 0) return;
    final pos = scroll.position;
    final next = (pos.pixels + step).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    if (next == pos.pixels) return;
    scroll.jumpTo(next);
    updateDrag(_finger); // the tile stays under the finger
  }

  Widget _dragGestures(TilePlacement p, Widget child) {
    if (!isDraggable(p.tile)) return child;
    return RawGestureDetector(
      // Screen readers use "Przesuń wyżej / niżej" in the tile view.
      excludeFromSemantics: true,
      gestures: {
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(duration: dragDelay),
              (r) => r
                ..onLongPressStart = ((d) => startDrag(p, d.globalPosition))
                ..onLongPressMoveUpdate = ((d) => updateDrag(d.globalPosition))
                ..onLongPressEnd = ((_) => endDrag())
                ..onLongPressCancel = endDrag,
            ),
      },
      child: child,
    );
  }

  void startDrag(TilePlacement p, Offset finger) {
    if (ref.read(hapticsSettingProvider)) {
      unawaited(HapticFeedback.selectionClick());
    }
    final order = draggableOrder(ref.read(dashboardTilesProvider));
    setState(() {
      draggingId = p.tile.id;
      dragOrder = order;
      _orderAtStart = order;
      _startTopLeft = _dragTopLeft = _lastTopLeft = p.rect.topLeft;
      _fingerStart = finger;
      _lastVelocity = Offset.zero;
    });
    _lastMoveTime = Duration.zero;
    _finger = finger;
    _scrollAtStart = _scrollOffset;
    _autoScroll?.cancel();
    _autoScroll = Timer.periodic(
      const Duration(milliseconds: 16),
      _tickAutoScroll,
    );
  }

  void updateDrag(Offset finger) {
    final id = draggingId;
    final order = dragOrder;
    final current = layout;
    if (id == null || order == null || current == null) return;
    final placement = current.placements
        .where((p) => p.tile.id == id)
        .firstOrNull;
    if (placement == null) return;
    _finger = finger;
    final topLeft =
        _startTopLeft +
        (finger - _fingerStart) +
        Offset(0, _scrollOffset - _scrollAtStart);

    // Outline reacts to acceleration (spec 5.2). Sampled once per frame
    // on the frame clock: several pointer events arrive within the same
    // frame, microseconds apart, and dividing by such a dt twice gave
    // huge accelerations that slammed the outline (flicker, D1).
    final now = SchedulerBinding.instance.currentSystemFrameTimeStamp;
    final dt = (now - _lastMoveTime).inMicroseconds / 1e6;
    if (_lastMoveTime == Duration.zero) {
      _lastMoveTime = now;
      _lastTopLeft = topLeft;
    } else if (dt > 0) {
      final velocity = (topLeft - _lastTopLeft) / dt;
      final accel = (velocity - _lastVelocity) / dt;
      if (!reduceMotion) {
        simulator
            .activate(id, placement.rect.size, tileRadius(placement.size))
            .drag(accel);
      }
      _lastVelocity = velocity;
      _lastMoveTime = now;
      _lastTopLeft = topLeft;
    }

    final size = placement.rect.size;
    final center = topLeft + Offset(size.width / 2, size.height / 2);
    final target = dropIndex(current, order, id, center);
    setState(() {
      _dragTopLeft = topLeft;
      if (target != null && order[target] != id) {
        bumpBetween(id, order[target]);
        dragOrder = moveTo(order, id, target);
      }
    });
  }

  void endDrag() {
    final id = draggingId;
    final order = dragOrder;
    if (id == null || order == null) return;
    // Haptics on drop too, like picking up (7.15).
    if (ref.read(hapticsSettingProvider)) {
      unawaited(HapticFeedback.lightImpact());
    }
    _autoScroll?.cancel();
    _autoScroll = null;
    simulator.handleFor(id).body?.drag(Offset.zero);
    if (!_sameOrder(order, _orderAtStart)) {
      ref.read(dashboardTilesProvider.notifier).reorder(order, id);
    }
    _settle?.cancel();
    _settle = Timer(reorderDuration, () {
      if (mounted) setState(() => settlingId = null);
    });
    setState(() {
      draggingId = null;
      dragOrder = null;
      _orderAtStart = null;
      settlingId = id;
    });
  }

  /// A sync may archive, pin or remove the dragged tile; its gesture
  /// handlers are gone with it, so the drag ends here. Tiles added
  /// meanwhile join the tentative order at the end.
  void _dropStaleDrag(List<Tile> tiles) {
    final order = dragOrder;
    if (order == null) return;
    final now = draggableOrder(tiles);
    if (!now.contains(draggingId)) {
      draggingId = null;
      dragOrder = null;
      _orderAtStart = null;
      return;
    }
    if (_sameOrder(now..sort(), [...order]..sort())) return;
    dragOrder = [
      for (final id in order)
        if (now.contains(id)) id,
      for (final id in now)
        if (!order.contains(id)) id,
    ];
  }

  static bool _sameOrder(List<String> a, List<String>? b) {
    if (b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Tiles gone from the grid that are still soaking away (5.2 pkt 5).
  final _leaving = <String, TilePlacement>{};

  void _trackLeaving(GridLayout? previous, GridLayout now) {
    final ids = {for (final p in now.placements) p.tile.id};
    _leaving.removeWhere((id, _) => ids.contains(id)); // back (undo)
    if (previous == null) return;
    for (final p in previous.placements) {
      final id = p.tile.id;
      if (ids.contains(id) || _leaving.containsKey(id)) continue;
      _leaving[id] = p;
      Timer(soakDuration, () {
        if (mounted && _leaving[id] == p) setState(() => _leaving.remove(id));
      });
    }
  }

  /// What a tile shows, to spot tiles the AI changed during a chat.
  Map<String, Object> _contents() {
    final values = ref.read(blockDataProvider);
    return {
      for (final t in ref.read(dashboardTilesProvider))
        t.id: (
          t.title,
          t.statusText,
          t.nextUp?.text,
          _TileValues(values[t.id] ?? const []),
        ),
    };
  }

  /// Delay before changed tiles fill up: the chat route is closing.
  static const fillDelay = Duration(milliseconds: 350);

  /// Opens the chat; afterwards every tile whose contents changed briefly
  /// swells, so it is visible where things went (spec 5.3).
  Future<void> chatAndFill() async {
    final before = _contents();
    await openChat(context, ref);
    if (!mounted) return;
    final after = _contents();
    final changed = [
      for (final e in after.entries)
        if (before.containsKey(e.key) && before[e.key] != e.value) e.key,
    ];
    if (changed.isEmpty || reduceMotion) return;
    Timer(fillDelay, () {
      if (!mounted) return;
      for (final p in layout?.placements ?? const <TilePlacement>[]) {
        if (!changed.contains(p.tile.id)) continue;
        simulator
            .activate(p.tile.id, p.rect.size, tileRadius(p.size))
            .swell(0.04 * p.rect.size.shortestSide * 13);
      }
    });
  }

  /// Tile ids already shown; tiles not in it appear with the drop animation.
  Set<String>? _seen;

  bool _isNew(String id) {
    final seen = _seen;
    if (seen == null || seen.contains(id)) return false;
    seen.add(id);
    // Outline wobbles while the tile grows.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) activateAround(id)[id]?.displaceAll(3);
    });
    return true;
  }

  void press(String tileId, Offset local) {
    activateAround(tileId)[tileId]?.press(local);
  }

  void release(String tileId) {
    simulator.handleFor(tileId).body?.release();
  }

  /// Dragged tile [a] touches tile [b]: both dent where they meet.
  void bumpBetween(String a, String b) {
    final rects = {
      for (final p in layout?.placements ?? const <TilePlacement>[])
        p.tile.id: p.rect,
    };
    final ra = rects[a];
    final rb = rects[b];
    if (ra == null || rb == null) return;
    final bodies = activateAround(a)..addAll(activateAround(b));
    final contact = Offset(
      (ra.center.dx + rb.center.dx) / 2,
      (ra.center.dy + rb.center.dy) / 2,
    );
    bodies[a]?.bump(contact - ra.topLeft);
    bodies[b]?.bump(contact - rb.topLeft);
  }

  /// Tiles in the drag order, kept while neither changes: the same Tile
  /// objects let unchanged tiles skip rebuilding on drag frames (29.4).
  ({List<Tile> tiles, List<String> order, List<Tile> shown})? _ordered;

  List<Tile> _shownInOrder(List<Tile> tiles, List<String> order) {
    final last = _ordered;
    if (last != null &&
        identical(last.tiles, tiles) &&
        listEquals(last.order, order)) {
      return last.shown;
    }
    final shown = withOrder(tiles, order);
    _ordered = (tiles: tiles, order: order, shown: shown);
    return shown;
  }

  /// Grid layouts computed (performance test, 29.5).
  @visibleForTesting
  int layoutCount = 0;

  ({List<Tile> tiles, double width, double scale, GridLayout layout})?
  _layoutMemo;

  /// The grid layout, computed again only when the tiles, their order, the
  /// width or the text scale change (29.5).
  GridLayout _layoutFor(List<Tile> tiles, double width, double scale) {
    final m = _layoutMemo;
    if (m != null &&
        identical(m.tiles, tiles) &&
        m.width == width &&
        m.scale == scale) {
      return m.layout;
    }
    layoutCount++;
    final layout = layoutGrid(tiles, width, heightScale: scale);
    _layoutMemo = (tiles: tiles, width: width, scale: scale, layout: layout);
    return layout;
  }

  /// Scaffold under the dashboard's own messenger; the tile panel opens
  /// from its context so undo bars stay on the dashboard (D2).
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Last tile widget per id. Handed back unchanged while nothing it shows
  /// changed, so a drag frame rebuilds the dashboard but not every tile
  /// (29.4). The clock counts by the minute, like the tiles show it.
  final _tileCache =
      <
        String,
        ({
          TilePlacement placement,
          DateTime now,
          bool appear,
          bool reduceMotion,
          DashboardTile widget,
        })
      >{};

  DashboardTile _tileFor(
    TilePlacement p,
    DateTime now, {
    required bool appear,
  }) {
    final id = p.tile.id;
    final cached = _tileCache[id];
    if (cached != null &&
        cached.placement.rect == p.rect &&
        cached.placement.size == p.size &&
        cached.placement.stretched == p.stretched &&
        sameMinute(cached.now, now) &&
        cached.appear == appear &&
        cached.reduceMotion == reduceMotion &&
        sameTile(cached.placement.tile, p.tile)) {
      // A sync hands over new but equal tiles: keep the widget and
      // remember the new object, so later frames take the fast path.
      _tileCache[id] = (
        placement: p,
        now: cached.now,
        appear: appear,
        reduceMotion: reduceMotion,
        widget: cached.widget,
      );
      return cached.widget;
    }
    final widget = DashboardTile(
      placement: p,
      now: now,
      handle: simulator.handleFor(id),
      appear: appear,
      onPress: (local) => press(id, local),
      onRelease: () => release(id),
      onTap: () {
        final context = _scaffoldKey.currentContext;
        if (context != null) unawaited(openTileDetail(context, id));
      },
      reduceMotion: reduceMotion,
    );
    _tileCache[id] = (
      placement: p,
      now: now,
      appear: appear,
      reduceMotion: reduceMotion,
      widget: widget,
    );
    return widget;
  }

  /// Builds of the whole dashboard (performance test, 8.8).
  @visibleForTesting
  int buildCount = 0;

  @override
  Widget build(BuildContext context) {
    buildCount++;
    final l10n = AppLocalizations.of(context);
    final tiles = ref.watch(dashboardTilesProvider);
    _dropStaleDrag(tiles);
    final now = ref.watch(clockProvider)();
    _shownAt ??= now;
    reduceMotion = reduceMotionOf(context, ref);
    // Turned on mid-wobble: no physics from now on (spec 5.3).
    if (reduceMotion) simulator.stopAll();
    simulator.params = ref.watch(softBodyParamsProvider);
    // Keeps the Realtime subscription alive while the dashboard is shown.
    ref.watch(realtimeSyncProvider);
    // Keeps the system widget's "Na dziś" data up to date.
    ref.watch(todayWidgetSyncProvider);

    // Its own messenger: undo bars belong to the dashboard and do not
    // follow onto pushed screens (settings, physics tuning; D2).
    return ScaffoldMessenger(
      child: Builder(
        builder: (context) => Scaffold(
          key: _scaffoldKey,
          body: SafeArea(
            bottom: false,
            child: ListView(
              key: _listKey,
              controller: scroll,
              // The last tile scrolls fully above the "Rozmowa" button and the
              // system navigation bar (edge to edge).
              padding: EdgeInsets.only(
                bottom:
                    chatButtonClearance + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(gridMargin, 16, 4, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          greetingFor(now, l10n),
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.settingsTitle,
                        icon: Icon(
                          AppIcons.gear,
                          color: AppColors.of(context).textMuted,
                        ),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(gridMargin, 0, gridMargin, 20),
                  child: Column(children: [QuickAddField(), InboxButton()]),
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final order = dragOrder;
                    final shown = order == null
                        ? tiles
                        : _shownInOrder(tiles, order);
                    final previous = this.layout;
                    final layout = this.layout = _layoutFor(
                      shown,
                      constraints.maxWidth,
                      MediaQuery.textScalerOf(context).scale(1),
                    );
                    _trackLeaving(previous, layout);
                    final firstBuild = _seen == null;
                    // The dragged (or just dropped) tile is painted last, above
                    // the others.
                    bool onTop(TilePlacement p) =>
                        p.tile.id == draggingId || p.tile.id == settlingId;
                    final placements = [
                      ...layout.placements.where((p) => !onTop(p)),
                      ...layout.placements.where(onTop),
                    ];
                    final grid = SizedBox(
                      height: layout.height,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Removed tiles shrink and soak in, under the rest.
                          for (final p in _leaving.values)
                            Positioned.fromRect(
                              key: ValueKey('leaving-${p.tile.id}'),
                              rect: p.rect,
                              child: SoakAway(
                                reduceMotion: reduceMotion,
                                child: DashboardTile(
                                  placement: p,
                                  now: now,
                                  handle: simulator.handleFor(p.tile.id),
                                  appear: false,
                                  onPress: (_) {},
                                  onRelease: () {},
                                  onTap: () {},
                                  reduceMotion: reduceMotion,
                                ),
                              ),
                            ),
                          for (final p in placements)
                            AnimatedPositioned.fromRect(
                              key: ValueKey(p.tile.id),
                              duration: p.tile.id == draggingId || reduceMotion
                                  ? Duration.zero
                                  : reorderDuration,
                              curve: Curves.easeOutBack,
                              rect: p.tile.id == draggingId
                                  ? _dragTopLeft & p.rect.size
                                  : p.rect,
                              child: _dragGestures(
                                p,
                                // Picked up: slightly bigger while it follows
                                // the finger, settles back when dropped (7.13).
                                AnimatedScale(
                                  key: Key('lift-${p.tile.id}'),
                                  scale:
                                      p.tile.id == draggingId && !reduceMotion
                                      ? simulator.params.liftScale
                                      : 1,
                                  duration: liftDuration,
                                  curve: Curves.easeOutBack,
                                  child: _tileFor(
                                    p,
                                    now,
                                    appear: _isNew(p.tile.id),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                    if (firstBuild) _seen = {for (final t in tiles) t.id};
                    _tileCache.removeWhere(
                      (id, _) => !layout.placements.any((p) => p.tile.id == id),
                    );
                    return grid;
                  },
                ),
                const TileActions(),
              ],
            ),
          ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerFloat,
          floatingActionButton: ChatButton(
            // Consent is asked first (spec 12).
            onPressed: chatAndFill,
          ),
        ),
      ),
    );
  }
}

/// How long a removed tile takes to shrink and soak in (spec 5.2 pkt 5).
const soakDuration = Duration(milliseconds: 320);

/// A removed tile shrinking and fading, like water soaking in; with
/// reduced motion only the fade (spec 5.3). Not touchable.
class SoakAway extends StatelessWidget {
  const SoakAway({super.key, required this.reduceMotion, required this.child});
  final bool reduceMotion;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: soakDuration,
        curve: Curves.easeIn,
        builder: (context, v, child) => Opacity(
          opacity: v,
          child: reduceMotion ? child : Transform.scale(scale: v, child: child),
        ),
        child: child,
      ),
    ),
  );
}

/// Block values of one tile, compared by value: a change in another tile
/// (or the same values computed again) does not rebuild this one.
class _TileValues {
  const _TileValues(this.values);
  final List<BlockData?> values;

  @override
  bool operator ==(Object other) =>
      other is _TileValues && listEquals(other.values, values);

  @override
  int get hashCode => Object.hashAll(values);
}

/// The same tile data. Drag frames pass the same objects (fast path); a
/// sync or refresh builds new ones, compared by value so only tiles that
/// really changed rebuild.
bool sameTile(Tile a, Tile b) =>
    identical(a, b) || jsonEncode(a.toJson()) == jsonEncode(b.toJson());

/// Same calendar minute (tiles show time to the minute at most).
bool sameMinute(DateTime a, DateTime b) =>
    a.year == b.year &&
    a.month == b.month &&
    a.day == b.day &&
    a.hour == b.hour &&
    a.minute == b.minute;

/// Builds per tile id (performance test, 8.8).
@visibleForTesting
final debugTileBuilds = <String, int>{};

/// One dashboard tile with its blocks. Watches only its own block values,
/// so checking an entry rebuilds this tile, not the dashboard (8.8).
class DashboardTile extends ConsumerWidget {
  const DashboardTile({
    super.key,
    required this.placement,
    required this.now,
    required this.handle,
    required this.appear,
    required this.onPress,
    required this.onRelease,
    required this.onTap,
    required this.reduceMotion,
  });

  final TilePlacement placement;
  final DateTime now;
  final SoftBodyHandle handle;
  final bool appear;
  final void Function(Offset local) onPress;
  final VoidCallback onRelease;
  final VoidCallback onTap;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = placement;
    assert(() {
      debugTileBuilds[p.tile.id] = (debugTileBuilds[p.tile.id] ?? 0) + 1;
      return true;
    }());
    final values = ref
        .watch(
          blockDataProvider.select(
            (m) => _TileValues(m[p.tile.id] ?? const []),
          ),
        )
        .values;
    final data = {p.tile.id: values};
    return SoftTile(
      tile: p.tile,
      size: p.size,
      handle: handle,
      appear: appear,
      complete: values.any(
        (v) => v is ProgressData && v.total > 0 && v.done >= v.total,
      ),
      onPress: onPress,
      onRelease: onRelease,
      onTap: onTap,
      reduceMotion: reduceMotion,
      haptics: ref.watch(hapticsSettingProvider),
      semanticLabel: tileSemanticLabel(
        tile: p.tile,
        data: values,
        now: now,
        l10n: AppLocalizations.of(context),
      ),
      children: _blocks(ref, p, data, now),
    );
  }
}

List<Widget> _blocks(
  WidgetRef ref,
  TilePlacement p,
  Map<String, List<BlockData?>> data,
  DateTime now,
) {
  final values = data[p.tile.id] ?? const [];
  return [
    for (var i = 0; i < p.tile.blocks.length; i++)
      ?buildBlock(
        tile: p.tile,
        block: p.tile.blocks[i],
        size: p.size,
        now: now,
        data: i < values.length ? values[i] : null,
        tileData: values,
        onToggle: (entry) =>
            ref.read(entryActionsProvider).toggle(p.tile.id, i, entry),
        onSlide: (value) => ref
            .read(entryActionsProvider)
            .setSlider(p.tile, p.tile.blocks[i], value),
      ),
  ];
}

/// "Wrzuć coś…" field (spec 8.2): the entry goes to quick_add (or the
/// local inbox offline) and a 6 s bar offers "Cofnij" (4.6).
class QuickAddField extends ConsumerStatefulWidget {
  const QuickAddField({super.key});

  @override
  ConsumerState<QuickAddField> createState() => _QuickAddFieldState();
}

class _QuickAddFieldState extends ConsumerState<QuickAddField> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    _controller.clear();
    final QuickOutcome? outcome;
    try {
      outcome = await ref.read(quickAddProvider).submit(text);
    } on Object {
      // Not saved (e.g. no free space): the text goes back to the field.
      if (mounted) _controller.text = text;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.localSaveFailed)));
      return;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    messenger.hideCurrentSnackBar();
    if (outcome == null) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.quickDemo)));
      return;
    }
    final message = outcome.later
        ? l10n.quickSavedLater
        : outcome.tileTitles.isEmpty
        ? l10n.quickSaved
        : l10n.quickAddedTo(outcome.tileTitles.join(', '));
    messenger.showSnackBar(
      SnackBar(
        duration: undoDuration,
        content: Text(message),
        action: SnackBarAction(label: l10n.undo, onPressed: outcome.undo),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return TextField(
      controller: _controller,
      enabled: !_sending,
      maxLength: 2000,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _submit(),
      style: textTheme.bodyMedium,
      decoration: InputDecoration(
        hintText: AppLocalizations.of(context).quickAddHint,
        hintStyle: textTheme.bodyMedium!.copyWith(color: tokens.textMuted),
        prefixIcon: Icon(AppIcons.plus, color: tokens.textMuted),
        suffixIcon: MicButton(controller: _controller),
        counterText: '',
        filled: true,
        fillColor: tokens.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.field),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

/// Opens the chat after making sure the user agreed to the AI (spec 12).
Future<void> openChat(
  BuildContext context,
  WidgetRef ref, {
  String? tileId,
  bool fromDigest = false,
}) async {
  // Local mode sends nothing to an AI, so there is nothing to agree to.
  if (!ref.read(localModeProvider) &&
      (!await ensureAiConsent(context, ref) || !context.mounted)) {
    return;
  }
  await Navigator.of(context).push(
    chatRevealRoute(
      // The app switch too, not only the system one (spec 5.3).
      reduceMotion:
          MediaQuery.disableAnimationsOf(context) ||
          ref.read(reduceMotionSettingProvider),
      builder: (_) => ChatScreen(tileId: tileId, fromDigest: fromDigest),
    ),
  );
}

/// A tap on a server push (spec 11): its `data` says what to open. The
/// evening summary (`type: digest`) opens the chat with the summary first
/// (spec 2 C); others just open the app. Called by the FCM handler once
/// Firebase is set up (see Blokery).
Future<void> openFromPush(
  BuildContext context,
  WidgetRef ref,
  Map<String, Object?> data,
) async {
  if (data['type'] == 'digest') {
    await openChat(context, ref, fromDigest: true);
  }
}

/// Duration of the "Rozmowa" button spreading into the chat (spec 5.3).
const chatRevealDuration = Duration(milliseconds: 450);

/// Route where the "Rozmowa" button spreads into the chat panel: the page
/// is clipped to a rounded rect growing from the button at the bottom
/// center to the whole screen (spec 5.3). Reduced motion: a fade.
PageRoute<void> chatRevealRoute({
  required WidgetBuilder builder,
  bool reduceMotion = false,
}) => PageRouteBuilder<void>(
  transitionDuration: reduceMotion
      ? const Duration(milliseconds: 200)
      : chatRevealDuration,
  reverseTransitionDuration: reduceMotion
      ? const Duration(milliseconds: 200)
      : const Duration(milliseconds: 300),
  pageBuilder: (context, _, _) => builder(context),
  transitionsBuilder: (context, animation, _, child) {
    if (reduceMotion) return FadeTransition(opacity: animation, child: child);
    final t = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return AnimatedBuilder(
      animation: t,
      builder: (context, child) => ClipRRect(
        key: const Key('chat-reveal'),
        clipper: ChatRevealClipper(
          t.value,
          bottomInset: MediaQuery.paddingOf(context).bottom,
        ),
        child: child,
      ),
      child: child,
    );
  },
);

/// Clip of [chatRevealRoute] at progress [t]: from the button (160 × 56,
/// bottom center, fully round) to the whole page (square corners).
class ChatRevealClipper extends CustomClipper<RRect> {
  ChatRevealClipper(this.t, {this.bottomInset = 0});
  final double t;
  final double bottomInset;

  static const buttonSize = Size(160, chatButtonHeight);

  @override
  RRect getClip(Size size) {
    final button = Rect.fromCenter(
      center: Offset(
        size.width / 2,
        size.height - bottomInset - 16 - buttonSize.height / 2,
      ),
      width: buttonSize.width,
      height: buttonSize.height,
    );
    final rect = Rect.lerp(button, Offset.zero & size, t)!;
    final radius = buttonSize.height / 2 * (1 - t);
    return RRect.fromRectAndRadius(rect, Radius.circular(radius));
  }

  @override
  bool shouldReclip(ChatRevealClipper old) =>
      old.t != t || old.bottomInset != bottomInset;
}

/// Height of the floating "Rozmowa" button (Material 3 extended FAB is fixed
/// at 56 regardless of text size).
const chatButtonHeight = 56.0;

/// Space the dashboard list keeps free at the bottom, above the system inset:
/// button + its float margin (16) + a gap above it (16).
const chatButtonClearance = chatButtonHeight + 16 + 16;

/// Floating "Rozmowa" button.
class ChatButton extends StatelessWidget {
  const ChatButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = AppColors.of(context);
    return FloatingActionButton.extended(
      onPressed: onPressed ?? () {},
      backgroundColor: tokens.accent,
      foregroundColor: tokens.onAccent,
      elevation: 2,
      shape: const StadiumBorder(),
      icon: const Icon(AppIcons.chatsCircle),
      label: Text(
        AppLocalizations.of(context).chatButton,
        style: Theme.of(context).textTheme.labelLarge!
            .copyWith(color: tokens.onAccent),
      ),
    );
  }
}
