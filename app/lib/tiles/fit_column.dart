import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Column that shows only the children that fit completely in the
/// available height, in order; a child that does not fit is skipped. The rest is neither painted, hit-tested nor read by
/// screen readers, so a tile never shows half a row (the full list is in
/// the tile view, 4.6).
///
/// With [tails] > 0 the last [tails] children are "+N więcej" indicators:
/// for n rows there are n + 1 of them, the one at index h meaning "h rows
/// hidden". The column shows as many rows as fit together with the matching
/// indicator, so a cut list always says how much is missing.
///
/// The indicator may reach [tailOverflow] px below the column (into the
/// tile's bottom padding): otherwise a 17 px line a few px too tall cost
/// a whole 48 px row and left that space empty (D3).
class FitColumn extends MultiChildRenderObjectWidget {
  const FitColumn({
    super.key,
    this.spacing = 0,
    this.tails = 0,
    this.tailOverflow = 0,
    super.children,
  });

  final double spacing;
  final int tails;
  final double tailOverflow;

  @override
  RenderFitColumn createRenderObject(BuildContext context) =>
      RenderFitColumn(spacing)
        ..tails = tails
        ..tailOverflow = tailOverflow;

  @override
  void updateRenderObject(BuildContext context, RenderFitColumn renderObject) {
    renderObject
      ..spacing = spacing
      ..tails = tails
      ..tailOverflow = tailOverflow;
  }
}

class _FitParentData extends ContainerBoxParentData<RenderBox> {
  bool visible = true;
}

class RenderFitColumn extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FitParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FitParentData> {
  RenderFitColumn(this._spacing);

  double _spacing;
  double get spacing => _spacing;
  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  int _tails = 0;
  int get tails => _tails;
  set tails(int value) {
    if (value == _tails) return;
    _tails = value;
    markNeedsLayout();
  }

  double _tailOverflow = 0;
  double get tailOverflow => _tailOverflow;
  set tailOverflow(double value) {
    if (value == _tailOverflow) return;
    _tailOverflow = value;
    markNeedsLayout();
  }

  /// Whether [child] is shown after the last layout (tests).
  bool isShown(RenderBox child) =>
      (child.parentData! as _FitParentData).visible;

  /// Number of children shown after the last layout.
  int visibleCount = 0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FitParentData) {
      child.parentData = _FitParentData();
    }
  }

  @override
  void performLayout() {
    if (_tails > 0) return _layoutWithTails();
    final maxH = constraints.maxHeight;
    final childConstraints = BoxConstraints(maxWidth: constraints.maxWidth);
    var y = 0.0;
    visibleCount = 0;
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _FitParentData;
      final top = visibleCount == 0 ? 0.0 : y + spacing;
      // A nested FitColumn (list rows) gets the remaining height and shows
      // as many rows as fit; other children are measured unbounded.
      final nested = child is RenderFitColumn;
      child.layout(
        nested
            ? childConstraints.copyWith(
                maxHeight: (maxH - top).clamp(0.0, double.infinity),
              )
            : childConstraints,
        parentUsesSize: true,
      );
      final empty = nested && child.visibleCount == 0;
      final fits = !empty && top + child.size.height <= maxH + 0.01;
      data.visible = fits;
      if (fits) {
        data.offset = Offset(0, top);
        y = top + child.size.height;
        visibleCount++;
      } else {
        // Skipped; a later, smaller child may still fit (a medium metric
        // tile shows its number when the chart does not fit, D6).
        data.offset = Offset.zero;
      }
      child = data.nextSibling;
    }
    size = constraints.constrain(Size(constraints.maxWidth, y));
  }

  void _layoutWithTails() {
    final maxH = constraints.maxHeight;
    final childConstraints = BoxConstraints(maxWidth: constraints.maxWidth);
    final all = <RenderBox>[];
    var child = firstChild;
    while (child != null) {
      child.layout(childConstraints, parentUsesSize: true);
      final data = child.parentData! as _FitParentData;
      data
        ..visible = false
        ..offset = Offset.zero;
      all.add(child);
      child = data.nextSibling;
    }
    final rows = all.sublist(0, all.length - _tails);
    final tailBoxes = all.sublist(all.length - _tails);
    final n = rows.length;

    bool hasTail(int v) =>
        n - v < tailBoxes.length && tailBoxes[n - v].size.height > 0;

    // Height of the first v rows followed by the indicator for n - v hidden.
    double heightWith(int v) {
      final parts = [
        ...rows.take(v).map((r) => r.size.height),
        if (n - v < tailBoxes.length && tailBoxes[n - v].size.height > 0)
          tailBoxes[n - v].size.height,
      ];
      if (parts.isEmpty) return 0;
      return parts.reduce((a, b) => a + b) + spacing * (parts.length - 1);
    }

    var v = n;
    while (v > 0 &&
        heightWith(v) > maxH + (hasTail(v) ? _tailOverflow : 0) + 0.01) {
      v--;
    }
    final shown = [
      ...rows.take(v),
      if (n - v < tailBoxes.length) tailBoxes[n - v],
    ];
    var y = 0.0;
    visibleCount = 0;
    for (final box in shown) {
      if (box.size.height == 0) continue;
      final top = visibleCount == 0 ? 0.0 : y + spacing;
      final allowance = rows.contains(box) ? 0.0 : _tailOverflow;
      if (top + box.size.height > maxH + allowance + 0.01) break;
      (box.parentData! as _FitParentData)
        ..visible = true
        ..offset = Offset(0, top);
      y = top + box.size.height;
      visibleCount++;
    }
    size = constraints.constrain(Size(constraints.maxWidth, y));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _FitParentData;
      if (data.visible) context.paintChild(child, offset + data.offset);
      child = data.nextSibling;
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    var child = lastChild;
    while (child != null) {
      final data = child.parentData! as _FitParentData;
      if (data.visible) {
        final hit = result.addWithPaintOffset(
          offset: data.offset,
          position: position,
          hitTest: (result, transformed) =>
              child!.hitTest(result, position: transformed),
        );
        if (hit) return true;
      }
      child = data.previousSibling;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _FitParentData;
      if (data.visible) visitor(child);
      child = data.nextSibling;
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) {
    var w = 0.0;
    var child = firstChild;
    while (child != null) {
      final cw = child.getMaxIntrinsicWidth(double.infinity);
      if (cw > w) w = cw;
      child = (child.parentData! as _FitParentData).nextSibling;
    }
    return w;
  }
}
