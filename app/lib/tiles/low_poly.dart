import 'dart:math' as math;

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
  });

  final double fraction;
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
    const amplitude = 3.0;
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
      old.fraction != fraction || old.track != track || old.fill != fill;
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
