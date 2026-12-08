import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/tiles/soft_body.dart';

SoftBody body() => SoftBody(size: const Size(178, 160), radius: 22);

/// Runs at 60 fps until rest or [maxSeconds]; returns elapsed seconds.
double runUntilRest(SoftBody b, {double maxSeconds = 3}) {
  var t = 0.0;
  while (!b.isAtRest && t < maxSeconds) {
    b.advance(1 / 60);
    t += 1 / 60;
  }
  return t;
}

void main() {
  test('32 points on the outline, normals point outward', () {
    final b = body();
    expect(b.rest, hasLength(32));
    final center = const Offset(89, 80);
    for (var i = 0; i < 32; i++) {
      final p = b.rest[i];
      expect(p.dx, inInclusiveRange(-1e-6, 178 + 1e-6));
      expect(p.dy, inInclusiveRange(-1e-6, 160 + 1e-6));
      expect(b.normals[i].distance, closeTo(1, 1e-9));
      final toPoint = p - center;
      expect(
        toPoint.dx * b.normals[i].dx + toPoint.dy * b.normals[i].dy,
        greaterThan(0),
      );
    }
    // Evenly spaced: neighbor distances are similar.
    final gaps = [
      for (var i = 0; i < 32; i++) (b.rest[(i + 1) % 32] - b.rest[i]).distance,
    ];
    expect(gaps.reduce(math.max) / gaps.reduce(math.min), lessThan(1.15));
  });

  test('damping follows c = 2·ζ·√k', () {
    expect(
      const SoftBodyParams().damping,
      closeTo(2 * 0.5 * math.sqrt(180), 1e-9),
    );
  });

  test('starts at rest and does not step', () {
    final b = body();
    expect(b.isAtRest, isTrue);
    expect(b.advance(1 / 60), 0);
  });

  test('press then release returns to rest within ~0.6 s', () {
    final b = body();
    b.press(const Offset(89, 0));
    for (var i = 0; i < 30; i++) {
      b.advance(1 / 60);
    }
    final dented = b.offsets.map((o) => o.distance).reduce(math.max);
    expect(dented, greaterThan(10)); // ~10% of 160 px
    expect(b.isAtRest, isFalse, reason: 'held while pressed');

    b.release();
    final t = runUntilRest(b);
    expect(b.isAtRest, isTrue);
    expect(t, lessThan(0.8));
    expect(b.offsets.every((o) => o == Offset.zero), isTrue);
  });

  test('held press: after 2 s the dent is still near its full depth', () {
    final b = body();
    b.press(const Offset(89, 0));
    final depth = const SoftBodyParams().pressDepthFraction * 160;
    for (var i = 0; i < 120; i++) {
      b.advance(1 / 60);
    }
    final held = b.offsets.map((o) => o.distance).reduce(math.max);
    expect(held, greaterThan(0.85 * depth));
    expect(held, lessThanOrEqualTo(b.maxDeform + 1e-9));
    expect(b.isAtRest, isFalse);
  });

  test('release: at most 2 visible overshoots, rest before 0.8 s', () {
    final b = body();
    b.press(const Offset(89, 0));
    for (var i = 0; i < 60; i++) {
      b.advance(1 / 60);
    }
    final i0 = b.offsets.indexed
        .reduce((a, c) => c.$2.distance > a.$2.distance ? c : a)
        .$1;
    b.release();
    final r = <double>[];
    var t = 0.0;
    while (!b.isAtRest && t < 2) {
      b.advance(1 / 120);
      t += 1 / 120;
      final o = b.offsets[i0], n = b.normals[i0];
      r.add(o.dx * n.dx + o.dy * n.dy);
    }
    expect(t, lessThan(0.8));
    var visible = 0;
    for (var i = 1; i < r.length - 1; i++) {
      final extreme = (r[i] - r[i - 1]) * (r[i + 1] - r[i]) < 0;
      if (extreme && r[i] > 0.5) visible++; // outward past rest, ≥ 0.5 px
    }
    expect(visible, lessThanOrEqualTo(2));
  });

  double area(List<Offset> pts) {
    var a = 0.0;
    for (var i = 0; i < pts.length; i++) {
      final p = pts[i], q = pts[(i + 1) % pts.length];
      a += p.dx * q.dy - q.dx * p.dy;
    }
    return a.abs() / 2;
  }

  double inward(SoftBody b, int i) =>
      -(b.offsets[i].dx * b.normals[i].dx + b.offsets[i].dy * b.normals[i].dy);

  SoftBody heldAt(Offset finger) {
    final b = body()..press(finger);
    for (var i = 0; i < 90; i++) {
      b.advance(1 / 60);
    }
    return b;
  }

  test('dent is deepest at the point nearest the finger, fading away', () {
    const finger = Offset(150, 30); // near the top right
    final b = heldAt(finger);
    final byDistance = [for (var i = 0; i < b.count; i++) i]
      ..sort(
        (x, y) => (b.rest[x] - finger).distance.compareTo(
          (b.rest[y] - finger).distance,
        ),
      );
    final nearest = byDistance.first;
    for (var i = 0; i < b.count; i++) {
      expect(inward(b, nearest), greaterThanOrEqualTo(inward(b, i) - 1e-9));
    }
    // Moving away along the outline the dent only gets shallower.
    for (final dir in [1, -1]) {
      var prev = inward(b, nearest);
      for (var k = 1; k < 5; k++) {
        final d = inward(b, (nearest + dir * k + b.count) % b.count);
        expect(d, lessThanOrEqualTo(prev + 1e-6));
        prev = d;
      }
    }
    // The far side bulges outward (water moves).
    final far = byDistance.last;
    expect(inward(b, far), lessThan(0));
  });

  test('outline area stays within a few percent while pressed', () {
    for (final finger in [
      const Offset(89, 0),
      const Offset(0, 80),
      const Offset(150, 140),
    ]) {
      final b = heldAt(finger);
      final rest = area(b.rest);
      final now = area(b.points);
      expect((now - rest).abs() / rest, lessThan(0.03), reason: '$finger');
    }
  });

  test('pressing again moves the dent with the finger', () {
    final b = heldAt(const Offset(20, 0));
    int deepest() =>
        [for (var i = 0; i < b.count; i++) i]
            .reduce((x, y) => inward(b, x) >= inward(b, y) ? x : y);
    final before = b.rest[deepest()];
    b.press(const Offset(160, 0));
    for (var i = 0; i < 90; i++) {
      b.advance(1 / 60);
    }
    final after = b.rest[deepest()];
    expect(after.dx, greaterThan(before.dx + 80));
  });

  test('content follows the water a little, never more than the cap', () {
    final b = body();
    expect(b.contentShift, Offset.zero);
    final held = heldAt(const Offset(89, 0)); // finger at the top
    final shift = held.contentShift;
    expect(shift.dy, greaterThan(0), reason: 'water moves away from finger');
    expect(shift.distance, lessThanOrEqualTo(3 + 1e-9));
  });

  // Drag along +x at 60 Hz with the given speed profile (px/s per frame);
  // returns the right (leading) edge's outward offset after each frame.
  List<double> dragProfile(SoftBody b, List<double> speeds) {
    final i = b.rest.indexed
        .reduce((a, c) => c.$2.dx - c.$2.dy.abs() * 0.001 > a.$2.dx ? c : a)
        .$1; // right edge, near the middle
    final out = <double>[];
    var v = 0.0;
    for (final s in speeds) {
      b.drag(Offset((s - v) * 60, 0));
      v = s;
      b.advance(1 / 60);
      out.add(b.offsets[i].dx);
    }
    return out;
  }

  test('steady drag speed: the shape settles', () {
    final b = body();
    final speeds = [
      for (var f = 0; f < 15; f++) 60.0 * f, // speeding up to 840 px/s
      for (var f = 0; f < 60; f++) 840.0, // steady for 1 s
    ];
    final right = dragProfile(b, speeds);
    expect(right[14], lessThan(-2), reason: 'water lags: front flattens');
    expect(right.last.abs(), lessThan(0.5), reason: 'settled while steady');
  });

  test('hard braking: the front edge bulges and sloshes', () {
    final b = body();
    final speeds = [
      for (var f = 0; f < 60; f++) 600.0, // steady
      for (var f = 0; f < 4; f++) 600.0 - 150 * (f + 1), // stop in 4 frames
      for (var f = 0; f < 40; f++) 0.0,
    ];
    final right = dragProfile(b, speeds);
    final afterBrake = right.sublist(60, 72);
    expect(
      afterBrake.reduce(math.max),
      greaterThan(2),
      reason: 'pours forward',
    );
    // Then it waves back past rest once (slosh) and calms down.
    expect(right.sublist(64).reduce(math.min), lessThan(0));
    expect(right.last.abs(), lessThan(0.5));
  });

  test('uniform release: overshoots ~16% and ~3%, two visible bounces', () {
    final b = body();
    b.displaceAll(10);
    final r = <double>[];
    while (!b.isAtRest) {
      b.advance(1 / 120);
      r.add(
        b.offsets[0].dy * b.normals[0].dy + b.offsets[0].dx * b.normals[0].dx,
      );
    }
    // Extremes after the start, by sign changes.
    final extremes = <double>[];
    for (var i = 1; i < r.length - 1; i++) {
      if ((r[i] - r[i - 1]) * (r[i + 1] - r[i]) < 0) extremes.add(r[i]);
    }
    expect(extremes[0], closeTo(-1.63, 0.3)); // ~16% of 10 px
    // The ~3% second bounce is near the rest threshold (~1 physical px).
    final visible = extremes.where((e) => e.abs() >= 0.2).length;
    expect(visible, inInclusiveRange(1, 2));
  });

  test('limit is 12–15% of the shorter side (owner decision)', () {
    final f = const SoftBodyParams().maxDeformFraction;
    expect(f, inInclusiveRange(0.12, 0.15));
  });

  test('deformation never exceeds the limit (press, kick, drag, bump)', () {
    final b = body();
    final limit = b.maxDeform + 1e-9;
    var maxSeen = 0.0;
    void run(int frames) {
      for (var i = 0; i < frames; i++) {
        b.advance(1 / 60);
        for (final o in b.offsets) {
          maxSeen = math.max(maxSeen, o.distance);
        }
      }
    }

    b.kick(const Offset(89, 0), const Offset(0, -5000));
    run(60);
    b.press(const Offset(40, 40), depthFraction: 0.5);
    run(60);
    b.release();
    b.drag(const Offset(90000, -90000));
    run(60);
    b.drag(Offset.zero);
    b.bump(const Offset(178, 80), depthFraction: 0.5);
    run(120);
    expect(maxSeen, greaterThan(0.5 * b.maxDeform));
    expect(maxSeen, lessThanOrEqualTo(limit));
  });

  test('no explosion with a huge frame time', () {
    final b = body();
    b.kick(const Offset(0, 80), const Offset(-800, 0));
    expect(b.advance(1.0), SoftBody.maxStepsPerFrame);
    for (var i = 0; i < 50; i++) {
      b.advance(0.5);
    }
    for (var i = 0; i < 32; i++) {
      expect(b.offsets[i].dx.isFinite && b.offsets[i].dy.isFinite, isTrue);
      expect(b.offsets[i].distance, lessThanOrEqualTo(b.maxDeform + 1e-9));
    }
    expect(runUntilRest(b), lessThan(1.5));
  });

  test('a dent spreads to neighbors', () {
    final b = body();
    b.kick(b.rest[0], const Offset(0, 300), reach: 1);
    b.advance(4 / 120);
    expect(b.offsets[0].distance, greaterThan(0));
    expect(b.offsets[1].distance, greaterThan(0));
    expect(b.offsets[16].distance, 0);
  });
}
