import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Column that shows only the children that fit completely in the
/// available height. The rest is neither painted, hit-tested nor read by
/// screen readers, so a tile never shows half a row (the full list is in
/// the tile view, 4.6).
class FitColumn extends MultiChildRenderObjectWidget {
  const FitColumn({super.key, this.spacing = 0, super.children});

  final double spacing;

  @override
  RenderFitColumn createRenderObject(BuildContext context) =>
      RenderFitColumn(spacing);

  @override
  void updateRenderObject(BuildContext context, RenderFitColumn renderObject) {
    renderObject.spacing = spacing;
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
    final maxH = constraints.maxHeight;
    final childConstraints = BoxConstraints(maxWidth: constraints.maxWidth);
    var y = 0.0;
    var full = false;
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
      final fits = !full && !empty && top + child.size.height <= maxH + 0.01;
      data.visible = fits;
      if (fits) {
        data.offset = Offset(0, top);
        y = top + child.size.height;
        visibleCount++;
      } else {
        full = true; // Keep order: nothing after a child that did not fit.
        data.offset = Offset.zero;
      }
      child = data.nextSibling;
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
