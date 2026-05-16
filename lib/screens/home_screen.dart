import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/macros.dart';
import '../models/meal.dart';
import '../models/profile.dart';
import '../widgets/macro_tile.dart';
import '../widgets/weekly_chart.dart';
import 'camera_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Meal> _meals = [];
  Map<DateTime, double> _weekKcal = const {};
  Profile? _profile;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final meals = await services.db.mealsForDay(DateTime.now());
    final week = await services.db.dailyKcalForLastDays(7);
    final profile = await services.profile.load();
    if (!mounted) return;
    setState(() {
      _meals = meals;
      _weekKcal = week;
      _profile = profile;
      _loading = false;
    });
  }

  Macros get _todayTotals =>
      _meals.fold(const Macros.zero(), (a, m) => a + m.totals);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final today = DateFormat('EEEE, d MMM').format(DateTime.now());
    final totals = _todayTotals;
    final dailyKcal = _profile?.dailyKcalTarget;
    final macroTargets = _profile?.dailyMacroTargets;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCamera,
        backgroundColor: cs.onSurface,
        foregroundColor: cs.surface,
        icon: const Icon(Icons.camera_alt_outlined),
        label: const Text('Snap'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(24, 64, 24, 96),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(today,
                              style: t.bodyMedium?.copyWith(fontSize: 13)),
                          const SizedBox(height: 4),
                          Text('Today', style: t.displayLarge),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.person_outline),
                        onPressed: _openProfile,
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  _KcalCard(
                    consumed: totals.kcal,
                    target: dailyKcal,
                  ),
                  const SizedBox(height: 16),
                  MacroRow(macros: totals, targets: macroTargets),
                  const SizedBox(height: 32),
                  Text('Last 7 days',
                      style: t.titleLarge?.copyWith(fontSize: 16)),
                  const SizedBox(height: 12),
                  WeeklyChart(data: _weekKcal, target: dailyKcal),
                  const SizedBox(height: 32),
                  Text('Meals today',
                      style: t.titleLarge?.copyWith(fontSize: 16)),
                  const SizedBox(height: 12),
                  if (_meals.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text('No meals yet. Snap your first one.',
                            style: t.bodyMedium),
                      ),
                    )
                  else
                    ..._meals.map((m) => _MealRow(meal: m, onDelete: () async {
                          if (m.id != null) {
                            await services.db.deleteMeal(m.id!);
                            await _load();
                          }
                        })),
                ],
              ),
      ),
    );
  }

  Future<void> _openCamera() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CameraScreen()),
    );
    await _load();
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
    await _load();
  }
}

class _KcalCard extends StatelessWidget {
  final double consumed;
  final double? target;
  const _KcalCard({required this.consumed, this.target});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final pct = (target != null && target! > 0)
        ? (consumed / target!).clamp(0, 1.5)
        : null;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cs.onSurface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('CALORIES',
              style: t.bodyMedium?.copyWith(
                color: cs.surface.withValues(alpha: 0.6),
                fontSize: 11,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w600,
              )),
          const SizedBox(height: 8),
          RichText(
            text: TextSpan(
              style: t.displayLarge?.copyWith(color: cs.surface),
              children: [
                TextSpan(text: consumed.toStringAsFixed(0)),
                if (target != null)
                  TextSpan(
                    text: ' / ${target!.toStringAsFixed(0)} kcal',
                    style: t.bodyMedium?.copyWith(
                        color: cs.surface.withValues(alpha: 0.6), fontSize: 14),
                  )
                else
                  TextSpan(
                    text: ' kcal',
                    style: t.bodyMedium?.copyWith(
                        color: cs.surface.withValues(alpha: 0.6), fontSize: 14),
                  ),
              ],
            ),
          ),
          if (pct != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: pct.toDouble(),
                minHeight: 6,
                backgroundColor: cs.surface.withValues(alpha: 0.12),
                valueColor: AlwaysStoppedAnimation(cs.surface),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MealRow extends StatelessWidget {
  final Meal meal;
  final VoidCallback onDelete;
  const _MealRow({required this.meal, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final time = DateFormat('h:mm a').format(meal.takenAt);
    final totals = meal.totals;
    final names = meal.items.map((e) => e.displayName).join(', ');
    return Dismissible(
      key: ValueKey(meal.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: Theme.of(context).colorScheme.error.withValues(alpha: 0.1),
        child: Icon(Icons.delete_outline,
            color: Theme.of(context).colorScheme.error),
      ),
      onDismissed: (_) => onDelete(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(names.isEmpty ? '—' : names,
                      style: t.bodyLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(time, style: t.bodyMedium?.copyWith(fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text('${totals.kcal.toStringAsFixed(0)} kcal',
                style: t.titleLarge?.copyWith(fontSize: 15)),
          ],
        ),
      ),
    );
  }
}
