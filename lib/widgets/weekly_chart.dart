import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class WeeklyChart extends StatelessWidget {
  final Map<DateTime, double> data;
  final double? target;
  const WeeklyChart({super.key, required this.data, this.target});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final entries = data.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final maxVal = (data.values.fold<double>(0, (a, b) => b > a ? b : a))
        .clamp(target ?? 100, double.infinity);
    final maxY = maxVal * 1.15;

    return SizedBox(
      height: 180,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: maxY.toDouble(),
          borderData: FlBorderData(show: false),
          gridData: const FlGridData(show: false),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (val, meta) {
                  final idx = val.toInt();
                  if (idx < 0 || idx >= entries.length) {
                    return const SizedBox.shrink();
                  }
                  final label = DateFormat('EE').format(entries[idx].key);
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      label[0],
                      style: t.bodyMedium?.copyWith(fontSize: 11),
                    ),
                  );
                },
              ),
            ),
          ),
          extraLinesData: target != null
              ? ExtraLinesData(horizontalLines: [
                  HorizontalLine(
                    y: target!,
                    color: cs.onSurface.withValues(alpha: 0.2),
                    strokeWidth: 1,
                    dashArray: const [4, 4],
                  ),
                ])
              : const ExtraLinesData(),
          barGroups: [
            for (int i = 0; i < entries.length; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: entries[i].value,
                  width: 18,
                  color: cs.onSurface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}
