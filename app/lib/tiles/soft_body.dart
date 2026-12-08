import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

/// Same tile size up to float noise: rects laid out from different
/// positions differ in the last bits, and an exact comparison dropped a
/// deformed body mid-drag or drew the plain rect instead of it (D1).
bool sameTileSize(Size a, Size b) =>
    (a.width - b.width).abs() < 0.5 && (a.height - b.height).abs() < 0.5;

/// Every tile physics parameter in one place ("water balloon", owner's
/// decision 2026-12-07, a deliberate change from spec 5.2: looser walls and
/// a 13% limit instead of 7%). Mass of a point is 1. Tuned on the phone
/// with the hidden tuning screen (Settings in demo mode).
class SoftBodyParams {
  const SoftBodyParams({
    this.stiffness = 180,
    this.dampingRatio = 0.5,
    this.neighborFactor = 0.25,
    this.maxDeformFraction = 0.13,
    this.pressDepthFraction = 0.10,
    this.pressReachFraction = 0.45,
    this.dragGain = 0.006,
    this.inertiaFade = 0.12,
    this.bumpDepthFraction = 0.03,
    this.pressedScale = 0.99,
    this.liftScale = 1.04,
    this.contentFollow = 0.5,
    this.contentMaxShift = 3,
    this.restOffset = 0.3,
    this.restVelocity = 3,
  });

  /// k, 1/s², pull of each point back to its target. Lower = looser walls
  /// and slower, sloshier waves (√k rad/s: 180 → ~2.1 Hz; spec 5.2 had
  /// 320 → ~2.8 Hz).
  final double stiffness;

  /// ζ; spring damping c = 2·ζ·√k. 0.5 gives ~16% then ~3% overshoot
  /// (1–2 visible bounces); every point decays at ζ·√k ≈ 6.7/s, so a full
  /// dent rests in ~0.65 s (owner: settle within ~0.8 s, no jelly).
  final double dampingRatio;

  /// Neighbor spring stiffness as a fraction of k: how far a dent spreads
  /// along the outline and how fast waves travel around it.
  final double neighborFactor;

  /// Hard limit of a point's offset, as a fraction of the shorter side.
  final double maxDeformFraction;

  /// Depth of the dent under a holding finger, fraction of the shorter side.
  final double pressDepthFraction;

  /// Radius of the dent around the finger, fraction of the tile width.
  final double pressReachFraction;

  /// Drag inertia: px of edge offset per px/s² of acceleration.
  final double dragGain;

  /// Seconds for the water's lag to fade (e-folding) when the
  /// acceleration stops: steady motion lets the shape settle.
  final double inertiaFade;

  /// Contact with a neighbor: dent depth, fraction of the shorter side.
  final double bumpDepthFraction;

  /// Whole-tile scale while pressed; only a tiny extra to the local dent.
  final double pressedScale;

  /// Scale of a tile picked up by a long press (moves like a home-screen
  /// icon, 7.13).
  final double liftScale;

  /// Content (text, blocks) never deforms; it only follows the outline's
  /// center of mass by this fraction of the mean offset…
  final double contentFollow;

  /// …and at most this many px.
  final double contentMaxShift;

  /// Simulation sleeps when every offset < this (px, ~1 physical px)…
  final double restOffset;

  /// …and every speed < this (px/s).
  final double restVelocity;

  double get damping => 2 * dampingRatio * math.sqrt(stiffness);

  SoftBodyParams copyWith({
    double? stiffness,
    double? dampingRatio,
    double? neighborFactor,
    double? maxDeformFraction,
    double? pressDepthFraction,
    double? pressReachFraction,
    double? dragGain,
    double? inertiaFade,
    double? bumpDepthFraction,
    double? pressedScale,
  }) => SoftBodyParams(
    stiffness: stiffness ?? this.stiffness,
    dampingRatio: dampingRatio ?? this.dampingRatio,
    neighborFactor: neighborFactor ?? this.neighborFactor,
    maxDeformFraction: maxDeformFraction ?? this.maxDeformFraction,
    pressDepthFraction: pressDepthFraction ?? this.pressDepthFraction,
    pressReachFraction: pressReachFraction ?? this.pressReachFraction,
    dragGain: dragGain ?? this.dragGain,
    inertiaFade: inertiaFade ?? this.inertiaFade,
    bumpDepthFraction: bumpDepthFraction ?? this.bumpDepthFraction,
    pressedScale: pressedScale ?? this.pressedScale,
    liftScale: liftScale,
    contentFollow: contentFollow,
    contentMaxShift: contentMaxShift,
    restOffset: restOffset,
    restVelocity: restVelocity,
  );
}

/// Ring of points on a rounded rectangle outline (spec 5.2).
/// Each point has a rest position and an offset pulled back to [targets]
/// (zero unless pressed) by a damped spring; neighbors are coupled by
/// springs so a dent spreads smoothly. Pure logic, no Flutter widgets.
class SoftBody {
  SoftBody({
    required this.size,
    required this.radius,
    this.count = 32,
    this.params = const SoftBodyParams(),
  }) {
    _ring = _RoundedRectRing(size, radius);
    final ring = [
      for (var i = 0; i < count; i++) _ring.at(_ring.perimeter * i / count),
    ];
    rest = [for (final r in ring) r.$1];
    normals = [for (final r in ring) r.$2];
    offsets = List.filled(count, Offset.zero);
    velocities = List.filled(count, Offset.zero);
    targets = List.filled(count, Offset.zero);
  }

  /// Fixed simulation step.
  static const stepDt = 1 / 120;

  /// At most this many steps per frame; extra time is dropped.
  static const maxStepsPerFrame = 4;

  final Size size;
  final double radius;
  final int count;
  final SoftBodyParams params;

  late final _RoundedRectRing _ring;
  late final List<Offset> rest;

  /// Outward unit normals at the rest points.
  late final List<Offset> normals;
  late List<Offset> offsets;
  late List<Offset> velocities;

  /// Where each offset is pulled to by the finger (non-zero while pressed).
  late List<Offset> targets;

  /// Smoothed drag acceleration (px/s²); fades by itself, so the water
  /// lags only while the speed changes (7.14).
  Offset inertia = Offset.zero;

  double _accumulator = 0;
  bool _resting = true;

  double get maxDeform => params.maxDeformFraction * size.shortestSide;

  /// Current outline points.
  List<Offset> get points => [
    for (var i = 0; i < count; i++) rest[i] + offsets[i],
  ];

  bool get isAtRest => _resting;

  /// How far the (undeformed) content moves with the water: a fraction of
  /// the outline's mean offset, capped (7.12).
  Offset get contentShift {
    var sum = Offset.zero;
    for (final o in offsets) {
      sum += o;
    }
    final shift = sum / count.toDouble() * params.contentFollow;
    final d = shift.distance;
    final cap = params.contentMaxShift;
    return d > cap ? shift / d * cap : shift;
  }

  /// Dense outline for drawing: [perSegment] points between neighbors.
  /// Positions lie exactly on the rounded rect; offsets are interpolated
  /// with Catmull–Rom. At rest this is exactly the rounded rect, so the
  /// switch between soft and plain drawing is invisible.
  /// [offsetsOverride] draws other offsets on the same geometry
  /// (used by the urgent "breathing" wave, which needs no simulation).
  List<Offset> densePoints({
    int perSegment = 4,
    List<Offset>? offsetsOverride,
  }) {
    final offs = offsetsOverride ?? offsets;
    final out = <Offset>[];
    for (var i = 0; i < count; i++) {
      final o0 = offs[(i - 1 + count) % count];
      final o1 = offs[i];
      final o2 = offs[(i + 1) % count];
      final o3 = offs[(i + 2) % count];
      for (var j = 0; j < perSegment; j++) {
        final t = j / perSegment;
        final s = _ring.perimeter * (i + t) / count;
        out.add(_ring.at(s).$1 + _catmullRom(o0, o1, o2, o3, t));
      }
    }
    return out;
  }

  /// Advances by a frame of [frameDt] seconds in fixed steps.
  /// Returns the number of steps taken.
  int advance(double frameDt) {
    if (_resting) return 0;
    _accumulator += frameDt;
    var steps = 0;
    while (_accumulator >= stepDt && steps < maxStepsPerFrame) {
      step();
      _accumulator -= stepDt;
      steps++;
    }
    if (steps == maxStepsPerFrame) _accumulator = 0;
    _checkRest();
    return steps;
  }

  /// One semi-implicit Euler step.
  void step() {
    final k = params.stiffness;
    final c = params.damping;
    final kn = params.neighborFactor * k;
    final limit = maxDeform;
    final next = List<Offset>.filled(count, Offset.zero);
    final lag = inertia * params.dragGain;
    for (var i = 0; i < count; i++) {
      final prev = offsets[(i - 1 + count) % count];
      final after = offsets[(i + 1) % count];
      final off = offsets[i];
      // Water stays behind: the edge facing the acceleration flattens, the
      // opposite one bulges; braking pours it forward.
      final n = normals[i];
      final target = targets[i] - n * (n.dx * lag.dx + n.dy * lag.dy);
      final accel =
          (target - off) * k -
          velocities[i] * c +
          (prev + after - off * 2) * kn;
      velocities[i] += accel * stepDt;
      next[i] = off + velocities[i] * stepDt;
    }
    for (var i = 0; i < count; i++) {
      var off = next[i];
      final d = off.distance;
      if (d > limit) {
        final dir = off / d;
        off = dir * limit;
        final outward = velocities[i].dx * dir.dx + velocities[i].dy * dir.dy;
        if (outward > 0) velocities[i] -= dir * outward;
      }
      offsets[i] = off;
    }
    inertia *= math.exp(-stepDt / params.inertiaFade);
    if (inertia.distance < 1) inertia = Offset.zero;
    _resting = false;
  }

  void _checkRest() {
    final anyTarget = targets.any((t) => t != Offset.zero);
    if (anyTarget || inertia != Offset.zero) return;
    for (var i = 0; i < count; i++) {
      if (offsets[i].distance >= params.restOffset ||
          velocities[i].distance >= params.restVelocity) {
        return;
      }
    }
    offsets = List.filled(count, Offset.zero);
    velocities = List.filled(count, Offset.zero);
    _accumulator = 0;
    _resting = true;
  }

  void _wake() => _resting = false;

  /// Press at [at] (local coordinates), like a finger on a water balloon:
  /// the deepest dent at the point nearest the finger, fading smoothly to
  /// zero at the dent radius; the water it pushes away bulges the rest of
  /// the outline outward so the area stays about the same. Held until
  /// [release]; calling it again moves the dent with the finger.
  void press(Offset at, {double? depthFraction}) {
    final reach = params.pressReachFraction * size.width;
    final depth =
        (depthFraction ?? params.pressDepthFraction) * size.shortestSide;
    // Falloff by distance from the outline point nearest the finger, so
    // the deepest point is always the one under it.
    var nearest = 0;
    for (var i = 1; i < count; i++) {
      if ((rest[i] - at).distance < (rest[nearest] - at).distance) nearest = i;
    }
    final anchor = rest[nearest];
    final dent = List<double>.filled(count, 0);
    for (var i = 0; i < count; i++) {
      final dist = (rest[i] - anchor).distance;
      dent[i] = dist >= reach
          ? 0.0
          : depth * (0.5 + 0.5 * math.cos(math.pi * dist / reach));
    }
    // Points are evenly spaced, so the area change is ∝ the sum of normal
    // offsets: spread the dent's volume over the outline, mostly away from
    // the finger (smooth weights, no step at the dent's edge).
    final volume = dent.reduce((a, b) => a + b);
    final weights = [
      for (final d in dent) math.pow(1 - d / depth, 2).toDouble(),
    ];
    final total = weights.reduce((a, b) => a + b);
    for (var i = 0; i < count; i++) {
      final bulge = total == 0 ? 0.0 : volume * weights[i] / total;
      targets[i] = normals[i] * (bulge - dent[i]);
    }
    _wake();
  }

  /// Lets go: offsets spring back to rest with 1–2 small overshoots.
  void release() {
    targets = List.filled(count, Offset.zero);
    _wake();
  }

  /// Adds velocity [impulse] (px/s) to points near [at] within [reach] px,
  /// with a smooth falloff. A raw push (tests use it to excite the outline);
  /// drag inertia and contacts go through [drag] and [bump].
  void kick(Offset at, Offset impulse, {double? reach}) {
    final r = reach ?? 0.4 * size.width;
    for (var i = 0; i < count; i++) {
      final dist = (rest[i] - at).distance;
      if (dist >= r) continue;
      final f = 0.5 + 0.5 * math.cos(math.pi * dist / r);
      velocities[i] += impulse * f;
    }
    _wake();
  }

  /// Drag inertia (7.14): feeds a sample of the drag acceleration
  /// (px/s²). Samples are smoothed (pointer events are noisy) and the lag
  /// fades by itself, so steady motion settles; the finger's dent stays.
  /// [gain] overrides [SoftBodyParams.dragGain] (px per px/s²).
  void drag(Offset acceleration, {double? gain}) {
    final scaled = gain == null
        ? acceleration
        : acceleration * (gain / params.dragGain);
    // The lag never asks for more than the walls can give: a burst of
    // pointer noise would otherwise slam the outline in one frame (D1).
    final cap = maxDeform / params.dragGain;
    final d = scaled.distance;
    final capped = d > cap ? scaled / d * cap : scaled;
    inertia = inertia * 0.5 + capped * 0.5;
    if (acceleration == Offset.zero && gain == null) inertia = Offset.zero;
    _wake();
  }

  /// The whole outline swells outward and springs back: the tile "fills
  /// up" after the AI put something in it (spec 5.3). [speed] in px/s.
  void swell(double speed) {
    for (var i = 0; i < count; i++) {
      velocities[i] += normals[i] * speed;
    }
    _wake();
  }

  /// Contact with a neighbor at [at]: a small dent that springs back.
  void bump(Offset at, {double? depthFraction}) {
    final reach = 0.3 * size.width;
    final speed =
        (depthFraction ?? params.bumpDepthFraction) * size.shortestSide * 12;
    for (var i = 0; i < count; i++) {
      final dist = (rest[i] - at).distance;
      if (dist >= reach) continue;
      final f = 0.5 + 0.5 * math.cos(math.pi * dist / reach);
      velocities[i] -= normals[i] * (speed * f);
    }
    _wake();
  }

  /// Offsets of the urgent "breathing" wave: ±[amplitudeFraction] of the
  /// shorter side, two waves around the outline, [phase] in radians.
  List<Offset> waveOffsets(double phase, {double amplitudeFraction = 0.02}) {
    final a = amplitudeFraction * size.shortestSide;
    return [
      for (var i = 0; i < count; i++)
        normals[i] * (a * math.sin(phase + 4 * math.pi * i / count)),
    ];
  }

  /// Sets every offset directly (tests and appear/attention effects).
  void displaceAll(double outward) {
    for (var i = 0; i < count; i++) {
      offsets[i] = normals[i] * outward;
    }
    _wake();
  }
}

Offset _catmullRom(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
  final t2 = t * t;
  final t3 = t2 * t;
  return (p1 * 2 +
          (p2 - p0) * t +
          (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 +
          (p1 * 3 - p0 - p2 * 3 + p3) * t3) *
      0.5;
}

/// Outline of a rounded rectangle parametrized by arc length,
/// clockwise from the top center, with outward normals.
class _RoundedRectRing {
  _RoundedRectRing(Size size, double radius)
    : w = size.width,
      h = size.height,
      r = math.min(radius, size.shortestSide / 2) {
    final arc = math.pi * r / 2;
    final sx = w - 2 * r;
    final sy = h - 2 * r;
    segments = [sx / 2, arc, sy, arc, sx, arc, sy, arc, sx / 2];
    perimeter = segments.reduce((a, b) => a + b);
  }

  final double w;
  final double h;
  final double r;
  late final List<double> segments;
  late final double perimeter;

  (Offset, Offset) at(double s) {
    s %= perimeter;
    var i = 0;
    while (i < segments.length - 1 && s > segments[i]) {
      s -= segments[i];
      i++;
    }
    (Offset, Offset) corner(Offset c, double startAngle) {
      final a = startAngle + s / r;
      final n = Offset(math.cos(a), math.sin(a));
      return (c + n * r, n);
    }

    return switch (i) {
      0 => (Offset(w / 2 + s, 0), const Offset(0, -1)),
      1 => corner(Offset(w - r, r), -math.pi / 2),
      2 => (Offset(w, r + s), const Offset(1, 0)),
      3 => corner(Offset(w - r, h - r), 0),
      4 => (Offset(w - r - s, h), const Offset(0, 1)),
      5 => corner(Offset(r, h - r), math.pi / 2),
      6 => (Offset(0, h - r - s), const Offset(-1, 0)),
      7 => corner(Offset(r, r), math.pi),
      _ => (Offset(r + s, 0), const Offset(0, -1)),
    };
  }
}
