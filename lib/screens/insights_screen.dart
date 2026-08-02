import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});
  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  bool _loading = true;
  double _avgKcal = 0;
  double _avgProtein = 0;
  double _avgCarbs = 0;
  double _avgFat = 0;
  List<({String dishKey, String displayName, int count})> _topDishes = [];
  String? _highestDay;
  double _highestDayKcal = 0;
  int _days = 0;

  @override
  void initState() {
    super.initState();
    _load();
    services.mealsRev.addListener(_load);
  }

  @override
  void dispose() {
    services.mealsRev.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final rows = await services.db.macroAggregateLastDays(30);
    final top = await services.db.topDishes(days: 30, limit: 5);
    if (rows.isEmpty) {
      setState(() {
        _loading = false;
        _topDishes = top;
        _days = 0;
      });
      return;
    }
    var sumK = 0.0, sumP = 0.0, sumC = 0.0, sumF = 0.0;
    String? topDay;
    var topDayK = 0.0;
    for (final r in rows) {
      final k = (r['kcal'] as num?)?.toDouble() ?? 0;
      sumK += k;
      sumP += (r['protein'] as num?)?.toDouble() ?? 0;
      sumC += (r['carbs'] as num?)?.toDouble() ?? 0;
      sumF += (r['fat'] as num?)?.toDouble() ?? 0;
      if (k > topDayK) {
        topDayK = k;
        topDay = r['day'] as String?;
      }
    }
    if (!mounted) return;
    setState(() {
      _days = rows.length;
      _avgKcal = sumK / rows.length;
      _avgProtein = sumP / rows.length;
      _avgCarbs = sumC / rows.length;
      _avgFat = sumF / rows.length;
      _topDishes = top;
      _highestDay = topDay;
      _highestDayKcal = topDayK;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: PageContainer(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(0, 12, 0, 40),
                  children: [
                    Text('Insights',
                        style: t.displayLarge?.copyWith(fontSize: 38)),
                    const SizedBox(height: 4),
                    Text('Last 30 days · $_days logged',
                        style: t.bodyMedium),
                    const SizedBox(height: 20),
                    if (_days == 0)
                      _Empty(
                        message:
                            'Log a few meals — patterns and macro splits will appear here.',
                      )
                    else ...[
                      _MacroDonut(
                        kcal: _avgKcal,
                        protein: _avgProtein,
                        carbs: _avgCarbs,
                        fat: _avgFat,
                      ),
                      const SizedBox(height: 28),
                      Text('Patterns we noticed',
                          style: t.titleLarge?.copyWith(fontSize: 15)),
                      const SizedBox(height: 10),
                      if (_highestDay != null)
                        _StatRow(
                          label: 'Highest-calorie day',
                          sub: _highestDay!,
                          value:
                              '${_highestDayKcal.toStringAsFixed(0)} kcal',
                          sentiment: _Sentiment.neutral,
                        ),
                      _StatRow(
                        label: 'Avg protein / day',
                        sub: 'Aim for ~120 g if you train',
                        value: '${_avgProtein.toStringAsFixed(0)} g',
                        sentiment: _avgProtein >= 80
                            ? _Sentiment.good
                            : _Sentiment.warn,
                      ),
                      _StatRow(
                        label: 'Avg fat / day',
                        sub: 'Includes hidden ghee + cooking oil',
                        value: '${_avgFat.toStringAsFixed(0)} g',
                        sentiment: _avgFat <= 70
                            ? _Sentiment.good
                            : _Sentiment.warn,
                      ),
                      const SizedBox(height: 22),
                      Text('Top dishes', style: t.titleLarge?.copyWith(fontSize: 15)),
                      const SizedBox(height: 10),
                      for (final d in _topDishes)
                        _DishCount(name: d.displayName, count: d.count),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

class _MacroDonut extends StatelessWidget {
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;
  const _MacroDonut(
      {required this.kcal,
      required this.protein,
      required this.carbs,
      required this.fat});

  @override
  Widget build(BuildContext context) {
    final total = (protein * 4) + (carbs * 4) + (fat * 9);
    final p = total > 0 ? (protein * 4) / total : 0.0;
    final c = total > 0 ? (carbs * 4) / total : 0.0;
    final f = total > 0 ? (fat * 9) / total : 0.0;
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.rCard),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 160,
            height: 160,
            child: CustomPaint(
              painter: _DonutPainter(protein: p, carbs: c, fat: f),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      kcal.toStringAsFixed(0),
                      style: t.displayMedium?.copyWith(
                        fontSize: 26,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      'AVG KCAL / DAY',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 9,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _Legend(
                  color: AppTheme.green,
                  label: 'Carbs ${(c * 100).toStringAsFixed(0)}%'),
              const SizedBox(width: 14),
              _Legend(
                  color: AppTheme.greenAccent,
                  label: 'Protein ${(p * 100).toStringAsFixed(0)}%'),
              const SizedBox(width: 14),
              _Legend(
                  color: const Color(0xFFCFD5D0),
                  label: 'Fat ${(f * 100).toStringAsFixed(0)}%'),
            ],
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final double protein;
  final double carbs;
  final double fat;
  _DonutPainter({required this.protein, required this.carbs, required this.fat});

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final stroke = 18.0;
    final rect = Rect.fromCircle(center: c, radius: r - stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    var start = -math.pi / 2;
    void seg(double pct, Color color) {
      if (pct <= 0) return;
      paint.color = color;
      final sweep = pct * 2 * math.pi;
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }

    seg(carbs, AppTheme.green);
    seg(protein, AppTheme.greenAccent);
    seg(fat, const Color(0xFFCFD5D0));
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.carbs != carbs || old.protein != protein || old.fat != fat;
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend({required this.color, required this.label});
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 6),
        Text(label,
            style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppTheme.muted)),
      ],
    );
  }
}

enum _Sentiment { good, neutral, warn }

class _StatRow extends StatelessWidget {
  final String label;
  final String sub;
  final String value;
  final _Sentiment sentiment;
  const _StatRow({
    required this.label,
    required this.sub,
    required this.value,
    this.sentiment = _Sentiment.neutral,
  });
  @override
  Widget build(BuildContext context) {
    final ({Color bg, Color valueColor, IconData icon}) palette;
    switch (sentiment) {
      case _Sentiment.good:
        palette = (
          bg: AppTheme.greenSoft,
          valueColor: AppTheme.greenDeep,
          icon: Icons.check_circle_outline_rounded,
        );
        break;
      case _Sentiment.warn:
        palette = (
          bg: const Color(0xFFFDF3E0),
          valueColor: const Color(0xFFB37410),
          icon: Icons.warning_amber_rounded,
        );
        break;
      case _Sentiment.neutral:
        palette = (
          bg: AppTheme.surface2,
          valueColor: AppTheme.ink,
          icon: Icons.insights_rounded,
        );
        break;
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(palette.icon,
                size: 16, color: palette.valueColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.ink)),
                const SizedBox(height: 2),
                Text(sub,
                    style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        color: AppTheme.muted)),
              ],
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: palette.valueColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _DishCount extends StatelessWidget {
  final String name;
  final int count;
  const _DishCount({required this.name, required this.count});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 18, 12),
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: AppTheme.surface2,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppTheme.greenSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Center(child: Text('🍽️', style: TextStyle(fontSize: 16))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(name,
                style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w500)),
          ),
          Text('$count logs',
              style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.muted)),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String message;
  const _Empty({required this.message});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppTheme.greenSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.insights_rounded,
                color: AppTheme.greenDeep, size: 30),
          ),
          const SizedBox(height: 14),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: AppTheme.muted,
                height: 1.5,
              )),
        ],
      ),
    );
  }
}
