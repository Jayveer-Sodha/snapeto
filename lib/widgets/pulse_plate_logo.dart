import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// The Snapeto Pulse Plate logo — concentric rings + sparkle.
/// Rendered via CustomPainter so it scales perfectly at any size with no
/// external dependency.
class PulsePlateLogo extends StatelessWidget {
  final double size;
  final Color? color;
  final bool showSparkle;
  const PulsePlateLogo({
    super.key,
    this.size = 48,
    this.color,
    this.showSparkle = true,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PulsePlatePainter(
          color: color ?? AppTheme.green,
          showSparkle: showSparkle,
        ),
      ),
    );
  }
}

class _PulsePlatePainter extends CustomPainter {
  final Color color;
  final bool showSparkle;
  _PulsePlatePainter({required this.color, required this.showSparkle});

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final stroke = size.width * 0.06;

    final outerPaint = Paint()
      ..color = color.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(c, r * 0.86, outerPaint);

    final middlePaint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(c, r * 0.62, middlePaint);

    final innerPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(c, r * 0.34, innerPaint);

    if (showSparkle) {
      final sparklePaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      final sparkleCenter = Offset(size.width * 0.78, size.width * 0.22);
      final s = size.width * 0.085;
      final path = Path()
        ..moveTo(sparkleCenter.dx, sparkleCenter.dy - s)
        ..lineTo(sparkleCenter.dx + s * 0.3, sparkleCenter.dy - s * 0.3)
        ..lineTo(sparkleCenter.dx + s, sparkleCenter.dy)
        ..lineTo(sparkleCenter.dx + s * 0.3, sparkleCenter.dy + s * 0.3)
        ..lineTo(sparkleCenter.dx, sparkleCenter.dy + s)
        ..lineTo(sparkleCenter.dx - s * 0.3, sparkleCenter.dy + s * 0.3)
        ..lineTo(sparkleCenter.dx - s, sparkleCenter.dy)
        ..lineTo(sparkleCenter.dx - s * 0.3, sparkleCenter.dy - s * 0.3)
        ..close();
      canvas.drawPath(path, sparklePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PulsePlatePainter old) =>
      old.color != color || old.showSparkle != showSparkle;
}
