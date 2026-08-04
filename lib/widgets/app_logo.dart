import 'package:flutter/material.dart';

class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 36});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF15151F),
        borderRadius: BorderRadius.circular(size * 0.18),
      ),
      child: CustomPaint(
        painter: _LogoPainter(),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 512;

    final bluePaint = Paint()
      ..color = const Color(0xFF3E6BF6)
      ..strokeWidth = 46 * s
      ..strokeCap = StrokeCap.round;

    final redPaint = Paint()
      ..color = const Color(0xFFEA4335)
      ..strokeWidth = 46 * s
      ..strokeCap = StrokeCap.round;

    final greenPaint = Paint()
      ..color = const Color(0xFF34A853)
      ..strokeWidth = 46 * s
      ..strokeCap = StrokeCap.round;

    final yellowPaint = Paint()..color = const Color(0xFFFBBC05);

    canvas.drawLine(
      Offset(176 * s, 120 * s),
      Offset(176 * s, 392 * s),
      bluePaint,
    );
    canvas.drawLine(
      Offset(176 * s, 120 * s),
      Offset(330 * s, 180 * s),
      redPaint,
    );
    canvas.drawLine(
      Offset(330 * s, 180 * s),
      Offset(176 * s, 256 * s),
      greenPaint,
    );
    canvas.drawCircle(
      Offset(330 * s, 180 * s),
      34 * s,
      yellowPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
