import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart' show Size;

import 'soft_body.dart';
import 'soft_tile_painter.dart';

/// Runs soft bodies of the dashboard on one [Ticker] (spec 5.2).
/// Only tiles that were activated (the touched one and its neighbors)
/// get a body; when every body is at rest they are dropped, tiles go back
/// to plain rounded rects and the ticker stops.
class SoftBodySimulator {
  SoftBodySimulator(TickerProvider vsync) {
    _ticker = vsync.createTicker(_onTick);
  }

  late final Ticker _ticker;
  final _handles = <String, SoftBodyHandle>{};
  Duration? _last;

  /// Parameters for new bodies; the demo tuning screen changes them live
  /// (7.16). A body with older parameters is rebuilt on its next touch.
  SoftBodyParams params = const SoftBodyParams();

  /// Handle a tile paints from; stable for the tile's lifetime.
  SoftBodyHandle handleFor(String tileId) =>
      _handles.putIfAbsent(tileId, SoftBodyHandle.new);

  bool get isTicking => _ticker.isActive;

  /// Ids of tiles that currently have a body.
  Iterable<String> get activeIds =>
      _handles.entries.where((e) => e.value.body != null).map((e) => e.key);

  /// Gives the tile a body (or reuses it) and starts the ticker.
  SoftBody activate(String tileId, Size size, double radius) {
    final handle = handleFor(tileId);
    var body = handle.body;
    if (body == null ||
        !sameTileSize(body.size, size) ||
        body.params != params) {
      body = SoftBody(size: size, radius: radius, params: params);
      handle.body = body;
    }
    if (!_ticker.isActive) {
      _last = null;
      _ticker.start();
    }
    return body;
  }

  /// Drops every body at once (reduce motion turned on): tiles go back to
  /// plain rounded rects and the ticker stops.
  void stopAll() {
    if (_ticker.isActive) _ticker.stop();
    for (final handle in _handles.values) {
      if (handle.body != null) handle.body = null;
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _last == null
        ? SoftBody.stepDt
        : (elapsed - _last!).inMicroseconds / Duration.microsecondsPerSecond;
    _last = elapsed;
    var anyAwake = false;
    for (final handle in _handles.values) {
      final body = handle.body;
      if (body == null) continue;
      body.advance(dt);
      if (body.isAtRest) {
        handle.body = null;
      } else {
        anyAwake = true;
        handle.tick();
      }
    }
    if (!anyAwake) _ticker.stop();
  }

  void dispose() {
    _ticker.dispose();
    for (final h in _handles.values) {
      h.dispose();
    }
    _handles.clear();
  }
}
