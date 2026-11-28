import 'dart:math' as math;
import 'package:flutter/widgets.dart';

/// A schematic of the ring used on pairing and device settings.
class RingFigure extends StatelessWidget {
  const RingFigure({super.key, this.width = 118});
  final double width;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: width,
      height: width * .69,
      child: const CustomPaint(painter: _RingPainter()),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 150);
    canvas.translate(75, 55);
    canvas.rotate(-math.pi / 7);
    final outer = Rect.fromCenter(center: Offset.zero, width: 129, height: 69);
    final hole = Rect.fromCenter(
      center: const Offset(0, -3),
      width: 99,
      height: 43,
    );
    Path band(Rect outer, Rect inner) => Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(outer)
      ..addOval(inner);
    final depth = band(
      outer.shift(const Offset(0, 7)),
      hole.shift(const Offset(0, -1)),
    );
    canvas.drawPath(
      depth,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xff64556e),
            Color(0xff332a3d),
            Color(0xff887996),
            Color(0xff43384b),
          ],
          stops: [0, .25, .7, 1],
        ).createShader(outer),
    );
    canvas.drawPath(
      band(outer, hole),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xffaea2bd),
            Color(0xfff1eaf7),
            Color(0xff81708f),
            Color(0xff493c55),
            Color(0xffbdaec8),
          ],
          stops: [0, .21, .49, .74, 1],
        ).createShader(outer),
    );
    canvas.drawOval(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9
        ..color = const Color(0xffd3c8da),
    );
    canvas.drawArc(
      hole,
      math.pi,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xff63546d),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) => false;
}
