import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/tile.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/tokens.dart';
import '../../tiles/soft_body.dart';
import '../../tiles/soft_body_simulator.dart';
import '../../tiles/soft_tile.dart';
import '../../tiles/tile_card.dart';
import 'motion.dart';

/// Tile physics parameters used by the dashboard; changed live by the
/// hidden tuning screen in demo mode (7.16). Kept in memory only.
class SoftBodyParamsSetting extends Notifier<SoftBodyParams> {
  @override
  SoftBodyParams build() => const SoftBodyParams();

  void set(SoftBodyParams value) => state = value;

  void reset() => state = const SoftBodyParams();
}

final softBodyParamsProvider =
    NotifierProvider<SoftBodyParamsSetting, SoftBodyParams>(
      SoftBodyParamsSetting.new,
    );

/// One slider of the tuning screen.
class PhysicsSlider {
  const PhysicsSlider(this.name, this.min, this.max, this.get, this.set);

  /// Field name in [SoftBodyParams] (also used in the copied text).
  final String name;
  final double min;
  final double max;
  final double Function(SoftBodyParams p) get;
  final SoftBodyParams Function(SoftBodyParams p, double v) set;
}

final physicsSliders = <PhysicsSlider>[
  PhysicsSlider(
    'stiffness',
    40,
    600,
    (p) => p.stiffness,
    (p, v) => p.copyWith(stiffness: v),
  ),
  PhysicsSlider(
    'dampingRatio',
    0.1,
    1.2,
    (p) => p.dampingRatio,
    (p, v) => p.copyWith(dampingRatio: v),
  ),
  PhysicsSlider(
    'neighborFactor',
    0,
    1,
    (p) => p.neighborFactor,
    (p, v) => p.copyWith(neighborFactor: v),
  ),
  PhysicsSlider(
    'maxDeformFraction',
    0.02,
    0.25,
    (p) => p.maxDeformFraction,
    (p, v) => p.copyWith(maxDeformFraction: v),
  ),
  PhysicsSlider(
    'pressReachFraction',
    0.1,
    1,
    (p) => p.pressReachFraction,
    (p, v) => p.copyWith(pressReachFraction: v),
  ),
  PhysicsSlider(
    'pressDepthFraction',
    0,
    0.25,
    (p) => p.pressDepthFraction,
    (p, v) => p.copyWith(pressDepthFraction: v),
  ),
  PhysicsSlider(
    'dragGain',
    0,
    0.02,
    (p) => p.dragGain,
    (p, v) => p.copyWith(dragGain: v),
  ),
];

String _label(AppLocalizations l10n, String name) => switch (name) {
  'stiffness' => l10n.physicsStiffness,
  'dampingRatio' => l10n.physicsDamping,
  'neighborFactor' => l10n.physicsNeighbor,
  'maxDeformFraction' => l10n.physicsMaxDeform,
  'pressReachFraction' => l10n.physicsPressReach,
  'pressDepthFraction' => l10n.physicsPressDepth,
  _ => l10n.physicsInertia,
};

String _format(double v) => v.toStringAsFixed(v.abs() >= 10 ? 0 : 4);

/// Text copied to the clipboard: ready to paste into [SoftBodyParams].
String physicsValuesText(SoftBodyParams p) => [
  'SoftBodyParams(',
  for (final s in physicsSliders) '  ${s.name}: ${_format(s.get(p))},',
  ')',
].join('\n');

/// Hidden tile physics tuning screen (demo mode, from Settings; 7.16).
class PhysicsTuningScreen extends ConsumerWidget {
  const PhysicsTuningScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final params = ref.watch(softBodyParamsProvider);
    final setting = ref.read(softBodyParamsProvider.notifier);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.physicsTuningTitle),
        backgroundColor: Colors.transparent,
      ),
      body: Column(
        children: [
          const SizedBox(height: 8),
          Text(l10n.physicsTuningHint, style: textTheme.bodySmall),
          const SizedBox(height: 220, child: PhysicsPreview()),
          Expanded(
            child: ListView(
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom + 16,
              ),
              children: [
                for (final s in physicsSliders)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_label(l10n, s.name)}: ${_format(s.get(params))}',
                          style: textTheme.bodyMedium,
                        ),
                        Slider(
                          key: Key('physics-${s.name}'),
                          min: s.min,
                          max: s.max,
                          value: s.get(params).clamp(s.min, s.max),
                          label: _label(l10n, s.name),
                          onChanged: (v) => setting.set(s.set(params, v)),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: setting.reset,
                        child: Text(l10n.physicsReset),
                      ),
                      FilledButton(
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: physicsValuesText(params)),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(l10n.physicsCopied)),
                            );
                          }
                        },
                        child: Text(l10n.physicsCopy),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Live preview: one tile with its own simulator using the current
/// parameters. Press to dent it, pan to feel the water's inertia.
class PhysicsPreview extends ConsumerStatefulWidget {
  const PhysicsPreview({super.key});

  @override
  ConsumerState<PhysicsPreview> createState() => PhysicsPreviewState();
}

class PhysicsPreviewState extends ConsumerState<PhysicsPreview>
    with SingleTickerProviderStateMixin {
  static const id = 'preview';
  static const size = Size(178, 160);
  static final radius = tileRadius(TileSize.small);

  late final simulator = SoftBodySimulator(this);
  Offset shift = Offset.zero;
  Offset _lastVelocity = Offset.zero;
  Offset _lastShift = Offset.zero;
  Duration _lastTime = Duration.zero;

  Tile _tile(AppLocalizations l10n) => Tile(
    id: id,
    userId: 'demo',
    key: 'preview',
    title: l10n.physicsPreview,
    icon: 'sparkle',
    tint: TileTint.mint,
    size: TileSize.small,
    position: 0,
  );

  @override
  void dispose() {
    simulator.dispose();
    super.dispose();
  }

  bool get _reduceMotion => reduceMotionOf(context, ref);

  void _press(Offset local) {
    if (_reduceMotion) return;
    simulator.activate(id, size, radius).press(local);
  }

  void _release() => simulator.handleFor(id).body?.release();

  void _panStart(DragStartDetails _) {
    _lastTime = Duration.zero;
    _lastVelocity = Offset.zero;
  }

  // Sampled once per frame on the frame clock, like the dashboard drag
  // (D1): several pointer events arrive within one frame, microseconds
  // apart, and dividing by such a dt gave huge accelerations, so the
  // preview stayed dented during steady motion and misled the tuning.
  void _panUpdate(DragUpdateDetails d) {
    setState(() => shift += d.delta);
    final now = SchedulerBinding.instance.currentSystemFrameTimeStamp;
    if (_lastTime == Duration.zero) {
      _lastTime = now;
      _lastShift = shift;
      return;
    }
    final dt = (now - _lastTime).inMicroseconds / 1e6;
    if (dt <= 0) return;
    final velocity = (shift - _lastShift) / dt;
    if (!_reduceMotion) {
      simulator
          .activate(id, size, radius)
          .drag((velocity - _lastVelocity) / dt);
    }
    _lastVelocity = velocity;
    _lastTime = now;
    _lastShift = shift;
  }

  void _panEnd(DragEndDetails _) {
    simulator.handleFor(id).body?.drag(Offset.zero);
    setState(() => shift = Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    simulator.params = ref.watch(softBodyParamsProvider);
    return LayoutBuilder(
      builder: (context, box) {
        final maxX = (box.maxWidth - size.width) / 2;
        final maxY = (box.maxHeight - size.height) / 2;
        final clamped = Offset(
          shift.dx.clamp(-maxX, maxX),
          shift.dy.clamp(-maxY, maxY),
        );
        return Center(
          child: Transform.translate(
            offset: clamped,
            child: GestureDetector(
              onPanStart: _panStart,
              onPanUpdate: _panUpdate,
              onPanEnd: _panEnd,
              child: SizedBox.fromSize(
                size: size,
                child: SoftTile(
                  key: const Key('physics-preview'),
                  tile: _tile(AppLocalizations.of(context)),
                  size: TileSize.small,
                  handle: simulator.handleFor(id),
                  onPress: _press,
                  onRelease: _release,
                  reduceMotion: _reduceMotion,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
