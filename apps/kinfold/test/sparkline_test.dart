import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/features/trends/sparkline.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const size = Size(100, 64);

  test('higher scores are drawn higher by default', () {
    final points = Sparkline.pointsFor([1, 2], size);
    expect(points.last.dy, lessThan(points.first.dy));
  });

  test('lower-is-better scores are flipped so improvement rises', () {
    // Reaction time fell from 600 ms to 400 ms: an improvement.
    final points = Sparkline.pointsFor([600, 400], size, higherIsBetter: false);
    expect(points.last.dy, lessThan(points.first.dy));
    expect(points.first.dy, closeTo(60, 0.001));
    expect(points.last.dy, closeTo(4, 0.001));
  });

  test('flat and single values stay inside the chart', () {
    for (final p in [
      ...Sparkline.pointsFor([5, 5, 5], size),
      ...Sparkline.pointsFor([5], size),
    ]) {
      expect(p.dx, inInclusiveRange(0, size.width));
      expect(p.dy, inInclusiveRange(0, size.height));
    }
  });
}
