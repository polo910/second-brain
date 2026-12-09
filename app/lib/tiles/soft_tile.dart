import 'dart:async';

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

/// 100% done: one happy hop with a few bubbles (spec 5.3).
const celebrateDuration = Duration(milliseconds: 900);

/// Scale of the hop at progress [t] (0..1): 1 → 1.04 → 1 in the first
/// two thirds; the bubbles keep rising after it.
double hopScale(double t) {
  if (t >= 2 / 3) return 1;
  final u = t * 1.5;
  return 1 + 0.04 * math.sin(math.pi * u);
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
    this.complete = false,
    this.semanticLabel,
    this.haptics = true,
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

  /// Light haptic on a real tap; off when the user turned "Wibracje" off.
  final bool haptics;

  /// The tile's progress is at 100%; turning true plays the hop.
  final bool complete;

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

  /// Hop and bubbles after reaching 100%; idle at 0 or 1.
  late final AnimationController celebration = AnimationController(
    vsync: this,
    duration: celebrateDuration,
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    if (widget.appear) _appear.forward();
    _syncAttention();
  }

  @override
  void didUpdateWidget(SoftTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.complete && !oldWidget.complete && !widget.reduceMotion) {
      celebration.forward(from: 0);
    }
    if (oldWidget.tile.attention != widget.tile.attention ||
        oldWidget.reduceMotion != widget.reduceMotion) {
      _syncAttention();
    }
    // Reduce motion turned on mid-hop: stop it at once (no more frames).
    if (widget.reduceMotion && celebration.isAnimating) celebration.value = 1;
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
    celebration.dispose();
    super.dispose();
  }

  /// Current scale from press, appear and nudge.
  double get scale {
    if (widget.reduceMotion) return 1;
    var s = appearScale(_appear.value);
    if (pressed) s *= pressedScale;
    s *= hopScale(celebration.value);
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
          onTapDown: (_) {
            if (widget.haptics) unawaited(HapticFeedback.lightImpact());
          },
          onTap: widget.onTap,
          child: AnimatedBuilder(
            animation: Listenable.merge([_appear, ?_attention, celebration]),
            builder: (context, child) => widget.reduceMotion
                ? Opacity(opacity: _appear.value, child: child)
                : Transform.scale(
                    scale: scale,
                    // Always a Stack, so starting the bubbles does not
                    // rebuild the card's subtree (no flicker, D1).
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        child!,
                        if (celebration.isAnimating)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                key: const Key('bubbles'),
                                painter: BubblesPainter(
                                  t: celebration.value,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
            child: card,
          ),
        ),
      ),
    );
  }
}

/// A few bubbles rising from the bottom of the tile and fading (5.3).
class BubblesPainter extends CustomPainter {
  BubblesPainter({required this.t, required this.color});

  /// Progress 0..1 of the celebration.
  final double t;
  final Color color;

  static const _bubbles = [
    (x: 0.18, r: 5.0, delay: 0.00),
    (x: 0.42, r: 3.5, delay: 0.12),
    (x: 0.63, r: 6.0, delay: 0.05),
    (x: 0.82, r: 4.0, delay: 0.20),
    (x: 0.30, r: 3.0, delay: 0.28),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in _bubbles) {
      final u = ((t - b.delay) / (1 - b.delay)).clamp(0.0, 1.0);
      if (u <= 0 || u >= 1) continue;
      final y = size.height * (0.95 - 0.6 * Curves.easeOut.transform(u));
      final x = size.width * b.x + 4 * math.sin(u * 2 * math.pi);
      final alpha = 0.55 * (1 - u);
      canvas.drawCircle(
        Offset(x, y),
        b.r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(BubblesPainter old) => old.t != t || old.color != color;
}
