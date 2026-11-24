import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

/// Soft body tuning (spec 5.2). Mass of a point is 1.
class SoftBodyParams {
  const SoftBodyParams({
    this.stiffness = 320,
    this.dampingRatio = 0.45,
    this.neighborFactor = 0.35,
    this.maxDeformFraction = 0.07,
    this.restOffset = 0.2,
    this.restVelocity = 0.5,
  });

  /// k, 1/s², pull of each point back to its rest position.
  final double stiffness;

  /// ζ; spring damping c = 2·ζ·√k.
  final double dampingRatio;

  /// Neighbor spring stiffness as a fraction of k.
  final double neighborFactor;

  /// Hard limit of a point's offset, as a fraction of the shorter side.
  final double maxDeformFraction;

  /// Simulation sleeps when every offset < this (px)…
  final double restOffset;

  /// …and every speed < this (px/s).
  final double restVelocity;

  double get damping => 2 * dampingRatio * math.sqrt(stiffness);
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

  /// Where each offset is pulled to (non-zero while pressed).
  late List<Offset> targets;

  double _accumulator = 0;
  bool _resting = true;

  double get maxDeform => params.maxDeformFraction * size.shortestSide;

  /// Current outline points.
  List<Offset> get points => [
    for (var i = 0; i < count; i++) rest[i] + offsets[i],
  ];

  bool get isAtRest => _resting;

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
    for (var i = 0; i < count; i++) {
      final prev = offsets[(i - 1 + count) % count];
      final after = offsets[(i + 1) % count];
      final off = offsets[i];
      final accel =
          (targets[i] - off) * k -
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
    _resting = false;
  }

  void _checkRest() {
    final anyTarget = targets.any((t) => t != Offset.zero);
    if (anyTarget) return;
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

  /// Press at [at] (local coordinates): points within 40% of the width
  /// bend inward by [depthFraction] of the shorter side, with a smooth
  /// falloff. They stay there until [release].
  void press(Offset at, {double depthFraction = 0.035}) {
    final reach = 0.4 * size.width;
    final depth = depthFraction * size.shortestSide;
    for (var i = 0; i < count; i++) {
      final dist = (rest[i] - at).distance;
      final f = dist >= reach
          ? 0.0
          : 0.5 + 0.5 * math.cos(math.pi * dist / reach);
      targets[i] = -normals[i] * (depth * f);
    }
    _wake();
  }

  /// Lets go: offsets spring back to rest with 1–2 small overshoots.
  void release() {
    targets = List.filled(count, Offset.zero);
    _wake();
  }

  /// Adds velocity [impulse] (px/s) to points near [at] within [reach] px,
  /// with a smooth falloff. Used for drag inertia and collisions.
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

  /// Drag inertia (spec 5.2): the edge facing [acceleration] (px/s²)
  /// flattens, the opposite edge bulges. Proportional to acceleration,
  /// so steady motion (zero acceleration) lets the shape settle.
  void drag(Offset acceleration, {double gain = 0.004}) {
    for (var i = 0; i < count; i++) {
      final n = normals[i];
      final along = n.dx * acceleration.dx + n.dy * acceleration.dy;
      targets[i] = -n * (along * gain);
    }
    _wake();
  }

  /// Contact with a neighbor at [at]: a small dent that springs back.
  void bump(Offset at, {double depthFraction = 0.025}) {
    final reach = 0.3 * size.width;
    final speed = depthFraction * size.shortestSide * 12;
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
