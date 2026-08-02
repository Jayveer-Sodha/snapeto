import 'package:flutter/material.dart';
import '../models/macros.dart';
import '../theme/app_theme.dart';

/// Tonal, distinguished macro tile. Each macro gets its own subtle accent
/// so the row reads as 3 distinct nutrients, not 3 identical chips.
class MacroTile extends StatelessWidget {
  final String label;
  final double value;
  final double? target;
  final String unit;
  final Color accent;

  const MacroTile({
    super.key,
    required this.label,
    required this.value,
    this.target,
    this.unit = 'g',
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final pct = (target != null && target! > 0)
        ? (value / target!).clamp(0, 1.5)
        : null;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(label.toUpperCase(),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10,
                    letterSpacing: 1.4,
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w700,
                  )),
            ],
          ),
          const SizedBox(height: 8),
          RichText(
            text: TextSpan(
              style: t.headlineMedium?.copyWith(
                fontSize: 22,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              children: [
                TextSpan(text: value.toStringAsFixed(0)),
                TextSpan(
                  text: target != null
                      ? ' / ${target!.toStringAsFixed(0)} $unit'
                      : ' $unit',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.muted,
                  ),
                ),
              ],
            ),
          ),
          if (pct != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: pct.toDouble(),
                minHeight: 5,
                backgroundColor: accent.withValues(alpha: 0.12),
                valueColor: AlwaysStoppedAnimation(accent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class MacroRow extends StatelessWidget {
  final Macros macros;
  final ({double protein, double carbs, double fat})? targets;
  const MacroRow({super.key, required this.macros, this.targets});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: MacroTile(
            label: 'Protein',
            value: macros.protein,
            target: targets?.protein,
            accent: AppTheme.greenDeep,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: MacroTile(
            label: 'Carbs',
            value: macros.carbs,
            target: targets?.carbs,
            accent: AppTheme.green,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: MacroTile(
            label: 'Fat',
            value: macros.fat,
            target: targets?.fat,
            accent: const Color(0xFFE29B19),
          ),
        ),
      ],
    );
  }
}
