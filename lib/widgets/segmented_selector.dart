import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// A sliding-pill segmented selector — like iOS Segmented Control but the
/// green selection pill animates between options instead of jumping.
class SegmentedSelector<T> extends StatelessWidget {
  final List<({T value, String label})> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool dense;
  final EdgeInsetsGeometry padding;

  const SegmentedSelector({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.dense = false,
    this.padding = const EdgeInsets.all(3),
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedIndex = options.indexWhere((o) => o.value == value);
    final track = isDark ? AppTheme.surface2Dark : AppTheme.bg;
    final border = isDark ? AppTheme.lineDark : AppTheme.line;
    final innerHeight = dense ? 32.0 : 38.0;

    return Container(
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(AppTheme.rPill),
        border: Border.all(color: border, width: 1),
      ),
      padding: padding,
      child: LayoutBuilder(builder: (context, c) {
        final width = c.maxWidth;
        final cellWidth = width / options.length;
        final pillX = (selectedIndex.clamp(0, options.length - 1)) * cellWidth;

        return SizedBox(
          height: innerHeight,
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                left: pillX,
                top: 0,
                bottom: 0,
                width: cellWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.green,
                    borderRadius: BorderRadius.circular(AppTheme.rPill),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.green.withValues(alpha: 0.25),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (final o in options)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onChanged(o.value),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 200),
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: dense ? 12 : 13,
                              fontWeight: o.value == value
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: o.value == value
                                  ? Colors.white
                                  : cs.onSurface,
                              letterSpacing: -0.1,
                            ),
                            child: Text(o.label),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      }),
    );
  }
}

/// A labeled row containing a [SegmentedSelector]. Used in refine/profile.
class SegmentedRow<T> extends StatelessWidget {
  final String label;
  final List<({T value, String label})> options;
  final T value;
  final ValueChanged<T> onChanged;

  const SegmentedRow({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodyMedium?.color;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
          ),
          Expanded(
            child: SegmentedSelector<T>(
              options: options,
              value: value,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
