import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/tile.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/radii.dart';
import '../theme/tokens.dart';
import 'block_data.dart';
import 'fit_column.dart';
import 'icons.dart';
import 'low_poly.dart';

/// Default `max_visible` per tile size (spec 4.1).
int defaultMaxVisible(TileSize size) => switch (size) {
  TileSize.small => 2,
  TileSize.medium => 4,
  TileSize.large => 7,
};

String nextUpText(AppLocalizations l10n, NextUp next) =>
    next.durationMin == null
    ? l10n.nextUp(next.text)
    : l10n.nextUpWithDuration(next.text, next.durationMin!);

String progressText(
  AppLocalizations l10n,
  ProgressData data, {
  bool drop = false,
}) => drop
    ? l10n.progressPercent(data.percent)
    : l10n.progressCount(data.done, data.total);

String countdownText(AppLocalizations l10n, CountdownData data, DateTime now) {
  final days = data.daysFrom(now);
  return switch (days) {
    <= 0 => l10n.countdownToday(data.title),
    1 => l10n.countdownTomorrow(data.title),
    _ => l10n.countdownInDays(data.title, days),
  };
}

/// "80", "72,5", "1 200 kg": at most one decimal, Polish separators.
String formatValue(double value, String? unit) {
  final n = NumberFormat('#,##0.#', 'pl').format(value);
  return unit == null || unit.isEmpty ? n : '$n $unit';
}

/// Screen reader text of a chart (spec 7): "Przysiad: 80 kg, o 5 kg
/// więcej niż 8 tygodni temu", plus the forecast when there is one.
String chartSemanticText(AppLocalizations l10n, MetricSeriesData data) {
  final points = data.points;
  if (points.isEmpty) return '${data.label}. ${l10n.chartEmpty}';
  final last = points.last;
  final value = formatValue(last.value, data.unit);
  final weeks = (last.day.difference(points.first.day).inHours / 24 / 7)
      .round();
  final diff = last.value - points.first.value;
  final diffText = formatValue(diff.abs(), data.unit);
  var text = weeks < 1
      ? l10n.chartValue(data.label, value)
      : diff > 0
      ? l10n.chartChangeUp(data.label, value, diffText, weeks)
      : diff < 0
      ? l10n.chartChangeDown(data.label, value, diffText, weeks)
      : l10n.chartChangeSame(data.label, value, diffText, weeks);
  if (data.forecast case final f?) {
    text += ', ${l10n.chartForecast(formatValue(f.value, data.unit))}';
  }
  return text;
}

/// Days with a value in week bars.
int activeDays(MetricSeriesData data) =>
    data.points.where((p) => p.value > 0).length;

/// Text of a streak (spec 7): never zero, never "streak broken". From
/// 2 days in a row it counts them; otherwise "5 z ostatnich 7 dni";
/// null when the week is empty (only the pebbles show).
String? streakText(AppLocalizations l10n, StatData data) {
  if (data.streak >= 2) return l10n.statStreak(data.streak);
  final done = data.last7.where((d) => d).length;
  return done == 0 ? null : l10n.statOfLast7(done);
}

/// Screen reader text of a `stat` block.
String? statSemanticText(
  AppLocalizations l10n,
  StatData data,
  String? variant,
) {
  if (variant == 'streak') {
    final t = streakText(l10n, data);
    return t == null ? data.label : [?data.label, t].join(': ');
  }
  if (data.value == null) return null;
  final v = formatValue(data.value!, data.unit);
  return data.label == null ? v : l10n.chartValue(data.label!, v);
}

/// Whether [next] points at an entry of the tile that is already done:
/// by `item_id` / `routine_id`, or (no id) by the same text. Such a
/// suggestion is hidden until the AI writes a new one (D4).
bool nextUpDone(NextUp next, List<BlockData?> tileData) {
  final text = next.text.trim().toLowerCase();
  final id = next.itemId ?? next.routineId;
  for (final d in tileData) {
    if (d is! EntriesData) continue;
    for (final e in d.entries) {
      final same = id != null
          ? e.id == id
          : e.label.trim().toLowerCase() == text;
      if (same) return e.done;
    }
  }
  return false;
}

/// Builds the widget of one block. Returns null when there is nothing
/// to show (e.g. an expired AI text or missing data).
Widget? buildBlock({
  required Tile tile,
  required Block block,
  required TileSize size,
  required DateTime now,
  BlockData? data,
  List<BlockData?> tileData = const [],
  void Function(ListEntry entry)? onToggle,
  void Function(double value)? onSlide,
  bool pickPoints = false,
  void Function(BuildContext context, SeriesPoint point)? onDeletePoint,
}) {
  final widget = _buildBlock(
    tile: tile,
    block: block,
    size: size,
    now: now,
    data: data,
    tileData: tileData,
    onToggle: onToggle,
    onSlide: onSlide,
    pickPoints: pickPoints,
    onDeletePoint: onDeletePoint,
  );
  if (widget == null) return null;
  // Text-only blocks are read as part of the tile label (tileSemanticLabel);
  // lists stay separate controls for screen readers.
  final interactive =
      block.type == BlockType.checklist ||
      block.type == BlockType.chips ||
      block.type == BlockType.slider ||
      (pickPoints && block.type == BlockType.chart);
  return interactive ? widget : ExcludeSemantics(child: widget);
}

Widget? _buildBlock({
  required Tile tile,
  required Block block,
  required TileSize size,
  required DateTime now,
  BlockData? data,
  List<BlockData?> tileData = const [],
  void Function(ListEntry entry)? onToggle,
  void Function(double value)? onSlide,
  bool pickPoints = false,
  void Function(BuildContext context, SeriesPoint point)? onDeletePoint,
}) {
  final maxVisible = block.maxVisible ?? defaultMaxVisible(size);
  switch (block.type) {
    case BlockType.status:
      final text = tile.statusText;
      if (text == null || !tile.aiTextVisibleAt(now)) return null;
      return StatusBlock(text: text);
    case BlockType.nextUp:
      final next = tile.nextUp;
      if (next == null ||
          !tile.aiTextVisibleAt(now) ||
          nextUpDone(next, tileData)) {
        return null;
      }
      return NextUpBlock(nextUp: next);
    case BlockType.progress:
      if (data is! ProgressData) return null;
      return ProgressBlock(
        data: data,
        tint: tile.tint,
        drop: block.variant == 'drop',
      );
    case BlockType.checklist:
      if (data is! EntriesData) return null;
      return ChecklistBlock(
        entries: data.entries,
        maxVisible: maxVisible,
        onToggle: onToggle,
      );
    case BlockType.chips:
      if (data is! EntriesData) return null;
      return ChipsBlock(
        entries: data.entries,
        maxVisible: maxVisible,
        onToggle: onToggle,
      );
    case BlockType.countdown:
      if (data is! CountdownData) return null;
      return CountdownBlock(data: data, now: now);
    case BlockType.chart:
      if (data is! MetricSeriesData) return null;
      return block.variant == 'week_bars'
          ? WeekBarsBlock(data: data, tint: tile.tint)
          : ChartLineBlock(
              data: data,
              tint: tile.tint,
              pickPoints: pickPoints,
              onDeletePoint: onDeletePoint,
            );
    case BlockType.stat:
      if (data is! StatData) return null;
      if (block.variant != 'streak' && data.value == null) return null;
      return block.variant == 'streak'
          ? StreakBlock(data: data)
          : StatNumberBlock(data: data);
    case BlockType.slider:
      final min = block.min?.toDouble(), max = block.max?.toDouble();
      if (min == null || max == null || min >= max) return null;
      return SliderBlock(
        label: block.label ?? '',
        // "Energia" under the tile title "Energia" only repeats it (D5).
        showLabel:
            (block.label ?? '').trim().toLowerCase() !=
            tile.title.trim().toLowerCase(),
        min: min,
        max: max,
        step: block.step?.toDouble() ?? 1,
        value: data is SliderData ? data.value : null,
        tint: tile.tint,
        onChanged: onSlide,
      );
  }
}

class StatusBlock extends StatelessWidget {
  const StatusBlock({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodyMedium,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
  );
}

class NextUpBlock extends StatelessWidget {
  const NextUpBlock({super.key, required this.nextUp});
  final NextUp nextUp;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    final label = nextUpText(l10n, nextUp);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surface.withValues(alpha: tokens.isDark ? 0.12 : 0.55),
        borderRadius: BorderRadius.circular(AppRadii.inset),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium!
              .copyWith(fontWeight: FontWeight.w600),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

/// How long the progress bar takes to pour to a new value (spec 5.3).
const pourDuration = Duration(milliseconds: 700);

class ProgressBlock extends StatelessWidget {
  const ProgressBlock({
    super.key,
    required this.data,
    required this.tint,
    this.drop = false,
  });

  final ProgressData data;
  final TileTint tint;
  final bool drop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    final palette = LowPolyPalette(tokens.tint(tint), dark: tokens.isDark);
    final complete = data.total > 0 && data.done >= data.total;
    final label = progressText(l10n, data, drop: drop);
    final text = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        if (complete) ...[
          const SizedBox(width: 4),
          Icon(AppIcons.check, size: 16, color: tokens.text),
        ],
      ],
    );

    // Pours in from the old value to the new one (5.3); the first build
    // shows the value at once. Reduced motion: no animation.
    Widget pour(Widget Function(double fraction, double ripple) paint) =>
        TweenAnimationBuilder<double>(
          tween: Tween(end: data.fraction),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : pourDuration,
          curve: Curves.easeOutCubic,
          builder: (context, f, _) =>
              paint(f, ((data.fraction - f).abs() * 6).clamp(0.0, 1.0)),
        );

    if (drop) {
      return Row(
        children: [
          SizedBox(
            width: 28,
            height: 36,
            child: pour(
              (f, _) => CustomPaint(
                painter: ProgressDropPainter(
                  fraction: f,
                  shades: palette.shades,
                  fill: tokens.positive,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          text,
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 14,
            child: pour(
              (f, ripple) => CustomPaint(
                painter: ProgressBarPainter(
                  fraction: f,
                  ripple: ripple,
                  track: palette.shades[0],
                  fill: tokens.positive,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        text,
      ],
    );
  }
}

/// "+3 więcej" under a list when entries are hidden.
class MoreEntries extends StatelessWidget {
  const MoreEntries({super.key, required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => Text(
    AppLocalizations.of(context).moreEntries(count),
    style: Theme.of(context).textTheme.bodySmall,
  );
}

class ChecklistBlock extends StatelessWidget {
  const ChecklistBlock({
    super.key,
    required this.entries,
    required this.maxVisible,
    this.onToggle,
  });

  final List<ListEntry> entries;
  final int maxVisible;
  final void Function(ListEntry entry)? onToggle;

  @override
  Widget build(BuildContext context) {
    final visible = entries.take(maxVisible).toList();
    final extra = entries.length - visible.length;
    // Rows that do not fit the tile's height are cut too; the indicator
    // always counts everything missing (rows over the limit + cut rows).
    return FitColumn(
      tails: visible.length + 1,
      // "+N więcej" may use most of the tile's 16 px bottom padding.
      tailOverflow: 12,
      children: [
        for (final e in visible)
          ChecklistRow(entry: e, onTap: () => onToggle?.call(e)),
        for (var h = 0; h <= visible.length; h++)
          if (h + extra > 0)
            MoreEntries(count: h + extra)
          else
            const SizedBox.shrink(),
      ],
    );
  }
}

/// A row with a drawn checkbox. The whole row is the touch target,
/// at least 48 pt high (spec 5.1).
class ChecklistRow extends StatelessWidget {
  const ChecklistRow({super.key, required this.entry, required this.onTap});

  final ListEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppColors.of(context);
    final style = Theme.of(context).textTheme.bodyMedium!;
    final goal = entry.weekGoal;
    final progress = goal == null
        ? null
        : AppLocalizations.of(context)
              .quotaProgress(entry.weekCount ?? 0, goal);
    return Semantics(
      container: true,
      checked: entry.done,
      label: progress == null ? entry.label : '${entry.label}, $progress',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.row),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              DropCheckbox(done: entry.done),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  entry.label,
                  style: entry.done
                      ? style.copyWith(color: tokens.textMuted)
                      : style,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (progress != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    progress,
                    style: Theme.of(context).textTheme.bodySmall!
                        .copyWith(color: tokens.textMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ChipsBlock extends StatelessWidget {
  const ChipsBlock({
    super.key,
    required this.entries,
    required this.maxVisible,
    this.onToggle,
  });

  final List<ListEntry> entries;
  final int maxVisible;
  final void Function(ListEntry entry)? onToggle;

  @override
  Widget build(BuildContext context) {
    final visible = entries.take(maxVisible).toList();
    final hidden = entries.length - visible.length;
    return Wrap(
      spacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final e in visible)
          TileChip(entry: e, onTap: () => onToggle?.call(e)),
        if (hidden > 0) MoreEntries(count: hidden),
      ],
    );
  }
}

/// Short label; tapping marks it done. Touch target 48 pt high.
class TileChip extends StatelessWidget {
  const TileChip({super.key, required this.entry, required this.onTap});

  final ListEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppColors.of(context);
    final style = Theme.of(context).textTheme.bodySmall!.copyWith(
      color: entry.done ? tokens.textMuted : tokens.text,
      fontWeight: FontWeight.w600,
    );
    final label = entry.runningOut
        ? AppLocalizations.of(context).pantryRunningOut(entry.label)
        : entry.label;
    return Semantics(
      container: true,
      checked: entry.done,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            widthFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tokens.surface.withValues(
                  alpha: tokens.isDark ? 0.12 : 0.6,
                ),
                borderRadius: BorderRadius.circular(AppRadii.inset),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (entry.done) ...[
                      Icon(AppIcons.check, size: 13, color: style.color),
                      const SizedBox(width: 4),
                    ],
                    // Longer than the tile is wide: "…", not cut off.
                    Flexible(
                      child: Text(
                        entry.label,
                        style: style,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CountdownBlock extends StatelessWidget {
  const CountdownBlock({super.key, required this.data, required this.now});

  final CountdownData data;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Text(
      countdownText(l10n, data, now),
      style: Theme.of(context).textTheme.bodyMedium,
    );
  }
}

/// `chart` line (spec 7): the big latest number next to a low-poly chart
/// that grows from the base with a spring; 0 points → one sentence,
/// 1 point → a single hexagon. At most 3 month labels under it.
class ChartLineBlock extends StatefulWidget {
  const ChartLineBlock({
    super.key,
    required this.data,
    required this.tint,
    this.pickPoints = false,
    this.onDeletePoint,
  });

  final MetricSeriesData data;
  final TileTint tint;

  /// Deletes the measurements behind the picked point (panel, signed in).
  final void Function(BuildContext context, SeriesPoint point)? onDeletePoint;

  /// In the tile panel: tapping the chart shows the nearest point's value
  /// and date under it (4.6).
  final bool pickPoints;

  static const growDuration = Duration(milliseconds: 500);

  /// Month labels under the chart: first, middle and last distinct month.
  static List<String> monthLabels(List<DateTime> days, String locale) {
    final months = <String>[];
    for (final d in days) {
      final m = DateFormat('LLL', locale).format(d);
      if (months.isEmpty || months.last != m) months.add(m);
    }
    if (months.length <= 3) return months;
    return [months.first, months[months.length ~/ 2], months.last];
  }

  @override
  State<ChartLineBlock> createState() => _ChartLineBlockState();
}

class _ChartLineBlockState extends State<ChartLineBlock> {
  /// Index of the point picked in the panel.
  int? picked;

  MetricSeriesData get data => widget.data;

  /// Nearest real point to [dx] on a chart [width] wide (the painter
  /// spreads points and forecast evenly with a 4 px pad).
  int _pointAt(double dx, double width) {
    final all = data.points.length + (data.forecast?.points.length ?? 0);
    if (all == 1) return 0;
    final step = (width - 8) / (all - 1);
    return ((dx - 4) / step).round().clamp(0, data.points.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    if (data.points.isEmpty) {
      return Text(l10n.chartEmpty, style: textTheme.bodyMedium);
    }
    final palette = LowPolyPalette(
      tokens.tint(widget.tint),
      dark: tokens.isDark,
    );
    final forecast = [
      for (final p in data.forecast?.points ?? const <SeriesPoint>[]) p.value,
    ];
    final labels = ChartLineBlock.monthLabels([
      for (final p in data.points) p.day,
      for (final p in data.forecast?.points ?? const <SeriesPoint>[]) p.day,
    ], l10n.localeName);
    final still = MediaQuery.disableAnimationsOf(context);

    Widget chart(double grow) => CustomPaint(
      painter: ChartLinePainter(
        values: [for (final p in data.points) p.value],
        forecast: forecast,
        shades: palette.shades,
        line: tokens.text,
        grow: grow,
      ),
    );

    final value = Text(
      formatValue(data.points.last.value, data.unit),
      style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
    );
    // Large text (5.4): when the number would take over half the width,
    // it goes above the chart instead of squeezing it.
    return LayoutBuilder(
      builder: (context, outer) {
        final measured = TextPainter(
          text: TextSpan(text: value.data, style: value.style),
          textScaler: MediaQuery.textScalerOf(context),
          textDirection: Directionality.of(context),
          maxLines: 1,
        )..layout();
        final stacked = measured.width > outer.maxWidth / 2;
        measured.dispose();
        final plot = _plot(context, l10n, textTheme, labels, still, chart);
        return stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [value, plot],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  value,
                  const SizedBox(width: 12),
                  Expanded(child: plot),
                ],
              );
      },
    );
  }

  Widget _plot(
    BuildContext context,
    AppLocalizations l10n,
    TextTheme textTheme,
    List<String> labels,
    bool still,
    Widget Function(double grow) chart,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, box) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: widget.pickPoints
                ? (d) => setState(
                    () => picked = _pointAt(d.localPosition.dx, box.maxWidth),
                  )
                : null,
            // With many points a fingertip covers several; sliding the
            // finger moves the pick to the point under it (31.2).
            onHorizontalDragUpdate: widget.pickPoints
                ? (d) {
                    final i = _pointAt(d.localPosition.dx, box.maxWidth);
                    if (i != picked) setState(() => picked = i);
                  }
                : null,
            child: SizedBox(
              height: 56,
              width: double.infinity,
              child: still
                  ? chart(1)
                  : TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: ChartLineBlock.growDuration,
                      curve: Curves.easeOutBack,
                      builder: (_, grow, _) => chart(grow),
                    ),
            ),
          ),
        ),
        if (labels.length > 1 || data.points.length > 1)
          Row(
            mainAxisAlignment: labels.length == 1
                ? MainAxisAlignment.center
                : MainAxisAlignment.spaceBetween,
            children: [
              for (final m in labels) Text(m, style: textTheme.bodySmall),
            ],
          ),
        // Wraps: on large text the button goes under the caption
        // instead of squeezing it (5.4).
        if (picked case final i? when i < data.points.length)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  l10n.chartPoint(
                    formatValue(data.points[i].value, data.unit),
                    DateFormat(
                      'd MMM',
                      l10n.localeName,
                    ).format(data.points[i].day),
                  ),
                  key: const Key('chart-point'),
                  style: textTheme.bodyMedium,
                ),
              ),
              if (widget.onDeletePoint != null &&
                  data.points[i].entryIds.isNotEmpty)
                TextButton(
                  onPressed: () {
                    final point = data.points[i];
                    setState(() => picked = null);
                    widget.onDeletePoint!(context, point);
                  },
                  child: Text(l10n.chartDeletePoint),
                ),
            ],
          ),
      ],
    );
  }
}

/// `chart` week_bars (spec 7): days with a value in big type next to
/// 7 crystal bars.
class WeekBarsBlock extends StatelessWidget {
  const WeekBarsBlock({super.key, required this.data, required this.tint});

  final MetricSeriesData data;
  final TileTint tint;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    final palette = LowPolyPalette(tokens.tint(tint), dark: tokens.isDark);
    Widget bars(double grow) => CustomPaint(
      painter: WeekBarsPainter(
        values: [for (final p in data.points) p.value],
        shades: palette.shades,
        grow: grow,
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: Text(
            l10n.weekBarsDays(activeDays(data)),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 112,
          height: 36,
          // Grows from the base with a spring, like the line chart (spec 7).
          child: MediaQuery.disableAnimationsOf(context)
              ? bars(1)
              : TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: ChartLineBlock.growDuration,
                  curve: Curves.easeOutBack,
                  builder: (_, grow, _) => bars(grow),
                ),
        ),
      ],
    );
  }
}

/// `stat` number: one big number with its label ("80 kg · Przysiad").
class StatNumberBlock extends StatelessWidget {
  const StatNumberBlock({super.key, required this.data});

  final StatData data;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) => _row(textTheme, constraints.maxWidth),
    );
  }

  Widget _row(TextTheme textTheme, double maxWidth) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        // A very long number shrinks to fit instead of overflowing (41.3);
        // digits are never cut off.
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              formatValue(data.value!, data.unit),
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        if (data.label != null) ...[
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              data.label!,
              style: textTheme.bodyMedium,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }
}

/// `stat` streak: 7 pebbles and a kind sentence.
class StreakBlock extends StatelessWidget {
  const StreakBlock({super.key, required this.data});

  final StatData data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColors.of(context);
    final text = streakText(l10n, data);
    return Row(
      children: [
        SizedBox(
          width: 112,
          height: 16,
          child: CustomPaint(
            painter: StreakPebblesPainter(
              days: data.last7,
              filled: tokens.positive,
              empty: tokens.textMuted,
            ),
          ),
        ),
        if (text != null) ...[
          const SizedBox(width: 10),
          Flexible(
            child: Text(text, style: Theme.of(context).textTheme.labelLarge),
          ),
        ],
      ],
    );
  }
}

/// `slider` (spec 4.1, 7): a thick rounded track with a crystal knob. The
/// value is saved when the finger lifts (one entry per day, overwritten).
class SliderBlock extends StatefulWidget {
  const SliderBlock({
    super.key,
    required this.label,
    required this.min,
    required this.max,
    required this.step,
    required this.tint,
    this.showLabel = true,
    this.value,
    this.onChanged,
  });

  final String label;
  final double min;
  final double max;
  final double step;
  final TileTint tint;

  /// Visible label above the track; when false it is still read by screen
  /// readers (and in the slider's value).
  final bool showLabel;

  /// Today's saved value; null = not rated yet (the knob waits in the middle).
  final double? value;
  final void Function(double value)? onChanged;

  @override
  State<SliderBlock> createState() => _SliderBlockState();
}

class _SliderBlockState extends State<SliderBlock> {
  double? _dragging;

  @override
  void didUpdateWidget(SliderBlock old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _dragging = null;
  }

  double get _shown =>
      (_dragging ?? widget.value ?? (widget.min + widget.max) / 2).clamp(
        widget.min,
        widget.max,
      );

  int? get _divisions {
    final n = ((widget.max - widget.min) / widget.step).round();
    return n > 0 && n <= 100 ? n : null;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppColors.of(context);
    final palette = LowPolyPalette(
      tokens.tint(widget.tint),
      dark: tokens.isDark,
    );
    final textTheme = Theme.of(context).textTheme;
    final rated = _dragging != null || widget.value != null;
    final valueText = formatValue(_shown, null);
    // Its own node, so on the dashboard it is not merged into the tile's
    // button and keeps its increase/decrease actions (spec 5.4).
    return Semantics(
      container: true,
      child: _content(context, tokens, palette, textTheme, rated, valueText),
    );
  }

  Widget _content(
    BuildContext context,
    ThemeTokens tokens,
    LowPolyPalette palette,
    TextTheme textTheme,
    bool rated,
    String valueText,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showLabel || rated)
          Row(
            children: [
              Expanded(
                child: widget.showLabel
                    ? Text(
                        widget.label,
                        style: textTheme.bodyMedium,
                        overflow: TextOverflow.ellipsis,
                      )
                    : Semantics(label: widget.label),
              ),
              if (rated) Text(valueText, style: textTheme.labelLarge),
            ],
          )
        else
          Semantics(label: widget.label),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 12,
            activeTrackColor: palette.shades[1],
            inactiveTrackColor: palette.shades[0],
            thumbShape: CrystalThumbShape(
              shades: [
                tokens.text.withValues(alpha: 0.75),
                tokens.text.withValues(alpha: 0.88),
                tokens.text,
              ],
            ),
            overlayShape: SliderComponentShape.noOverlay,
            tickMarkShape: SliderTickMarkShape.noTickMark,
            showValueIndicator: ShowValueIndicator.never,
          ),
          child: SizedBox(
            height: 48,
            child: Slider(
              value: _shown,
              min: widget.min,
              max: widget.max,
              divisions: _divisions,
              semanticFormatterCallback: (v) =>
                  '${widget.label}: ${formatValue(v, null)}',
              onChanged: widget.onChanged == null
                  ? null
                  : (v) => setState(() => _dragging = v),
              // The dragged value stays until the saved one comes back.
              onChangeEnd: (v) => widget.onChanged?.call(v),
            ),
          ),
        ),
      ],
    );
  }
}

/// Fill time of the drop checkbox (spec 5.3).
const dropFillDuration = Duration(milliseconds: 360);

/// Drawn checkbox that fills like a drop of water (spec 5.3): a circle
/// grows from the center with a small overshoot, then the tick appears.
/// Unchecking drains it faster. With reduced motion only a short fade.
class DropCheckbox extends StatelessWidget {
  const DropCheckbox({super.key, required this.done});
  final bool done;

  @override
  Widget build(BuildContext context) {
    final tokens = AppColors.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: done ? 1 : 0),
      duration: still
          ? const Duration(milliseconds: 150)
          : done
          ? dropFillDuration
          : const Duration(milliseconds: 200),
      curve: still || !done ? Curves.easeOut : Curves.easeOutBack,
      builder: (context, fill, _) {
        final f = fill.clamp(0.0, 1.2);
        return SizedBox(
          width: 22,
          height: 22,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.checkbox),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Outline fades out as the drop fills the box.
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadii.checkbox),
                    border: Border.all(
                      color: tokens.textMuted.withValues(
                        alpha: (1 - f).clamp(0.0, 1.0),
                      ),
                      width: 2,
                    ),
                  ),
                ),
                if (still)
                  Opacity(
                    key: const Key('drop-fill'),
                    opacity: f.clamp(0.0, 1.0),
                    child: ColoredBox(
                      color: tokens.positive,
                      child: const SizedBox.expand(),
                    ),
                  )
                else
                  // Diameter 1.42 × side covers the corners at f = 1.
                  OverflowBox(
                    maxWidth: 40,
                    maxHeight: 40,
                    child: Container(
                      key: const Key('drop-fill'),
                      width: 31 * f,
                      height: 31 * f,
                      decoration: BoxDecoration(
                        color: tokens.positive,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                Opacity(
                  opacity: ((f - 0.6) / 0.4).clamp(0.0, 1.0),
                  child: Icon(AppIcons.check, size: 16, color: tokens.onAccent),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
