import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class Sparkline extends StatelessWidget {
  final List<double> values;
  final int? activeIndex;
  final double width;
  final double height;
  const Sparkline({
    super.key,
    required this.values,
    this.activeIndex,
    this.width = 78,
    this.height = 28,
  });

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return SizedBox(width: width, height: height);
    final maxV =
        values.fold<double>(0, (a, b) => b > a ? b : a).clamp(1, double.infinity);
    return SizedBox(
      width: width,
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(
              child: Container(
                height: ((values[i] / maxV) * height).clamp(2.0, height),
                decoration: BoxDecoration(
                  color: i == activeIndex
                      ? AppTheme.green
                      : AppTheme.green.withValues(alpha: 0.45),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(2),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
