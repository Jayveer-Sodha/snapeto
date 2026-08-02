import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/meal.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import 'photo_viewer_screen.dart';
import 'refine_screen.dart';

class MealDetailScreen extends StatefulWidget {
  final int mealId;
  const MealDetailScreen({super.key, required this.mealId});
  @override
  State<MealDetailScreen> createState() => _MealDetailScreenState();
}

class _MealDetailScreenState extends State<MealDetailScreen> {
  Meal? _meal;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final m = await services.db.mealById(widget.mealId);
    if (!mounted) return;
    setState(() {
      _meal = m;
      _loading = false;
    });
  }

  Future<void> _delete() async {
    final confirm = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Delete this meal?',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontSize: 18)),
              const SizedBox(height: 8),
              Text(
                'Removes the photo and macros from your log. Cannot be undone.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 22),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Delete'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirm != true) return;
    final id = _meal?.id;
    if (id != null) {
      await services.db.deleteMeal(id);
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _edit() async {
    final m = _meal;
    if (m == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RefineScreen(existingMeal: m)),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }
    final meal = _meal;
    if (meal == null) {
      return Scaffold(
        appBar: AppBar(leading: const BackButton()),
        body: const Center(child: Text('Meal not found.')),
      );
    }
    final t = Theme.of(context).textTheme;
    final totals = meal.totals;
    final names = meal.items.map((i) => i.displayName).join(' · ');
    final date = DateFormat('EEE, d MMM · h:mm a').format(meal.takenAt);

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            backgroundColor: Theme.of(context).colorScheme.surface,
            elevation: 0,
            scrolledUnderElevation: 0,
            pinned: true,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.85),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.black),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            expandedHeight: meal.photoPath != null ? 280 : 0,
            flexibleSpace: meal.photoPath != null
                ? FlexibleSpaceBar(
                    background: GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PhotoViewerScreen(
                            paths: meal.photoPaths,
                            takenAt: meal.takenAt,
                          ),
                        ),
                      ),
                      child: Image.file(File(meal.photoPath!),
                          fit: BoxFit.cover),
                    ),
                  )
                : null,
          ),
          SliverToBoxAdapter(
            child: PageContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  Text(date.toUpperCase(),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                        color: t.bodyMedium?.color,
                      )),
                  const SizedBox(height: 6),
                  Text(
                    names.isEmpty ? 'Meal' : names,
                    style: t.displayMedium?.copyWith(fontSize: 26),
                  ),
                  if (meal.sceneNotes != null &&
                      meal.sceneNotes!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(meal.sceneNotes!, style: t.bodyMedium),
                  ],
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      children: [
                        _Stat(label: 'Cal', value: totals.kcal.toStringAsFixed(0)),
                        _Stat(label: 'Prot', value: '${totals.protein.toStringAsFixed(0)}g'),
                        _Stat(label: 'Carbs', value: '${totals.carbs.toStringAsFixed(0)}g'),
                        _Stat(label: 'Fat', value: '${totals.fat.toStringAsFixed(0)}g'),
                      ],
                    ),
                  ),
                  const Divider(),
                  const SizedBox(height: 14),
                  Text('Dishes', style: t.titleLarge?.copyWith(fontSize: 15)),
                  const SizedBox(height: 10),
                  for (final item in meal.items) _DishLine(item: item),
                  const SizedBox(height: 24),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _edit,
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.danger,
                          side: BorderSide(
                              color: AppTheme.danger.withValues(alpha: 0.4)),
                        ),
                        onPressed: _delete,
                        icon: const Icon(Icons.delete_outline_rounded, size: 16),
                        label: const Text('Delete'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat({required this.label, required this.value});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 10,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700,
                color: t.bodyMedium?.color,
              )),
          const SizedBox(height: 4),
          Text(value,
              style: t.headlineMedium?.copyWith(
                fontSize: 19,
                fontFeatures: const [FontFeature.tabularFigures()],
              )),
        ],
      ),
    );
  }
}

class _DishLine extends StatelessWidget {
  final MealItem item;
  const _DishLine({required this.item});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.displayName, style: t.bodyLarge),
                const SizedBox(height: 2),
                Text(
                  '${item.portion.name} · ${item.preparation.name}'
                  '${item.oilLevel != OilLevel.normal ? " · ${item.oilLevel.name}" : ""}'
                  '${item.hasGhee ? " · ghee" : ""}',
                  style: t.bodyMedium?.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          Text('${item.macros.kcal.toStringAsFixed(0)} kcal',
              style: t.titleMedium?.copyWith(
                fontSize: 14,
                fontFeatures: const [FontFeature.tabularFigures()],
              )),
        ],
      ),
    );
  }
}
