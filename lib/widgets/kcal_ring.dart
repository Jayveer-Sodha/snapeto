import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class KcalRing extends StatelessWidget {
  final double consumed;
  final double? target;
  final double size;
  const KcalRing({
    super.key,
    required this.consumed,
    this.target,
    this.size = 124,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (target != null && target! > 0)
        ? (consumed / target!).clamp(0, 1.0).toDouble()
        : 0.0;
    final pctLabel = (target != null && target! > 0)
        ? '${(consumed / target! * 100).round()}%'
        : '';
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _RingPainter(progress: pct),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: size * 0.12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: size * 0.22,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.ink,
                      letterSpacing: -0.8,
                      height: 1,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    children: [
                      TextSpan(text: consumed.toStringAsFixed(0)),
                      if (target != null)
                        TextSpan(
                          text: '/${target!.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontSize: size * 0.11,
                            color: AppTheme.muted,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  target != null ? 'Kcal · $pctLabel' : 'Kcal',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: size * 0.075,
                    letterSpacing: 1.2,
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  _RingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final stroke = size.width * 0.075;
    final innerR = r - stroke / 2;

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = AppTheme.surface2;
    canvas.drawCircle(c, innerR, track);

    if (progress > 0) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: math.pi * 2 - math.pi / 2,
          colors: const [AppTheme.green, AppTheme.greenAccent],
        ).createShader(Rect.fromCircle(center: c, radius: innerR));
      final sweep = progress.clamp(0, 1.0) * math.pi * 2;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: innerR),
        -math.pi / 2,
        sweep,
        false,
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress;
}
