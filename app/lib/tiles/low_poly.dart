import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;

import 'package:material_ui/material_ui.dart';

import '../theme/tile_colors.dart';

/// Shades of a tile tint for low-poly drawings (spec 7): lightness lower
/// by 6, 12 and 18% in light themes, higher by the same in the dark theme.
class LowPolyPalette {
  LowPolyPalette(Color tint, {required bool dark})
    : shades = [
        for (final d in [0.06, 0.12, 0.18]) shiftLightness(tint, dark ? d : -d),
      ];

  /// From closest to the tint to the most different.
  final List<Color> shades;
}

/// Capsule filled with "liquid" whose surface is a low-poly wave
/// of 6 segments (spec 7, `progress` bar).
class ProgressBarPainter extends CustomPainter {
  ProgressBarPainter({
    required this.fraction,
    required this.track,
    required this.fill,
    this.ripple = 0,
  });

  final double fraction;

  /// 0..1: extra wave on the leading edge while the bar pours in (5.3).
  final double ripple;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final capsule = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    canvas.drawRRect(capsule, Paint()..color = track);
    if (fraction <= 0) return;

    canvas.save();
    canvas.clipRRect(capsule);
    final x = size.width * fraction;
    const segments = 6;
    final amplitude = 3.0 * (1 + ripple);
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(x, 0);
    if (fraction < 1) {
      for (var i = 1; i <= segments; i++) {
        final dx = i.isOdd ? amplitude : -amplitude;
        path.lineTo(x + dx, size.height * i / segments);
      }
    } else {
      path.lineTo(x, size.height);
    }
    path
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    // Lighter upper facet, like soft light from the top left.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, x + amplitude, size.height / 2),
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(ProgressBarPainter old) =>
      old.fraction != fraction ||
      old.ripple != ripple ||
      old.track != track ||
      old.fill != fill;
}

/// Faceted water drop filled up to [fraction] (spec 7, `progress` drop).
class ProgressDropPainter extends CustomPainter {
  ProgressDropPainter({
    required this.fraction,
    required this.shades,
    required this.fill,
  });

  final double fraction;
  final List<Color> shades;
  final Color fill;

  /// Outline: pointed top, round bottom made of 8 flat facets.
  static List<Offset> outline(Size size) {
    final r = size.width / 2;
    final cy = size.height - r;
    final points = <Offset>[Offset(r, 0)];
    const facets = 8;
    for (var i = 0; i <= facets; i++) {
      // From the right side (−30°) around the bottom to the left (210°).
      final a = (-30 + 240 * i / facets) * math.pi / 180;
      points.add(Offset(r + r * math.cos(a), cy + r * math.sin(a)));
    }
    return points;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final points = outline(size);
    final center = Offset(size.width / 2, size.height - size.width / 2);
    final drop = Path()..addPolygon(points, true);

    // Facets: triangles from the center, alternating shades.
    for (var i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      final shade = shades[i % 2 == 0 ? 0 : 1];
      canvas.drawPath(
        Path()..addPolygon([center, a, b], true),
        Paint()..color = shade,
      );
    }

    if (fraction > 0) {
      canvas.save();
      canvas.clipPath(drop);
      final top = size.height * (1 - fraction);
      canvas.drawRect(
        Rect.fromLTRB(0, top, size.width, size.height),
        Paint()..color = fill,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ProgressDropPainter old) =>
      old.fraction != fraction || old.fill != fill || old.shades != shades;
}

/// Low-poly line chart (spec 7, `chart` line): a polyline through the
/// points, the area under it cut into triangles in the palette shades,
/// small hexagons as points and a dashed forecast continuation.
///
/// Triangulation: each segment forms a quad with the base, split by the
/// diagonal from its left point to its right base corner. The shade comes
/// from the slope (rising = lightest, flat = middle, falling = darkest);
/// the lower triangle is one step darker. Deterministic on every repaint.
class ChartLinePainter extends CustomPainter {
  ChartLinePainter({
    required this.values,
    required this.shades,
    required this.line,
    this.forecast = const [],
    this.grow = 1,
  });

  final List<double> values;
  final List<double> forecast;

  /// 3 shades, closest to the tint first (LowPolyPalette).
  final List<Color> shades;
  final Color line;

  /// Entry animation: 0 = flat on the base, 1 = full height.
  final double grow;

  static const _top = 6.0;

  /// Points of [values] followed by [forecast], in canvas coordinates.
  List<Offset> layout(Size size) {
    final all = [...values, ...forecast];
    if (all.isEmpty) return const [];
    final lo = all.reduce(math.min);
    final hi = all.reduce(math.max);
    final base = size.height;
    // The lowest value sits at 55% of the height, so the hills have body.
    final low = size.height * 0.55;
    final span = low - _top;
    double y(double v) {
      final t = hi == lo ? 0.5 : (v - lo) / (hi - lo);
      final full = low - t * span;
      return base - (base - full) * grow;
    }

    if (all.length == 1) return [Offset(size.width / 2, y(all.single))];
    const pad = 4.0;
    final step = (size.width - 2 * pad) / (all.length - 1);
    return [
      for (var i = 0; i < all.length; i++) Offset(pad + i * step, y(all[i])),
    ];
  }

  /// Shade index of a segment from its slope in value units.
  static int slopeShade(double from, double to, double range) {
    final d = to - from;
    if (range == 0 || d.abs() < range * 0.02) return 1;
    return d > 0 ? 0 : 2;
  }

  static List<Offset> hexagon(Offset c, double r) => [
    for (var i = 0; i < 6; i++)
      c + Offset(r * math.cos(math.pi / 3 * i), r * math.sin(math.pi / 3 * i)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final points = layout(size);
    if (points.isEmpty) return;
    final measured = points.take(values.length).toList();
    final base = size.height;

    if (measured.length == 1 && forecast.isEmpty) {
      canvas.drawPath(
        Path()..addPolygon(hexagon(measured.single, 6), true),
        Paint()..color = line,
      );
      return;
    }

    final all = [...values, ...forecast];
    final range = all.reduce(math.max) - all.reduce(math.min);
    for (var i = 0; i + 1 < measured.length; i++) {
      final a = measured[i];
      final b = measured[i + 1];
      final shade = slopeShade(values[i], values[i + 1], range);
      final aBase = Offset(a.dx, base);
      final bBase = Offset(b.dx, base);
      canvas.drawPath(
        Path()..addPolygon([a, b, bBase], true),
        Paint()..color = shades[shade],
      );
      canvas.drawPath(
        Path()..addPolygon([a, bBase, aBase], true),
        Paint()..color = shades[math.min(shade + 1, shades.length - 1)],
      );
    }

    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (measured.length > 1) {
      canvas.drawPath(Path()..addPolygon(measured, false), stroke);
    }

    if (forecast.isNotEmpty) {
      final dashed = stroke..color = line.withValues(alpha: 0.4);
      final path = [measured.last, ...points.skip(values.length)];
      for (var i = 0; i + 1 < path.length; i++) {
        _dash(canvas, path[i], path[i + 1], dashed);
      }
    }

    final dot = Paint()..color = line;
    for (final p in measured) {
      canvas.drawPath(Path()..addPolygon(hexagon(p, 3.5), true), dot);
    }
  }

  static void _dash(Canvas canvas, Offset a, Offset b, Paint paint) {
    const on = 4.0, off = 5.0;
    final length = (b - a).distance;
    if (length == 0) return;
    final dir = (b - a) / length;
    for (var d = 0.0; d < length; d += on + off) {
      canvas.drawLine(a + dir * d, a + dir * math.min(d + on, length), paint);
    }
  }

  @override
  bool shouldRepaint(ChartLinePainter old) =>
      old.grow != grow ||
      old.line != line ||
      !listEquals(old.values, values) ||
      !listEquals(old.forecast, forecast) ||
      !listEquals(old.shades, shades);
}

/// 7 low crystal bars with cut tops (spec 7, `chart` week_bars): the left
/// facet lighter, the right darker. A day without a value is a low stub.
class WeekBarsPainter extends CustomPainter {
  WeekBarsPainter({required this.values, required this.shades, this.grow = 1});

  final List<double> values;
  final List<Color> shades;

  /// Entry animation 0..1 (spring may overshoot): bars grow from the base.
  final double grow;

  static const stub = 3.0;

  /// Bar rectangles in canvas coordinates.
  List<Rect> bars(Size size) {
    if (values.isEmpty) return const [];
    final hi = values.reduce(math.max);
    final slot = size.width / values.length;
    final width = slot * 0.62;
    return [
      for (var i = 0; i < values.length; i++)
        () {
          final h = hi <= 0 || values[i] <= 0
              ? stub
              : math.max(stub, size.height * values[i] / hi);
          final left = i * slot + (slot - width) / 2;
          final grown = h * math.max(0, grow);
          return Rect.fromLTWH(left, size.height - grown, width, grown);
        }(),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final r in bars(size)) {
      final cut = math.min(r.width * 0.3, r.height / 2);
      final mid = r.center.dx;
      // Left facet: bottom-left, cut corner, top middle, bottom middle.
      canvas.drawPath(
        Path()..addPolygon([
          r.bottomLeft,
          Offset(r.left, r.top + cut),
          Offset(r.left + cut, r.top),
          Offset(mid, r.top),
          Offset(mid, r.bottom),
        ], true),
        Paint()..color = shades[1],
      );
      canvas.drawPath(
        Path()..addPolygon([
          Offset(mid, r.bottom),
          Offset(mid, r.top),
          Offset(r.right - cut, r.top),
          Offset(r.right, r.top + cut),
          r.bottomRight,
        ], true),
        Paint()..color = shades[2],
      );
    }
  }

  @override
  bool shouldRepaint(WeekBarsPainter old) =>
      !listEquals(old.values, values) ||
      !listEquals(old.shades, shades) ||
      old.grow != grow;
}

/// A row of small hexagon pebbles for the last 7 days (spec 7, `stat`
/// streak): filled = done, outlined = not (never a warning colour).
class StreakPebblesPainter extends CustomPainter {
  StreakPebblesPainter({
    required this.days,
    required this.filled,
    required this.empty,
  });

  final List<bool> days;
  final Color filled;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty) return;
    final slot = size.width / days.length;
    final r = math.min(slot * 0.4, size.height / 2);
    for (var i = 0; i < days.length; i++) {
      final c = Offset(slot * (i + 0.5), size.height / 2);
      final hex = Path()..addPolygon(ChartLinePainter.hexagon(c, r), true);
      canvas.drawPath(
        hex,
        days[i]
            ? (Paint()..color = filled)
            : (Paint()
                ..color = empty
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5),
      );
    }
  }

  @override
  bool shouldRepaint(StreakPebblesPainter old) =>
      !listEquals(old.days, days) || old.filled != filled || old.empty != empty;
}

/// Slider knob as a soft crystal of 8 facets (spec 7) that flattens a
/// little while it is dragged.
class CrystalThumbShape extends SliderComponentShape {
  const CrystalThumbShape({required this.shades, this.radius = 13});

  final List<Color> shades;
  final double radius;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      Size.fromRadius(radius);

  /// Facet corners around [c]; [squash] 0–1 flattens up to 20%.
  static List<Offset> corners(Offset c, double r, double squash) => [
    for (var i = 0; i < 8; i++)
      c +
          Offset(
            r * (1 + 0.1 * squash) * math.cos(math.pi / 4 * i + math.pi / 8),
            r * (1 - 0.2 * squash) * math.sin(math.pi / 4 * i + math.pi / 8),
          ),
  ];

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    final pts = corners(center, radius, activationAnimation.value);
    for (var i = 0; i < pts.length; i++) {
      // Upper-left facets lighter, lower-right darker (light from top left).
      final a = math.pi / 4 * i + math.pi / 4;
      final shade = math.sin(a) > 0.3 ? 2 : (math.cos(a) > 0 ? 1 : 0);
      canvas.drawPath(
        Path()..addPolygon([center, pts[i], pts[(i + 1) % pts.length]], true),
        Paint()..color = shades[shade],
      );
    }
  }
}
