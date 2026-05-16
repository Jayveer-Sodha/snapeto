import 'package:flutter/material.dart';
import '../models/macros.dart';

class MacroTile extends StatelessWidget {
  final String label;
  final double value;
  final double? target;
  final String unit;

  const MacroTile({
    super.key,
    required this.label,
    required this.value,
    this.target,
    this.unit = 'g',
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final pct = (target != null && target! > 0) ? (value / target!).clamp(0, 1.5) : null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: t.bodyMedium?.copyWith(
                fontSize: 11,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w600,
              )),
          const SizedBox(height: 8),
          RichText(
            text: TextSpan(
              style: t.displayMedium?.copyWith(fontSize: 28),
              children: [
                TextSpan(text: value.toStringAsFixed(0)),
                TextSpan(
                  text: ' $unit',
                  style: t.bodyMedium?.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          if (pct != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: pct.toDouble(),
                minHeight: 4,
                backgroundColor: cs.onSurface.withValues(alpha: 0.08),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'of ${target!.toStringAsFixed(0)} $unit',
              style: t.bodyMedium?.copyWith(fontSize: 11),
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
                target: targets?.protein)),
        const SizedBox(width: 8),
        Expanded(
            child: MacroTile(
                label: 'Carbs', value: macros.carbs, target: targets?.carbs)),
        const SizedBox(width: 8),
        Expanded(
            child: MacroTile(
                label: 'Fat', value: macros.fat, target: targets?.fat)),
      ],
    );
  }
}
