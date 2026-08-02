import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/macros.dart';
import '../models/meal.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/macro_tile.dart';
import 'meal_detail_screen.dart';

class DayViewScreen extends StatefulWidget {
  final DateTime day;
  const DayViewScreen({super.key, required this.day});
  @override
  State<DayViewScreen> createState() => _DayViewScreenState();
}

class _DayViewScreenState extends State<DayViewScreen> {
  List<Meal> _meals = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final m = await services.db.mealsForDay(widget.day);
    if (!mounted) return;
    setState(() {
      _meals = m;
      _loading = false;
    });
  }

  Macros get _totals =>
      _meals.fold(const Macros.zero(), (a, m) => a + m.totals);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final eyebrow = DateFormat('EEE, d MMM y').format(widget.day);
    final title =
        DateUtils.isSameDay(widget.day, DateTime.now()) ? 'Today' : DateFormat('EEEE').format(widget.day);
    final totals = _totals;
    return Scaffold(
      appBar: AppBar(title: Text(title), leading: const BackButton()),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: PageContainer(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(0, 4, 0, 40),
                  children: [
                    Text(eyebrow.toUpperCase(),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.muted,
                        )),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: AppTheme.ink,
                        borderRadius: BorderRadius.circular(AppTheme.rCard),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('CALORIES',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: Colors.white.withValues(alpha: 0.5),
                                fontSize: 11,
                                letterSpacing: 1.6,
                                fontWeight: FontWeight.w700,
                              )),
                          const SizedBox(height: 8),
                          Text(
                            '${totals.kcal.toStringAsFixed(0)} kcal',
                            style: t.displayLarge?.copyWith(
                              color: Colors.white,
                              fontSize: 44,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    MacroRow(macros: totals),
                    const SizedBox(height: 24),
                    Text(
                      _meals.isEmpty ? 'No meals' : '${_meals.length} meals',
                      style: t.titleLarge?.copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 10),
                    if (_meals.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 30),
                        child: Text(
                          'Nothing logged this day.',
                          style: t.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      ..._meals.map((m) => _MealLine(meal: m, onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => MealDetailScreen(mealId: m.id!),
                              ),
                            );
                            await _load();
                          })),
                  ],
                ),
              ),
            ),
    );
  }
}

class _MealLine extends StatelessWidget {
  final Meal meal;
  final VoidCallback onTap;
  const _MealLine({required this.meal, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final time = DateFormat('h:mm a').format(meal.takenAt);
    final names = meal.items.map((e) => e.displayName).join(', ');
    final hasPhoto = meal.photoPath != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppTheme.greenSoft,
                borderRadius: BorderRadius.circular(14),
                image: hasPhoto
                    ? DecorationImage(
                        image: FileImage(File(meal.photoPath!)),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: hasPhoto
                  ? null
                  : const Center(
                      child: Text('🍛', style: TextStyle(fontSize: 22))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(names,
                      style: t.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(time,
                      style: t.bodyMedium?.copyWith(fontSize: 12)),
                ],
              ),
            ),
            Text('${meal.totals.kcal.toStringAsFixed(0)} kcal',
                style: t.titleMedium?.copyWith(
                  fontSize: 14,
                  fontFeatures: const [FontFeature.tabularFigures()],
                )),
          ],
        ),
      ),
    );
  }
}
