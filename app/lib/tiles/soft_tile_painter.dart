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
  }) : super(repaint: handle);

  final SoftBodyHandle? handle;
  final Color tint;
  final double radius;
  final bool dark;

  Path outline(Size size) {
    final body = handle?.body;
    if (body == null || body.size != size) {
      return Path()..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    }
    return catmullRomPath(body.densePoints());
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = outline(size);
    for (final s in _shadows()) {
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

  List<BoxShadow> _shadows() {
    if (dark) {
      final glow = shiftLightness(tint, 0.15);
      return [BoxShadow(color: glow.withValues(alpha: 0.22), blurRadius: 14)];
    }
    final shadow = tintShadow(tint);
    return [
      BoxShadow(
        color: shadow.withValues(alpha: 0.14),
        offset: const Offset(0, 8),
        blurRadius: 24,
      ),
      BoxShadow(
        color: shadow.withValues(alpha: 0.10),
        offset: const Offset(0, 2),
        blurRadius: 6,
      ),
    ];
  }

  @override
  bool shouldRepaint(SoftTilePainter old) =>
      old.handle != handle ||
      old.tint != tint ||
      old.radius != radius ||
      old.dark != dark;
}
