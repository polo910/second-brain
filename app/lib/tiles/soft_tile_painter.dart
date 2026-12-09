import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tile_colors.dart';
import 'soft_body.dart';

/// Closed smooth path through [points]: uniform Catmull–Rom converted
/// to cubic Bézier segments (spec 5.2).
Path catmullRomPath(List<Offset> points) {
  final n = points.length;
  final path = Path()..moveTo(points[0].dx, points[0].dy);
  for (var i = 0; i < n; i++) {
    final p0 = points[(i - 1 + n) % n];
    final p1 = points[i];
    final p2 = points[(i + 1) % n];
    final p3 = points[(i + 2) % n];
    final c1 = p1 + (p2 - p0) / 6;
    final c2 = p2 - (p3 - p1) / 6;
    path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
  }
  return path..close();
}

/// Holds the soft body of one tile while it is simulated. Null body
/// means the tile is drawn as a plain rounded rect.
class SoftBodyHandle extends ChangeNotifier {
  SoftBody? _body;
  SoftBody? get body => _body;
  set body(SoftBody? value) {
    _body = value;
    notifyListeners();
  }

  void tick() => notifyListeners();
}

/// Tile background: soft outline (or RRect when not simulated), vertical
/// tint gradient and tinted shadows / dark-theme glow (spec 5.1).
class SoftTilePainter extends CustomPainter {
  SoftTilePainter({
    required this.handle,
    required this.tint,
    required this.radius,
    required this.dark,
    double? darkness,
    this.breath,
  }) : darkness = darkness ?? (dark ? 1.0 : 0.0),
       super(repaint: Listenable.merge([handle, breath]));

  final SoftBodyHandle? handle;

  /// Phase (0..1) of the urgent breathing wave; null when calm.
  final ValueListenable<double>? breath;
  SoftBody? _geometry;
  final Color tint;
  final double radius;
  final bool dark;

  /// See [ThemeTokens.darkness]: shadows fade out as the glow fades in.
  final double darkness;

  Path outline(Size size) {
    final body = handle?.body;
    final phase = breath?.value;
    if (body != null && sameTileSize(body.size, size)) {
      if (phase == null) return catmullRomPath(body.densePoints());
      // Urgent tile touched: the wave keeps going on top of the
      // simulation, so the outline does not jump when the body starts or
      // comes to rest (10.2).
      final wave = body.waveOffsets(phase * 2 * math.pi);
      return catmullRomPath(
        body.densePoints(
          offsetsOverride: [
            for (var i = 0; i < body.count; i++) body.offsets[i] + wave[i],
          ],
        ),
      );
    }
    if (phase != null) {
      final g = _geometry?.size == size
          ? _geometry!
          : _geometry = SoftBody(size: size, radius: radius);
      return catmullRomPath(
        g.densePoints(offsetsOverride: g.waveOffsets(phase * 2 * math.pi)),
      );
    }
    return restPath(size, radius);
  }

  static final _restPaths = <(Size, double), Path>{};

  /// Outline at rest: the same spline the simulation draws, not `addRRect`.
  /// The engine turns a rounded-rect path into `drawRRect`, whose blurred
  /// shadow is rendered differently from a path's, so the shadow changed
  /// every time a tile started or stopped simulating (blocker "walls
  /// flicker slightly", 10.1). Cached per size.
  static Path restPath(Size size, double radius) {
    if (_restPaths.length > 64) _restPaths.clear();
    return _restPaths.putIfAbsent(
      (size, radius),
      () => catmullRomPath(SoftBody(size: size, radius: radius).densePoints()),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = outline(size);
    for (final s in shadows()) {
      canvas.drawPath(
        path.shift(s.offset),
        Paint()
          ..color = s.color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.blurSigma),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tintTop(tint), tint],
        ).createShader(Offset.zero & size),
    );
  }

  /// Tinted shadows in light themes, a soft glow in Ciemny, cross-faded
  /// by [darkness] while the theme changes (no jump halfway, 33.1).
  @visibleForTesting
  List<BoxShadow> shadows() {
    final d = darkness.clamp(0.0, 1.0);
    final shadow = tintShadow(tint);
    return [
      if (d > 0)
        BoxShadow(
          color: shiftLightness(tint, 0.15).withValues(alpha: 0.22 * d),
          blurRadius: 14,
        ),
      if (d < 1) ...[
        BoxShadow(
          color: shadow.withValues(alpha: 0.14 * (1 - d)),
          offset: const Offset(0, 8),
          blurRadius: 24,
        ),
        BoxShadow(
          color: shadow.withValues(alpha: 0.10 * (1 - d)),
          offset: const Offset(0, 2),
          blurRadius: 6,
        ),
      ],
    ];
  }

  @override
  bool shouldRepaint(SoftTilePainter old) =>
      old.handle != handle ||
      old.tint != tint ||
      old.radius != radius ||
      old.dark != dark ||
      old.darkness != darkness ||
      old.breath != breath;
}
