import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/tiles/soft_body.dart';
import 'package:second_brain/tiles/soft_body_simulator.dart';
import 'package:second_brain/tiles/soft_tile_painter.dart';

void main() {
  test('Catmull–Rom path passes through every point', () {
    final body = SoftBody(size: const Size(178, 160), radius: 22)
      ..kick(const Offset(89, 0), const Offset(0, 400));
    body.advance(4 / 120);
    final path = catmullRomPath(body.points);
    final metric = path.computeMetrics().single;
    for (final p in body.points) {
      var best = double.infinity;
      for (var d = 0.0; d <= metric.length; d += 0.25) {
        final q = metric.getTangentForOffset(d)!.position;
        best = (q - p).distance < best ? (q - p).distance : best;
      }
      expect(best, lessThan(0.3));
    }
  });

  test('dense outline at rest matches the rounded rect', () {
    final body = SoftBody(size: const Size(178, 160), radius: 22);
    final bounds = catmullRomPath(body.densePoints()).getBounds();
    expect(bounds.left, closeTo(0, 0.25));
    expect(bounds.top, closeTo(0, 0.25));
    expect(bounds.right, closeTo(178, 0.25));
    expect(bounds.bottom, closeTo(160, 0.25));
    // Corners follow the 22 pt radius: the point on the diagonal of the
    // top-left corner arc is on the path.
    final corner = const Offset(22, 22) - const Offset(1, 1) / 1.4142 * 22;
    final metric = catmullRomPath(body.densePoints()).computeMetrics().single;
    var best = double.infinity;
    for (var d = 0.0; d <= metric.length; d += 0.1) {
      final q = metric.getTangentForOffset(d)!.position;
      if ((q - corner).distance < best) best = (q - corner).distance;
    }
    expect(best, lessThan(0.3));
  });

  test('outline without a body is the resting body outline (10.1)', () {
    final handle = SoftBodyHandle();
    final painter = SoftTilePainter(
      handle: handle,
      tint: Colors.white,
      radius: 28,
      dark: false,
    );
    const size = Size(358, 323.4);
    List<Offset> samples(Path path) {
      final m = path.computeMetrics().single;
      return [
        for (var d = 0.0; d < m.length; d += 2)
          m.getTangentForOffset(d)!.position,
      ];
    }

    final plain = samples(painter.outline(size));
    handle.body = SoftBody(size: size, radius: 28);
    final resting = samples(painter.outline(size));
    expect(plain.length, resting.length);
    for (var i = 0; i < plain.length; i++) {
      expect((plain[i] - resting[i]).distance, lessThan(1e-6));
    }
  });

  test('urgent wave does not jump when a body starts or rests (10.2)', () {
    final handle = SoftBodyHandle();
    final breath = ValueNotifier<double>(0.3);
    final painter = SoftTilePainter(
      handle: handle,
      tint: Colors.white,
      radius: 28,
      dark: false,
      breath: breath,
    );
    const size = Size(358, 155.7);
    List<Offset> samples(Path path) {
      final m = path.computeMetrics().single;
      return [
        for (var d = 0.0; d < m.length; d += 4)
          m.getTangentForOffset(d)!.position,
      ];
    }

    final waving = samples(painter.outline(size));
    handle.body = SoftBody(size: size, radius: 28); // touched, still at rest
    final simulated = samples(painter.outline(size));
    var worst = 0.0;
    for (var i = 0; i < waving.length && i < simulated.length; i++) {
      final d = (waving[i] - simulated[i]).distance;
      if (d > worst) worst = d;
    }
    expect(worst, lessThan(1));
  });

  test('painter draws the tile shape when there is no body', () {
    final handle = SoftBodyHandle();
    final painter = SoftTilePainter(
      handle: handle,
      tint: Colors.white,
      radius: 22,
      dark: false,
    );
    const size = Size(178, 160);
    final rest = painter.outline(size).getBounds();
    expect(rest.left, closeTo(0, 0.25));
    expect(rest.top, closeTo(0, 0.25));
    expect(rest.right, closeTo(178, 0.25));
    expect(rest.bottom, closeTo(160, 0.25));

    handle.body = SoftBody(size: size, radius: 22)..displaceAll(5);
    expect(painter.outline(size).getBounds().width, closeTo(178 + 10, 0.5));
  });

  testWidgets('simulator ticks while awake, then drops bodies and stops', (
    tester,
  ) async {
    late SoftBodySimulator sim;
    await tester.pumpWidget(_Host(onReady: (s) => sim = s));

    final handle = sim.handleFor('a');
    var repaints = 0;
    handle.addListener(() => repaints++);

    final body = sim.activate('a', const Size(178, 160), 22);
    body.press(const Offset(89, 0));
    expect(sim.isTicking, isTrue);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(repaints, greaterThan(0));
    expect(sim.activeIds, ['a']);

    body.release();
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(sim.isTicking, isFalse);
    expect(handle.body, isNull);
    expect(sim.activeIds, isEmpty);
  });
}

class _Host extends StatefulWidget {
  const _Host({required this.onReady});
  final void Function(SoftBodySimulator) onReady;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with SingleTickerProviderStateMixin {
  late final sim = SoftBodySimulator(this);

  @override
  void initState() {
    super.initState();
    widget.onReady(sim);
  }

  @override
  void dispose() {
    sim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}
