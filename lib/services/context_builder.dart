import 'package:intl/intl.dart';
import '../models/macros.dart';
import '../models/profile.dart';
import 'db_service.dart';

/// Builds the structured context block we inject into Gemma's prompt.
///
/// Goal: give the model enough about the user + their day so its recognition
/// and chat answers are personalised, without blowing the ~2K-token budget.
///
/// Budget split (rough):
///   - profile (region/diet/cuisine/goal):      ~120 tokens
///   - today (totals + meals):                  ~250 tokens
///   - last 7 days (just totals):               ~150 tokens
///   - meal-context (time-of-day, last 5 dishes): ~80 tokens
///   - total:                                   ~600 tokens
class ContextBuilder {
  final DbService db;
  ContextBuilder(this.db);

  /// Context for **food recognition** — short, biases dish guesses.
  Future<String> forRecognition(Profile? profile) async {
    final now = DateTime.now();
    final mealSlot = _mealSlot(now);
    final recentMeals = await db.mealsForDay(now);
    final recentDishes = recentMeals
        .expand((m) => m.items)
        .map((i) => i.displayName)
        .toSet()
        .take(8)
        .toList();

    final lines = <String>[];
    lines.add('Context — this user, this moment:');
    if (profile != null) {
      lines.add('  region: ${profile.region.label}');
      lines.add('  diet: ${profile.diet.promptHint}');
      if (profile.cuisine != Cuisine.any) {
        lines.add('  native cuisine: ${profile.cuisine.label}');
      }
    }
    lines.add('  meal time: $mealSlot (${DateFormat('h:mm a').format(now)})');
    if (recentDishes.isNotEmpty) {
      lines.add('  already eaten today: ${recentDishes.join(", ")}');
    }
    return lines.join('\n');
  }

  /// Context for **chat** — full picture: profile, today, last 14 days
  /// detailed, 30-day aggregate, top dishes, and patterns. Stays within
  /// ~1.2K tokens for Gemma 4 E2B's 2K context budget.
  Future<String> forChat(Profile? profile) async {
    final now = DateTime.now();
    final today = await db.mealsForDay(now);
    final week = await db.dailyKcalForLastDays(7);
    final macroRows = await db.macroAggregateLastDays(30);
    final topDishes = await db.topDishes(days: 30, limit: 10);

    final todayTotals = today.fold<_Tot>(
      const _Tot(),
      (a, m) => a + _Tot.fromMacros(m.totals),
    );
    // Per-meal breakdown — name, type, time, total kcal + macros, and the
    // dish items inside. This is what the model needs to answer "which meal
    // type", "protein from cake", "what did I have for lunch", etc.
    today.sort((a, b) => a.takenAt.compareTo(b.takenAt));
    final todayMealLines = <String>[];
    for (final m in today) {
      final time = DateFormat('h:mm a').format(m.takenAt);
      final t = m.totals;
      final dishes = m.items
          .map((i) {
            final mac = i.macros;
            return '${i.displayName} (${i.portion.name}, ${i.preparation.name}, '
                '${mac.kcal.toStringAsFixed(0)} kcal · P ${mac.protein.toStringAsFixed(0)}g · '
                'C ${mac.carbs.toStringAsFixed(0)}g · F ${mac.fat.toStringAsFixed(0)}g)';
          })
          .join('; ');
      todayMealLines.add(
        '- ${m.mealType} at $time — ${t.kcal.toStringAsFixed(0)} kcal · '
        'P ${t.protein.toStringAsFixed(0)}g · '
        'C ${t.carbs.toStringAsFixed(0)}g · '
        'F ${t.fat.toStringAsFixed(0)}g | items: $dishes',
      );
    }

    final lines = <String>['# User context (real data — use it)', ''];

    if (profile != null) {
      lines.add('## Profile');
      if (profile.name != null && profile.name!.isNotEmpty) {
        lines.add('- Name: ${profile.name}');
      }
      lines.add('- Age: ${profile.age}, ${profile.sex.label}');
      lines.add(
          '- Weight: ${profile.weightKg.toStringAsFixed(0)} kg · Height: ${profile.heightCm.toStringAsFixed(0)} cm · BMI ${_bmi(profile)}');
      lines.add('- Region: ${profile.region.label}');
      lines.add('- Diet: ${profile.diet.promptHint}');
      if (profile.cuisine != Cuisine.any) {
        lines.add('- Native cuisine: ${profile.cuisine.label}');
      }
      lines.add(
          '- Activity: ${profile.activity.label} · Goal: ${profile.goal.label}');
      final targets = profile.dailyMacroTargets;
      lines.add(
          '- BMR: ${profile.bmr.toStringAsFixed(0)} kcal · TDEE target: ${profile.dailyKcalTarget.toStringAsFixed(0)} kcal');
      lines.add(
          '- Daily macros target: P ${targets.protein.toStringAsFixed(0)}g · '
          'C ${targets.carbs.toStringAsFixed(0)}g · '
          'F ${targets.fat.toStringAsFixed(0)}g');
      lines.add('');
    }

    lines.add('## Today (${DateFormat('EEE d MMM').format(now)})');
    lines.add(
        '- Totals: ${todayTotals.kcal.toStringAsFixed(0)} kcal · '
        'P ${todayTotals.protein.toStringAsFixed(0)}g · '
        'C ${todayTotals.carbs.toStringAsFixed(0)}g · '
        'F ${todayTotals.fat.toStringAsFixed(0)}g');
    if (todayMealLines.isEmpty) {
      lines.add('- No meals logged yet today');
    } else {
      lines.add('Meals (chronological, each with type, time, macros, items):');
      lines.addAll(todayMealLines);
    }
    lines.add('');

    if (macroRows.isNotEmpty) {
      var sumK = 0.0, sumP = 0.0, sumC = 0.0, sumF = 0.0;
      for (final r in macroRows) {
        sumK += (r['kcal'] as num?)?.toDouble() ?? 0;
        sumP += (r['protein'] as num?)?.toDouble() ?? 0;
        sumC += (r['carbs'] as num?)?.toDouble() ?? 0;
        sumF += (r['fat'] as num?)?.toDouble() ?? 0;
      }
      final n = macroRows.length;
      lines.add('## 30-day averages (over $n logged days)');
      lines.add(
          '- ${(sumK / n).toStringAsFixed(0)} kcal/day · '
          'P ${(sumP / n).toStringAsFixed(0)}g · '
          'C ${(sumC / n).toStringAsFixed(0)}g · '
          'F ${(sumF / n).toStringAsFixed(0)}g');
      lines.add('');
    } else {
      lines.add('## Last 30 days');
      lines.add('- No meals logged yet — be encouraging.');
      lines.add('');
    }

    if (topDishes.isNotEmpty) {
      lines.add('## Top 10 dishes (last 30 days, by frequency)');
      for (final d in topDishes) {
        lines.add('- ${d.displayName} · ${d.count} logs');
      }
      lines.add('');
    }

    if (week.values.any((v) => v > 0)) {
      lines.add('## Last 7 days kcal trend');
      final sorted = week.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key));
      for (final e in sorted) {
        final label = DateFormat('EEE').format(e.key);
        lines.add('- $label: ${e.value.toStringAsFixed(0)} kcal');
      }
      lines.add('');
    }

    lines.add(
        '---\nUse this real data when answering. Cite specific numbers and dish names. Stay under 6 sentences unless the user asks for depth.');

    return lines.join('\n');
  }

  String _bmi(Profile p) {
    final m = p.heightCm / 100;
    if (m <= 0) return '—';
    final bmi = p.weightKg / (m * m);
    return bmi.toStringAsFixed(1);
  }

  String _mealSlot(DateTime t) {
    final h = t.hour;
    if (h < 5) return 'late-night snack';
    if (h < 11) return 'breakfast';
    if (h < 15) return 'lunch';
    if (h < 18) return 'afternoon snack';
    if (h < 22) return 'dinner';
    return 'late-night snack';
  }
}

class _Tot {
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;
  const _Tot({this.kcal = 0, this.protein = 0, this.carbs = 0, this.fat = 0});

  factory _Tot.fromMacros(Macros m) => _Tot(
        kcal: m.kcal,
        protein: m.protein,
        carbs: m.carbs,
        fat: m.fat,
      );

  _Tot operator +(_Tot o) => _Tot(
        kcal: kcal + o.kcal,
        protein: protein + o.protein,
        carbs: carbs + o.carbs,
        fat: fat + o.fat,
      );
}
