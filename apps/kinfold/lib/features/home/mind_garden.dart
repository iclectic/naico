import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// A small garden that grows one flower per finished game.
///
/// There is deliberately no wilting or loss: missing a day never takes
/// anything away.
class MindGarden extends StatelessWidget {
  const MindGarden({super.key, required this.points, this.height = 160});

  final int points;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Your mind garden has $points flowers',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _GardenPainter(
              points: points,
              sky: scheme.primaryContainer,
              ground: scheme.secondary,
              stem: scheme.primary,
              petals: [
                const Color(0xFFE57373),
                const Color(0xFFFFB74D),
                const Color(0xFFBA68C8),
                const Color(0xFF64B5F6),
                const Color(0xFFFFF176),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GardenPainter extends CustomPainter {
  _GardenPainter({
    required this.points,
    required this.sky,
    required this.ground,
    required this.stem,
    required this.petals,
  });

  final int points;
  final Color sky;
  final Color ground;
  final Color stem;
  final List<Color> petals;

  static const _maxFlowers = 24;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = sky);
    final groundTop = size.height * 0.78;
    canvas.drawRect(
      Rect.fromLTRB(0, groundTop, size.width, size.height),
      Paint()..color = ground,
    );

    final flowers = min(points, _maxFlowers);
    // Fixed seed so flowers keep their place as the garden grows.
    final random = Random(7);
    final stemPaint = Paint()
      ..color = stem
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < flowers; i++) {
      final x = size.width * (0.05 + 0.9 * random.nextDouble());
      final h = size.height * (0.25 + 0.3 * random.nextDouble());
      final top = Offset(x, groundTop - h);
      canvas.drawLine(Offset(x, groundTop + 4), top, stemPaint);
      final petalPaint = Paint()..color = petals[i % petals.length];
      const r = 7.0;
      for (var p = 0; p < 5; p++) {
        final a = p * 2 * pi / 5;
        canvas.drawCircle(top + Offset(cos(a) * r, sin(a) * r), r, petalPaint);
      }
      canvas.drawCircle(top, r * 0.7, Paint()..color = const Color(0xFFFFE082));
    }
  }

  @override
  bool shouldRepaint(_GardenPainter old) =>
      old.points != points || old.sky != sky || old.ground != ground;
}
