import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

/// A minimal line chart of scores over time, oldest on the left.
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.values,
    this.height = 64,
    this.higherIsBetter = true,
  });

  final List<double> values;
  final double height;

  /// When false (for example reaction times, where lower is better) the
  /// chart is drawn upside down, so the line always rises as scores improve.
  final bool higherIsBetter;

  /// Where each value is drawn within [size].
  @visibleForTesting
  static List<Offset> pointsFor(
    List<double> values,
    Size size, {
    bool higherIsBetter = true,
  }) {
    if (values.isEmpty) return const [];
    final lo = values.reduce(min);
    final hi = values.reduce(max);
    final span = hi - lo == 0 ? 1 : hi - lo;
    return [
      for (var i = 0; i < values.length; i++)
        Offset(
          values.length == 1 ? 0 : size.width * i / (values.length - 1),
          () {
            var t = (values[i] - lo) / span; // 0 = lowest, 1 = highest
            if (!higherIsBetter) t = 1 - t;
            return size.height - 4 - (size.height - 8) * t;
          }(),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(
      painter: _SparklinePainter(
        values,
        Theme.of(context).colorScheme.primary,
        higherIsBetter: higherIsBetter,
      ),
    ),
  );
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter(this.values, this.color, {required this.higherIsBetter});

  final List<double> values;
  final Color color;
  final bool higherIsBetter;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final points = Sparkline.pointsFor(
      values,
      size,
      higherIsBetter: higherIsBetter,
    );
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(points.last, 5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.color != color ||
      old.higherIsBetter != higherIsBetter ||
      !listEquals(old.values, values);
}
