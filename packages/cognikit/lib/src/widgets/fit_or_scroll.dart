import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Lays out [child], usually a [Column] with [Expanded] parts, in the height
/// available, and scrolls instead of cutting it off when even its smallest
/// layout cannot fit, as on a small phone with very large text.
///
/// The smallest layout is the child's intrinsic height, so wrap parts that
/// can shrink (a picture, a word scaled to fit) in [ShrinkableHeight].
class FitOrScroll extends StatelessWidget {
  /// Creates a layout that fills the height, or scrolls when too tall.
  const FitOrScroll({super.key, required this.child});

  /// What is shown. Its [Expanded] parts share any spare height.
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: IntrinsicHeight(child: child),
      ),
    ),
  );
}

/// Tells [FitOrScroll] that [child] can shrink to [minHeight], such as a
/// word in a [FittedBox] or a square picture area.
class ShrinkableHeight extends SingleChildRenderObjectWidget {
  /// Creates a part that can shrink to [minHeight].
  const ShrinkableHeight({super.key, required this.minHeight, super.child});

  /// The least height the part still works at.
  final double minHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderShrinkableHeight(minHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderShrinkableHeight renderObject,
  ) => renderObject.minHeight = minHeight;
}

/// The render object of [ShrinkableHeight].
class RenderShrinkableHeight extends RenderProxyBox {
  /// Creates a render object reporting [_minHeight] as its intrinsic height.
  RenderShrinkableHeight(this._minHeight);

  double _minHeight;

  /// The intrinsic height reported for the child.
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicHeight(double width) => _minHeight;

  @override
  double computeMaxIntrinsicHeight(double width) => _minHeight;
}
