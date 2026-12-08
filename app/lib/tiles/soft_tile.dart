import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/tile.dart';
import 'soft_body.dart';
import 'soft_tile_painter.dart';
import 'tile_card.dart';

/// Scale while pressed: only a tiny extra to the local dent (7.9).
final pressedScale = const SoftBodyParams().pressedScale;

/// Nudge: scale pulse 1.00 ↔ 1.015 every 2.5 s.
const nudgePeriod = Duration(milliseconds: 2500);
const nudgeAmplitude = 0.015;

/// Urgent: outline breathing wave every 3 s.
const urgentPeriod = Duration(seconds: 3);

/// Appear: grows from a drop, scale 0 → 1.04 → 1.
const appearDuration = Duration(milliseconds: 520);

/// Reduce motion: tiles appear with a short fade instead.
const fadeDuration = Duration(milliseconds: 200);

/// Scale of the appear animation at progress [t] (0..1).
double appearScale(double t) {
  if (t < 0.6) return Curves.easeOut.transform(t / 0.6) * 1.04;
  return 1.04 - 0.04 * Curves.easeInOut.transform((t - 0.6) / 0.4);
}

/// Scale of the nudge pulse at phase [t] (0..1).
double nudgeScale(double t) =>
    1 + nudgeAmplitude * (0.5 - 0.5 * math.cos(2 * math.pi * t));

/// A tile with its interactions (spec 5.2): press scale + haptics,
/// appear animation, and attention effects. The outline physics is
/// driven from outside through [handle] and the press callbacks.
class SoftTile extends StatefulWidget {
  const SoftTile({
    super.key,
    required this.tile,
    required this.size,
    this.children = const [],
    this.handle,
    this.appear = false,
    this.onPress,
    this.onRelease,
    this.onTap,
    this.reduceMotion = false,
    this.semanticLabel,
  });

  final Tile tile;
  final TileSize size;
  final List<Widget> children;
  final SoftBodyHandle? handle;

  /// Play the "grows from a drop" animation when first shown.
  final bool appear;

  /// Finger down at a local position.
  final void Function(Offset local)? onPress;

  /// Finger up or gesture cancelled.
  final VoidCallback? onRelease;
  final VoidCallback? onTap;

  /// No scaling, pulsing or breathing; appearing is a short fade
  /// (spec 5.3).
  final bool reduceMotion;

  /// Screen reader label of the whole tile (spec 5.4).
  final String? semanticLabel;

  @override
  State<SoftTile> createState() => SoftTileState();
}

class SoftTileState extends State<SoftTile> with TickerProviderStateMixin {
  bool pressed = false;
  late final AnimationController _appear = AnimationController(
    vsync: this,
    duration: widget.reduceMotion ? fadeDuration : appearDuration,
    value: widget.appear ? 0 : 1,
  );
  AnimationController? _attention;

  @override
  void initState() {
    super.initState();
    if (widget.appear) _appear.forward();
    _syncAttention();
  }

  @override
  void didUpdateWidget(SoftTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tile.attention != widget.tile.attention ||
        oldWidget.reduceMotion != widget.reduceMotion) {
      _syncAttention();
    }
  }

  void _syncAttention() {
    _attention?.dispose();
    if (widget.reduceMotion) {
      _attention = null; // The header dot still shows attention.
      return;
    }
    _attention = switch (widget.tile.attention) {
      TileAttention.calm => null,
      TileAttention.nudge => AnimationController(
        vsync: this,
        duration: nudgePeriod,
      )..repeat(),
      TileAttention.urgent => AnimationController(
        vsync: this,
        duration: urgentPeriod,
      )..repeat(),
    };
  }

  @override
  void dispose() {
    _scroll?.removeListener(_onScroll);
    _appear.dispose();
    _attention?.dispose();
    super.dispose();
  }

  /// Current scale from press, appear and nudge.
  double get scale {
    if (widget.reduceMotion) return 1;
    var s = appearScale(_appear.value);
    if (pressed) s *= pressedScale;
    final a = _attention;
    if (a != null && widget.tile.attention == TileAttention.nudge) {
      s *= nudgeScale(a.value);
    }
    return s;
  }

  // Visual press reacts to the raw pointer at once (no tap delay inside
  // the scrolling dashboard); haptics wait for a real tap so scrolling
  // does not buzz.
  void _down(PointerDownEvent e) {
    _fingerDown = true;
    final position = _scroll;
    if (position != null && position.hasPixels) {
      _pixelsAtDown = position.pixels;
    }
    if (!widget.reduceMotion) setState(() => pressed = true);
    widget.onPress?.call(e.localPosition);
  }

  /// While the finger moves over the tile without scrolling, the dent
  /// follows it (7.11).
  void _move(PointerMoveEvent e) {
    if (_fingerDown && mounted) widget.onPress?.call(e.localPosition);
  }

  bool _fingerDown = false;

  void _up() {
    // The tile may be gone while the finger is still down (removed by a
    // sync): the pointer keeps routing events to the old listener.
    if (!mounted) return;
    _fingerDown = false;
    if (pressed) setState(() => pressed = false);
    widget.onRelease?.call();
  }

  // The tap loses the gesture arena both when the list scrolls and when the
  // long press (drag) wins, so a cancelled tap does not end the press: the
  // tile stays dented until the finger lifts (7.10). Only the list really
  // moving ends it (a sideways slide wins the arena for the list's drag
  // without moving it, so its "is scrolling" flag is not enough).
  ScrollPosition? _scroll;
  double _pixelsAtDown = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position == _scroll) return;
    _scroll?.removeListener(_onScroll);
    _scroll = position?..addListener(_onScroll);
  }

  void _onScroll() {
    final position = _scroll;
    if (!_fingerDown || position == null || !position.hasPixels) return;
    if ((position.pixels - _pixelsAtDown).abs() > 1) _up();
  }

  @override
  Widget build(BuildContext context) {
    final urgent = widget.tile.attention == TileAttention.urgent;
    final card = TileCard(
      tile: widget.tile,
      size: widget.size,
      handle: widget.handle,
      breath: urgent ? _attention : null,
      children: widget.children,
    );
    return Semantics(
      container: true,
      button: widget.onTap != null,
      label: widget.semanticLabel ?? widget.tile.title,
      child: Listener(
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: (_) => _up(),
        onPointerCancel: (_) => _up(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => HapticFeedback.lightImpact(),
          onTap: widget.onTap,
          child: AnimatedBuilder(
            animation: Listenable.merge([_appear, ?_attention]),
            builder: (context, child) => widget.reduceMotion
                ? Opacity(opacity: _appear.value, child: child)
                : Transform.scale(scale: scale, child: child),
            child: card,
          ),
        ),
      ),
    );
  }
}
