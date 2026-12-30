import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'tone.dart';

/// Number of scallops that fit [width] at roughly [size] each.
int _scallops(double width, double size) => math.max(1, (width / size).round());

/// The restaurant awning at the top of every screen: Foodie's brand circles,
/// lined up as the scalloped edge of a shop front.
class Awning extends StatelessWidget {
  const Awning({required this.child, this.tone = Tone.lime, super.key});
  final Widget child;
  final Tone tone;

  static const drop = 18.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _AwningPainter(
      field: tone.field,
      stripe: tone.deep,
    ),
    child: Padding(
      padding: const EdgeInsets.only(bottom: drop),
      child: child,
    ),
  );
}

class _AwningPainter extends CustomPainter {
  const _AwningPainter({required this.field, required this.stripe});
  final Color field, stripe;

  @override
  void paint(Canvas canvas, Size size) {
    final count = _scallops(size.width, 34);
    final width = size.width / count;
    final top = size.height - Awning.drop;
    final shadow = Paint()..color = brand.withValues(alpha: .1);
    for (final pass in [true, false]) {
      for (var i = 0; i < count; i++) {
        final scallop = Path()
          ..moveTo(i * width, top - 1)
          ..lineTo((i + 1) * width, top - 1)
          ..lineTo((i + 1) * width, top)
          ..arcToPoint(
            Offset(i * width, top),
            radius: Radius.elliptical(width / 2, Awning.drop - 3),
          )
          ..close();
        if (pass) {
          canvas.drawPath(scallop.shift(const Offset(0, 3)), shadow);
        } else {
          canvas.drawPath(
            scallop,
            Paint()..color = i.isEven ? field : stripe,
          );
        }
      }
    }
    canvas.drawRect(
      Rect.fromLTRB(0, 0, size.width, top),
      Paint()..color = field,
    );
  }

  @override
  bool shouldRepaint(_AwningPainter old) =>
      old.field != field || old.stripe != stripe;
}

/// Cuts a scalloped lower edge, used for receipts.
class ScallopClipper extends CustomClipper<Path> {
  const ScallopClipper({this.radius = 22, this.depth = 8});
  final double radius, depth;

  @override
  Path getClip(Size size) {
    final count = _scallops(size.width, 20);
    final width = size.width / count;
    final bottom = size.height - depth;
    final path = Path()
      ..moveTo(0, radius)
      ..arcToPoint(Offset(radius, 0), radius: Radius.circular(radius))
      ..lineTo(size.width - radius, 0)
      ..arcToPoint(
        Offset(size.width, radius),
        radius: Radius.circular(radius),
      )
      ..lineTo(size.width, bottom);
    for (var i = count - 1; i >= 0; i--) {
      path.arcToPoint(
        Offset(i * width, bottom),
        radius: Radius.elliptical(width / 2, depth),
      );
    }
    return path..close();
  }

  @override
  bool shouldReclip(ScallopClipper old) =>
      old.radius != radius || old.depth != depth;
}

/// A tile of plates, leaves and peas drawn from [seed]. It stands in for a
/// missing photo, and a restaurant always gets the same tile.
class PlatePattern extends StatelessWidget {
  const PlatePattern({
    required this.seed,
    this.rows = 2,
    this.tone,
    super.key,
  });
  final String seed;

  /// Pins the main color, such as the one a restaurant already has.
  final Tone? tone;
  final int rows;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      painter: _PlatePainter(seed, rows, tone),
      child: const SizedBox.expand(),
    ),
  );
}

class _PlatePainter extends CustomPainter {
  const _PlatePainter(this.seed, this.rows, this.tone);
  final Tone? tone;
  final String seed;
  final int rows;

  static const _palettes = [
    [brand, lime, Color(0xfff4c4c5), tomato],
    [Color(0xffaed3ea), brand, card, Color(0xfff6d873)],
    [Color(0xfff4a287), brand, Color(0xfff6d873), card],
    [leaf, Color(0xfff6d873), brand, Color(0xfff4c4c5)],
    [Color(0xffd1c1ec), brand, Color(0xfff4a287), card],
    [Color(0xffabdcc0), brand, tomato, Color(0xfff6d873)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    var state = seed.codeUnits.fold(
      17,
      (hash, unit) => (hash * 31 + unit) & 0x3fffffff,
    );
    int next(int limit) {
      state = (state * 1103515245 + 12345) & 0x3fffffff;
      return (state >> 12) % limit;
    }

    final colors = switch (tone) {
      final tone? => [tone.field, brand, tone.deep, card],
      null => _palettes[next(_palettes.length)],
    };
    final cell = size.height / rows;
    final columns = (size.width / cell).ceil();
    final center = Offset(cell / 2, cell / 2);
    canvas.clipRect(Offset.zero & size);
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final base = next(colors.length);
        final accent = (base + 1 + next(colors.length - 1)) % colors.length;
        final ground = Paint()..color = colors[base];
        final fill = Paint()..color = colors[accent];
        canvas
          ..save()
          ..translate(column * cell, row * cell)
          ..clipRect(Rect.fromLTWH(0, 0, cell + .5, cell + .5))
          ..drawPaint(ground)
          ..translate(center.dx, center.dy)
          ..rotate(next(4) * math.pi / 2)
          ..translate(-center.dx, -center.dy);
        switch (next(5)) {
          case 0: // plate
            canvas
              ..drawCircle(center, cell * .4, fill)
              ..drawCircle(center, cell * .22, ground);
          case 1: // leaf
            canvas.drawPath(
              Path()
                ..moveTo(0, 0)
                ..arcToPoint(Offset(cell, cell), radius: Radius.circular(cell))
                ..arcToPoint(Offset.zero, radius: Radius.circular(cell)),
              fill,
            );
          case 2: // slice
            canvas.drawCircle(Offset.zero, cell, fill);
          case 3: // two bowls
            for (final y in [0.0, cell / 2]) {
              canvas.drawArc(
                Rect.fromLTWH(0, y - cell / 2, cell, cell),
                0,
                math.pi,
                true,
                fill,
              );
            }
          default: // peas
            for (final x in [.28, .72]) {
              for (final y in [.28, .72]) {
                canvas.drawCircle(Offset(cell * x, cell * y), cell * .15, fill);
              }
            }
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_PlatePainter old) =>
      old.seed != seed || old.rows != rows || old.tone != tone;
}
