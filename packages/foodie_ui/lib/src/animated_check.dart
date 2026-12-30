import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// A plate drops in, the check draws itself and leaves burst out around it.
/// Plays once.
class AnimatedCheck extends StatelessWidget {
  const AnimatedCheck({this.size = 240, this.label, super.key});
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: label,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: reduceMotion(context) ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      builder: (context, value, _) => CustomPaint(
        size: Size.square(size),
        painter: _CheckPainter(value),
      ),
    ),
  );
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.progress);
  final double progress;

  static double _phase(double value, double from, double to, Curve curve) =>
      curve.transform(((value - from) / (to - from)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 240;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(unit);

    final burst = _phase(progress, .35, 1, Curves.easeOutCubic);
    if (burst > 0) {
      const colors = [limeDeep, tomato, leaf, lime];
      for (var index = 0; index < 12; index++) {
        final length = 20 * burst;
        canvas
          ..save()
          ..rotate(index * math.pi / 6)
          ..translate(0, -(66 + 32 * burst));
        canvas
          ..drawPath(
            Path()
              ..moveTo(0, 0)
              ..arcToPoint(
                Offset(0, -length),
                radius: Radius.circular(length * .72),
              )
              ..arcToPoint(
                Offset.zero,
                radius: Radius.circular(length * .72),
              ),
            Paint()..color = colors[index % colors.length],
          )
          ..restore();
      }
    }

    final plate = _phase(progress, 0, .5, Curves.easeOutBack);
    canvas
      ..drawCircle(Offset.zero, 78 * plate, Paint()..color = lime)
      ..drawCircle(Offset.zero, 58 * plate, Paint()..color = brand);

    final stroke = _phase(progress, .35, .75, Curves.easeInOutCubic);
    if (stroke > 0) {
      final metric = (Path()
            ..moveTo(-23, 2)
            ..lineTo(-7, 18)
            ..lineTo(24, -16))
          .computeMetrics()
          .first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * stroke),
        Paint()
          ..color = card
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 9,
      );
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.progress != progress;
}
