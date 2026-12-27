import 'package:flutter/material.dart';

class InfinityLogo extends StatelessWidget {
  const InfinityLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Infinity TV',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CustomPaint(size: Size(40, 24), painter: _InfinityPainter()),
            const SizedBox(width: 8),
            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [Color(0xFF71F6FF), Color(0xFFB36CFF)],
              ).createShader(bounds),
              child: const Text(
                'INFINITY TV',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                  shadows: [Shadow(color: Color(0xAA7D4DFF), blurRadius: 10)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  class _InfinityPainter extends CustomPainter {
    const _InfinityPainter();

    @override
    void paint(Canvas canvas, Size size) {
      final path = Path()
        ..moveTo(size.width / 2, size.height / 2)
        ..cubicTo(4, -8, -2, size.height, 9, size.height - 2)
        ..cubicTo(16, size.height - 2, 24, 2, 31, 2)
        ..cubicTo(size.width + 2, 2, size.width - 4, size.height + 8,
            size.width / 2, size.height / 2);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(
          colors: [Color(0xFF57F2FF), Color(0xFFB36CFF)],
        ).createShader(Offset.zero & size);
      canvas.drawPath(path, paint..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      canvas.drawPath(path, paint..maskFilter = null);
    }

    @override
    bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
  }
}
