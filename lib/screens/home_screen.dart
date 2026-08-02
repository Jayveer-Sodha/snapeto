import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/macros.dart';
import '../models/meal.dart';
import '../models/profile.dart';
import '../services/recognition_queue.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/kcal_ring.dart';
import '../widgets/sparkline.dart';
import 'camera_screen.dart';
import 'meal_detail_screen.dart';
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
  int _streak = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    services.mealsRev.addListener(_load);
    services.queue.pending.addListener(_onQueueChanged);
  }

  @override
  void dispose() {
    services.mealsRev.removeListener(_load);
    services.queue.pending.removeListener(_onQueueChanged);
    super.dispose();
  }

  void _onQueueChanged() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _load() async {
    final meals = await services.db.mealsForDay(DateTime.now());
    final week = await services.db.dailyKcalForLastDays(7);
    final profile = await services.profile.load();
    final streak = await _computeStreak();
    if (!mounted) return;
    setState(() {
      _meals = meals;
      _weekKcal = week;
      _profile = profile;
      _streak = streak;
      _loading = false;
    });
  }

  Future<int> _computeStreak() async {
    var d = DateTime.now();
    d = DateTime(d.year, d.month, d.day);
    var count = 0;
    for (var i = 0; i < 60; i++) {
      final meals = await services.db.mealsForDay(d);
      if (meals.isEmpty) {
        if (i == 0) {
          d = d.subtract(const Duration(days: 1));
          continue;
        }
        break;
      }
      count++;
      d = d.subtract(const Duration(days: 1));
    }
    return count;
  }

  Macros get _todayTotals =>
      _meals.fold(const Macros.zero(), (a, m) => a + m.totals);

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final totals = _todayTotals;
    final dailyKcal = _profile?.dailyKcalTarget;
    final macroTargets = _profile?.dailyMacroTargets;
    final today = DateTime.now();
    final firstName =
        (_profile?.name?.split(' ').first ?? '').trim();
    final greetingName = firstName.isEmpty ? 'there' : firstName;
    final weekValues = _weekValues();
    final weekAvg = _weekAverage(weekValues);
    final weekDelta = _weekDeltaPct(weekValues);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: PageContainer(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
              children: [
                _Greeting(
                  date: DateFormat('EEE · d MMM').format(today),
                  name: greetingName,
                  onAvatar: _openProfile,
                ),
                const SizedBox(height: 20),
                _ChipRow(
                  streak: _streak,
                  onChat: _openChat,
                ),
                const SizedBox(height: 14),
                _TodayCard(
                  consumed: totals.kcal,
                  target: dailyKcal,
                  macros: totals,
                  macroTargets: macroTargets,
                ),
                const SizedBox(height: 14),
                _TrendStrip(
                  values: weekValues,
                  avg: weekAvg,
                  deltaPct: weekDelta,
                ),
                const SizedBox(height: 28),
                _SectionHeader(
                  title: 'Meals today',
                  side:
                      '${_meals.length} ${_meals.length == 1 ? "meal" : "meals"} · ${totals.kcal.toStringAsFixed(0)} kcal',
                ),
                const SizedBox(height: 8),
                ..._buildMealSlots(),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<double> _weekValues() {
    final entries = _weekKcal.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return entries.map((e) => e.value).toList();
  }

  double _weekAverage(List<double> values) {
    if (values.isEmpty) return 0;
    final nonZero = values.where((v) => v > 0);
    if (nonZero.isEmpty) return 0;
    return nonZero.reduce((a, b) => a + b) / nonZero.length;
  }

  double? _weekDeltaPct(List<double> values) {
    if (values.length < 2) return null;
    final today = values.last;
    final yesterday = values[values.length - 2];
    if (yesterday <= 0) return null;
    return ((today - yesterday) / yesterday) * 100;
  }

  List<Widget> _buildMealSlots() {
    // Group by user-assigned meal type (the new mealType field on Meal). Keep
    // the four built-ins first in canonical order; any custom labels the user
    // typed (e.g. "Pre-workout") appear at the bottom in first-seen order.
    final builtIns = kMealTypeLabels.values.toList();
    final grouped = <String, List<Meal>>{
      for (final label in builtIns) label: <Meal>[],
    };
    for (final m in _meals) {
      grouped.putIfAbsent(m.mealType, () => <Meal>[]).add(m);
    }
    // Group pending meals by their assigned mealType too.
    final pendingByType = <String, List<PendingMeal>>{};
    for (final p in services.queue.pending.value) {
      pendingByType.putIfAbsent(p.hints.mealType, () => <PendingMeal>[]).add(p);
    }
    // Sort within each section: newest at top of the section.
    for (final list in grouped.values) {
      list.sort((a, b) => b.takenAt.compareTo(a.takenAt));
    }
    final allKeys = <String>{
      ...builtIns,
      ...grouped.keys,
      ...pendingByType.keys,
    };
    final ordered = <String>[
      ...builtIns,
      ...allKeys.where((k) => !builtIns.contains(k)),
    ];
    final widgets = <Widget>[];
    for (final label in ordered) {
      widgets.add(_MealSlotBlock(
        label: label,
        timeHint: _hintForLabel(label),
        emptyCta: _emptyCtaForLabel(label),
        meals: grouped[label] ?? const [],
        pending: pendingByType[label] ?? const [],
        onTap: _openMealDetail,
        // Pre-seed the dropdown to THIS section's meal type.
        onAddManual: () => _openCamera(initialMealType: label),
        onDelete: _confirmDelete,
        onDiscardPending: (p) => services.queue.discard(p.tempId),
      ));
      widgets.add(const SizedBox(height: 10));
    }
    return widgets;
  }

  String _emptyCtaForLabel(String label) {
    switch (label) {
      case 'Breakfast':
        return 'Snap your breakfast';
      case 'Lunch':
        return 'Snap your lunch';
      case 'Snacks':
        return 'Log a snack';
      case 'Dinner':
        return 'Snap your dinner';
      default:
        return 'Add to $label';
    }
  }

  String _hintForLabel(String label) {
    switch (label) {
      case 'Breakfast':
        return 'Morning';
      case 'Lunch':
        return 'Afternoon';
      case 'Snacks':
        return 'Evening';
      case 'Dinner':
        return 'Night';
      default:
        return 'Custom';
    }
  }


  Future<void> _openCamera({String? initialMealType}) async {
    // The camera "tab" in root_shell is actually a route push, not an
    // IndexedStack child (index 2 is a blank SizedBox). Push directly and
    // pre-seed the meal type when the user tapped a section's `+` icon.
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CameraScreen(initialMealType: initialMealType),
      ),
    );
    if (mounted) _load();
  }

  Future<void> _confirmDelete(Meal meal) async {
    if (meal.id == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete this meal?'),
        content: Text(
          meal.items.isEmpty
              ? 'This will permanently remove the meal from your log.'
              : 'This will permanently remove "${meal.items.map((e) => e.displayName).join(', ')}" from your log.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await services.db.deleteMeal(meal.id!);
    await _load();
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
    await _load();
  }

  void _openChat() {
    // Switch the bottom nav directly to the Chat tab.
    services.navTab.value = 4;
  }

  Future<void> _openMealDetail(Meal meal) async {
    if (meal.id == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MealDetailScreen(mealId: meal.id!),
      ),
    );
    await _load();
  }
}


class _Greeting extends StatelessWidget {
  final String date;
  final String name;
  final VoidCallback onAvatar;
  const _Greeting({
    required this.date,
    required this.name,
    required this.onAvatar,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                date.toUpperCase(),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.muted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Hi, $name',
                style: t.displayMedium?.copyWith(
                  fontSize: 28,
                  letterSpacing: -0.6,
                ),
              ),
            ],
          ),
        ),
        GestureDetector(
          onTap: onAvatar,
          child: Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [AppTheme.green, AppTheme.greenAccent],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(Icons.person_outline_rounded,
                color: Colors.white, size: 20),
          ),
        ),
      ],
    );
  }
}

class _ChipRow extends StatelessWidget {
  final int streak;
  final VoidCallback onChat;
  const _ChipRow({required this.streak, required this.onChat});

  @override
  Widget build(BuildContext context) {
    // Two equal-width chips. Same card style, same height, paired accents.
    return Row(
      children: [
        Expanded(
          child: _Chip(
            label: streak <= 0 ? 'Start your streak' : '$streak-day streak',
            sub: streak <= 0 ? 'Log a meal today' : 'Keep it going',
            icon: Icons.local_fire_department_rounded,
            accent: const Color(0xFFD08810),
            onTap: () {},
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Chip(
            label: 'Ask Dr. Snapeto',
            sub: 'Your AI nutritionist',
            icon: Icons.auto_awesome_rounded,
            accent: AppTheme.green,
            onTap: onChat,
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final String sub;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  const _Chip({
    required this.label,
    required this.sub,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            border: Border.all(color: AppTheme.line),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accent, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                        letterSpacing: -0.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10.5,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  final double consumed;
  final double? target;
  final Macros macros;
  final ({double protein, double carbs, double fat})? macroTargets;
  const _TodayCard({
    required this.consumed,
    required this.target,
    required this.macros,
    required this.macroTargets,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          KcalRing(consumed: consumed, target: target, size: 124),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "TODAY'S MACROS",
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 10),
                _MacroBar(
                  name: 'Protein',
                  value: macros.protein,
                  target: macroTargets?.protein,
                  color: AppTheme.greenDeep,
                ),
                const SizedBox(height: 8),
                _MacroBar(
                  name: 'Carbs',
                  value: macros.carbs,
                  target: macroTargets?.carbs,
                  color: AppTheme.green,
                ),
                const SizedBox(height: 8),
                _MacroBar(
                  name: 'Fat',
                  value: macros.fat,
                  target: macroTargets?.fat,
                  color: const Color(0xFFE29B19),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  final String name;
  final double value;
  final double? target;
  final Color color;
  const _MacroBar({
    required this.name,
    required this.value,
    required this.target,
    required this.color,
  });
  @override
  Widget build(BuildContext context) {
    final pct = (target != null && target! > 0)
        ? (value / target!).clamp(0, 1.5).toDouble()
        : 0.0;
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 48,
          child: Text(
            name,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.ink,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 4,
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 4,
                backgroundColor: AppTheme.surface2,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 60,
          child: Text(
            target != null
                ? '${value.toStringAsFixed(0)}/${target!.toStringAsFixed(0)}g'
                : '${value.toStringAsFixed(0)}g',
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink2,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _TrendStrip extends StatelessWidget {
  final List<double> values;
  final double avg;
  final double? deltaPct;
  const _TrendStrip({
    required this.values,
    required this.avg,
    required this.deltaPct,
  });
  @override
  Widget build(BuildContext context) {
    final hasData = avg > 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.line),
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
            child: const Icon(Icons.show_chart_rounded,
                size: 16, color: AppTheme.greenDeep),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasData
                      ? 'Last 7 days · avg ${avg.toStringAsFixed(0)} kcal'
                      : 'Last 7 days · not enough data',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  deltaPct != null && hasData
                      ? '${deltaPct! >= 0 ? "↑" : "↓"} ${deltaPct!.abs().toStringAsFixed(0)}% vs yesterday'
                      : 'Log a few meals to see trends',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    color: AppTheme.muted,
                  ),
                ),
              ],
            ),
          ),
          if (hasData) ...[
            const SizedBox(width: 10),
            Sparkline(
              values: values,
              activeIndex: values.length - 1,
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? side;
  const _SectionHeader({required this.title, this.side});
  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          title.toUpperCase(),
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
            color: AppTheme.muted,
          ),
        ),
        const Spacer(),
        if (side != null)
          Text(
            side!,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              color: AppTheme.muted,
            ),
          ),
      ],
    );
  }
}

class _MealSlotBlock extends StatelessWidget {
  final String label;
  final String timeHint;
  final String emptyCta;
  final List<Meal> meals;
  final List<PendingMeal> pending;
  final void Function(Meal) onTap;
  final VoidCallback onAddManual;
  final void Function(Meal) onDelete;
  final void Function(PendingMeal) onDiscardPending;
  const _MealSlotBlock({
    required this.label,
    required this.timeHint,
    required this.emptyCta,
    required this.meals,
    required this.pending,
    required this.onTap,
    required this.onAddManual,
    required this.onDelete,
    required this.onDiscardPending,
  });
  @override
  Widget build(BuildContext context) {
    final hasMeals = meals.isNotEmpty;
    final totalKcal = meals.fold<double>(0, (a, m) => a + m.totals.kcal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 4, 2, 6),
          child: Row(
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                  letterSpacing: -0.1,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                hasMeals ? timeHint : timeHint.toUpperCase(),
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  letterSpacing: hasMeals ? 0 : 1.2,
                  fontWeight: hasMeals ? FontWeight.w500 : FontWeight.w600,
                  color: AppTheme.muted,
                ),
              ),
              const Spacer(),
              if (hasMeals)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    '${totalKcal.toStringAsFixed(0)} kcal',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink2,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              _AddManualButton(onTap: onAddManual),
            ],
          ),
        ),
        ...pending.map(
          (p) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _PendingMealCard(
              pending: p,
              onDiscard: () => onDiscardPending(p),
            ),
          ),
        ),
        if (hasMeals)
          ...meals.map(
            (m) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _MealCard(
                meal: m,
                onTap: () => onTap(m),
                onDelete: () => onDelete(m),
              ),
            ),
          )
        else if (pending.isEmpty)
          _EmptySlotCard(label: emptyCta, onTap: onAddManual),
      ],
    );
  }
}

class _PendingMealCard extends StatefulWidget {
  final PendingMeal pending;
  final VoidCallback onDiscard;
  const _PendingMealCard({required this.pending, required this.onDiscard});
  @override
  State<_PendingMealCard> createState() => _PendingMealCardState();
}

class _PendingMealCardState extends State<_PendingMealCard>
    with SingleTickerProviderStateMixin {
  late final Ticker _elapsedTicker;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _elapsedTicker = createTicker((_) {
      if (!mounted) return;
      final newElapsed = DateTime.now().difference(widget.pending.takenAt);
      // Rebuild at most once per second.
      if (newElapsed.inSeconds != _elapsed.inSeconds) {
        setState(() => _elapsed = newElapsed);
      }
    })..start();
  }

  @override
  void dispose() {
    _elapsedTicker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pending = widget.pending;
    final onDiscard = widget.onDiscard;
    final time = DateFormat('h:mm a').format(pending.takenAt);
    final isError = pending.status == PendingStatus.error;
    final elapsedLabel = _elapsed.inSeconds < 60
        ? '${_elapsed.inSeconds}s'
        : '${_elapsed.inMinutes}m ${_elapsed.inSeconds % 60}s';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError
            ? const Color(0xFFFDECEC)
            : AppTheme.greenSoft.withValues(alpha: 0.6),
        border: Border.all(
          color: isError ? AppTheme.danger : AppTheme.greenAccent,
          width: 1.2,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppTheme.greenSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Image.file(
              File(pending.photoPath),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.image_outlined, color: AppTheme.muted),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isError ? AppTheme.danger : AppTheme.green,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!isError) ...[
                            const _BreathingDots(),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            isError
                                ? 'Failed'
                                : 'AI checking · $elapsedLabel',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      time,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  isError
                      ? (pending.errorMessage ?? 'Something went wrong.')
                      : 'Identifying dishes & macros…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.muted,
                  ),
                ),
              ],
            ),
          ),
          if (isError)
            IconButton(
              icon: const Icon(Icons.close,
                  color: AppTheme.muted, size: 18),
              onPressed: onDiscard,
              tooltip: 'Discard',
            ),
        ],
      ),
    );
  }
}

class _AddManualButton extends StatelessWidget {
  final VoidCallback onTap;
  const _AddManualButton({required this.onTap});
  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 18,
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: AppTheme.surface2,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.add_rounded, size: 16, color: AppTheme.ink2),
      ),
    );
  }
}

class _MealCard extends StatelessWidget {
  final Meal meal;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  const _MealCard({
    required this.meal,
    required this.onTap,
    required this.onDelete,
  });
  @override
  Widget build(BuildContext context) {
    final names = meal.items.map((e) => e.displayName).join(', ');
    final dishCount = meal.items.length;
    final time = DateFormat('h:mm a').format(meal.takenAt);
    final hasPhoto = meal.photoPath != null;
    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: AppTheme.line),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.greenSoft,
                  borderRadius: BorderRadius.circular(12),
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
                        child:
                            Text('🍛', style: TextStyle(fontSize: 20))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      names.isEmpty ? 'Meal' : names,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$dishCount ${dishCount == 1 ? "dish" : "dishes"} · $time',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                meal.totals.kcal.toStringAsFixed(0),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_horiz,
                    color: AppTheme.muted, size: 18),
                tooltip: 'More',
                onSelected: (v) {
                  if (v == 'delete') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline,
                            color: AppTheme.danger, size: 18),
                        SizedBox(width: 10),
                        Text('Delete',
                            style: TextStyle(color: AppTheme.danger)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptySlotCard extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _EmptySlotCard({required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border.all(color: AppTheme.line, width: 1.4),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: AppTheme.muted,
        ),
      ),
    );
  }
}

/// 3 white dots that breathe in/out in sequence — replaces the indeterminate
/// CircularProgressIndicator on pending meal cards. We don't have a real
/// percentage from Gemma so we don't fake one — this signals "working" with
/// purpose, without pretending to know progress.
class _BreathingDots extends StatefulWidget {
  const _BreathingDots();
  @override
  State<_BreathingDots> createState() => _BreathingDotsState();
}

class _BreathingDotsState extends State<_BreathingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Opacity(
                opacity: _opacityFor(i),
                child: Container(
                  width: 4,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  double _opacityFor(int i) {
    // Each dot peaks 1/3 of a cycle apart.
    final offset = i / 3.0;
    final phase = (_ctrl.value - offset) % 1.0;
    return 0.35 + 0.65 * (0.5 + 0.5 * _waveSine(phase));
  }

  double _waveSine(double phase) {
    // Smooth in/out curve; phase is 0..1.
    final t = phase * 2 - 1;
    return 1 - t * t;
  }
}
