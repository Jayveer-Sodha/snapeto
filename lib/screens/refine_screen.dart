import 'dart:io';
import 'package:flutter/material.dart';
import '../main.dart';
import '../models/meal.dart';
import '../services/gemma_service.dart';

class RefineScreen extends StatefulWidget {
  final String photoPath;
  final FoodRecognitionResult recognition;
  const RefineScreen({
    super.key,
    required this.photoPath,
    required this.recognition,
  });
  @override
  State<RefineScreen> createState() => _RefineScreenState();
}

class _ItemEdits {
  PortionSize portion;
  Preparation preparation;
  OilLevel oilLevel;
  bool hasGhee;
  String dishKey;
  String displayName;
  int grams;

  _ItemEdits({
    required this.portion,
    required this.preparation,
    required this.oilLevel,
    required this.hasGhee,
    required this.dishKey,
    required this.displayName,
    required this.grams,
  });
}

class _RefineScreenState extends State<RefineScreen> {
  late final List<_ItemEdits> _edits;

  @override
  void initState() {
    super.initState();
    _edits = widget.recognition.dishes.map((d) {
      return _ItemEdits(
        portion: _parsePortion(d.portion),
        preparation:
            d.looksRestaurantStyle ? Preparation.restaurant : Preparation.home,
        oilLevel: d.looksOily ? OilLevel.oily : OilLevel.normal,
        hasGhee: d.hasVisibleGhee,
        dishKey: d.key,
        displayName: d.displayName,
        grams: d.gramsEstimate,
      );
    }).toList();
  }

  PortionSize _parsePortion(String p) {
    switch (p) {
      case 'small':
        return PortionSize.small;
      case 'large':
        return PortionSize.large;
      case 'extra_large':
        return PortionSize.extraLarge;
      default:
        return PortionSize.medium;
    }
  }

  Future<void> _save() async {
    final items = <MealItem>[];
    for (final e in _edits) {
      final dish = services.macros.lookup(e.dishKey);
      if (dish == null) continue;
      final macros = services.macros.compute(
        dishKey: e.dishKey,
        portion: e.portion,
        preparation: e.preparation,
        oilLevel: e.oilLevel,
        hasGhee: e.hasGhee,
      );
      items.add(MealItem(
        dishKey: e.dishKey,
        displayName: e.displayName,
        portion: e.portion,
        gramsEstimate: e.grams,
        preparation: e.preparation,
        oilLevel: e.oilLevel,
        hasGhee: e.hasGhee,
        macros: macros,
      ));
    }
    await services.db.insertMeal(Meal(
      takenAt: DateTime.now(),
      photoPath: widget.photoPath,
      items: items,
      sceneNotes: widget.recognition.sceneNotes,
    ));
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Refine'), leading: const BackButton()),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: Image.file(File(widget.photoPath), fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 20),
          if (_edits.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Model could not parse a dish from this photo. Try again with better lighting, or tap save to log a photo-only entry.',
                style: t.bodyMedium,
              ),
            )
          else
            ..._edits.map((e) {
              final dish = services.macros.lookup(e.dishKey);
              final preview = dish == null
                  ? null
                  : services.macros.compute(
                      dishKey: e.dishKey,
                      portion: e.portion,
                      preparation: e.preparation,
                      oilLevel: e.oilLevel,
                      hasGhee: e.hasGhee,
                    );
              return Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.displayName,
                        style: t.titleLarge?.copyWith(fontSize: 20)),
                    if (dish == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Not in our macros table — will be skipped on save.',
                          style: t.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.error),
                        ),
                      )
                    else
                      Text(
                        dish.serving,
                        style: t.bodyMedium,
                      ),
                    const SizedBox(height: 16),
                    _SegRow<PortionSize>(
                      label: 'Portion',
                      value: e.portion,
                      options: const [
                        (PortionSize.small, 'Small'),
                        (PortionSize.medium, 'Medium'),
                        (PortionSize.large, 'Large'),
                        (PortionSize.extraLarge, 'XL'),
                      ],
                      onChanged: (v) => setState(() => e.portion = v),
                    ),
                    const SizedBox(height: 8),
                    _SegRow<Preparation>(
                      label: 'Made at',
                      value: e.preparation,
                      options: const [
                        (Preparation.home, 'Home'),
                        (Preparation.restaurant, 'Restaurant'),
                      ],
                      onChanged: (v) => setState(() => e.preparation = v),
                    ),
                    const SizedBox(height: 8),
                    _SegRow<OilLevel>(
                      label: 'Oil',
                      value: e.oilLevel,
                      options: const [
                        (OilLevel.light, 'Light'),
                        (OilLevel.normal, 'Normal'),
                        (OilLevel.oily, 'Oily'),
                      ],
                      onChanged: (v) => setState(() => e.oilLevel = v),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      title: const Text('Ghee on top'),
                      value: e.hasGhee,
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => setState(() => e.hasGhee = v),
                    ),
                    if (preview != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${preview.kcal.toStringAsFixed(0)} kcal · '
                          'P ${preview.protein.toStringAsFixed(0)}g · '
                          'C ${preview.carbs.toStringAsFixed(0)}g · '
                          'F ${preview.fat.toStringAsFixed(0)}g',
                          style: t.bodyLarge,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: FilledButton(
            onPressed: _save,
            child: const Text('Save to log'),
          ),
        ),
      ),
    );
  }
}

class _SegRow<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  const _SegRow({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 80,
          child: Text(label,
              style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
        ),
        Expanded(
          child: Wrap(
            spacing: 6,
            children: options.map((o) {
              final selected = o.$1 == value;
              return GestureDetector(
                onTap: () => onChanged(o.$1),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected
                        ? cs.onSurface
                        : cs.onSurface.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    o.$2,
                    style: TextStyle(
                      color: selected ? cs.surface : cs.onSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
