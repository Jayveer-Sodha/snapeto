import 'dart:io';
import 'package:flutter/material.dart';
import '../main.dart';
import '../models/meal.dart';
import '../services/gemma_service.dart';
import '../theme/app_theme.dart';
import '../widgets/segmented_selector.dart';
import 'photo_viewer_screen.dart';

class RefineScreen extends StatefulWidget {
  /// Path of the photo just captured (refine-new mode).
  final String? photoPath;
  final FoodRecognitionResult? recognition;

  /// Existing meal to edit (refine-edit mode).
  final Meal? existingMeal;

  const RefineScreen({
    super.key,
    this.photoPath,
    this.recognition,
    this.existingMeal,
  });

  bool get isEditing => existingMeal != null;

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
  late final List<String> _photos;
  // null = a built-in meal type from kMealTypeLabels; otherwise = the typed
  // custom label (e.g. "Pre-workout"). Persisted as the display string.
  late String _mealType;
  bool _customSelected = false;
  final _customCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.isEditing) {
      final m = widget.existingMeal!;
      _photos = List<String>.from(m.photoPaths);
      _edits = m.items
          .map((i) => _ItemEdits(
                portion: i.portion,
                preparation: i.preparation,
                oilLevel: i.oilLevel,
                hasGhee: i.hasGhee,
                dishKey: i.dishKey,
                displayName: i.displayName,
                grams: i.gramsEstimate,
              ))
          .toList();
      _mealType = m.mealType;
      final builtIn = kMealTypeLabels.values.contains(_mealType);
      if (!builtIn) {
        _customSelected = true;
        _customCtrl.text = _mealType;
      }
    } else {
      _photos = widget.photoPath != null ? [widget.photoPath!] : [];
      _mealType =
          kMealTypeLabels[mealTypeForHour(DateTime.now().hour)] ?? 'Lunch';
      _edits = (widget.recognition?.dishes ?? []).map((d) {
        return _ItemEdits(
          portion: _parsePortion(d.portion),
          preparation: d.looksRestaurantStyle
              ? Preparation.restaurant
              : Preparation.home,
          oilLevel: d.looksOily ? OilLevel.oily : OilLevel.normal,
          hasGhee: d.hasVisibleGhee,
          dishKey: d.key,
          displayName: d.displayName,
          grams: d.gramsEstimate,
        );
      }).toList();
    }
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

  double get _previewKcalTotal {
    var k = 0.0;
    for (final e in _edits) {
      k += services.macros
          .compute(
            dishKey: e.dishKey,
            portion: e.portion,
            preparation: e.preparation,
            oilLevel: e.oilLevel,
            hasGhee: e.hasGhee,
            gramsEstimate: e.grams,
          )
          .kcal;
    }
    return k;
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
        gramsEstimate: e.grams,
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
    final resolvedType = _customSelected
        ? (_customCtrl.text.trim().isEmpty ? 'Custom' : _customCtrl.text.trim())
        : _mealType;
    if (widget.isEditing) {
      await services.db.updateMeal(widget.existingMeal!.copyWith(
        items: items,
        photoPaths: _photos,
        sceneNotes: widget.existingMeal!.sceneNotes,
        mealType: resolvedType,
      ));
    } else {
      await services.db.insertMeal(Meal(
        takenAt: DateTime.now(),
        photoPaths: _photos,
        items: items,
        sceneNotes: widget.recognition?.sceneNotes,
        mealType: resolvedType,
      ));
    }
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  // Emoji pins used in the meal-type selector — matches the design-mockups
  // refine.html spec (🌅 / 🍱 / 🥨 / 🌙).
  static const Map<String, String> _mealEmoji = {
    'Breakfast': '🌅',
    'Lunch': '🍱',
    'Snacks': '🥨',
    'Dinner': '🌙',
  };

  Widget _buildMealTypeSelector(TextTheme t) {
    final isCustom = _customSelected;
    final selectedLabel = isCustom
        ? (_customCtrl.text.trim().isEmpty ? 'Custom' : _customCtrl.text.trim())
        : _mealType;
    final selectedEmoji = isCustom ? '＋' : (_mealEmoji[_mealType] ?? '🍽️');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surface2,
          borderRadius: BorderRadius.circular(AppTheme.rCard),
          border: Border.all(color: AppTheme.line),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MEAL TYPE',
              style: t.labelSmall?.copyWith(
                color: AppTheme.muted,
                letterSpacing: 0.06 * 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            _MealTypeTrigger(
              emoji: selectedEmoji,
              label: selectedLabel,
              onTap: _openMealTypeSheet,
            ),
            if (_customSelected) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customCtrl,
                      autofocus: true,
                      decoration: const InputDecoration(
                        hintText: 'Name this meal (e.g. Post-workout)',
                      ),
                      maxLength: 32,
                      buildCounter: (_,
                              {required currentLength,
                              required isFocused,
                              maxLength}) =>
                          null,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _customCtrl.text.trim().isEmpty
                        ? null
                        : () {
                            FocusScope.of(context).unfocus();
                            setState(() {});
                          },
                    child: const Text('Use'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openMealTypeSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                for (final entry in _mealEmoji.entries)
                  _MealTypeOption(
                    emoji: entry.value,
                    label: entry.key,
                    selected: !_customSelected && _mealType == entry.key,
                    onTap: () {
                      setState(() {
                        _customSelected = false;
                        _mealType = entry.key;
                      });
                      Navigator.of(context).pop();
                    },
                  ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Divider(height: 1),
                ),
                _MealTypeOption(
                  emoji: '＋',
                  label: 'Custom…',
                  selected: _customSelected,
                  isAccent: true,
                  onTap: () {
                    setState(() => _customSelected = true);
                    Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openPhoto(int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PhotoViewerScreen(paths: _photos, initialIndex: index),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final topPad = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(0, topPad + 56, 0, 120),
            children: [
              if (_photos.isNotEmpty) _buildHero(),
              if (_edits.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
                  child: Center(
                    child: Text(
                      'Could not parse a dish from this photo.\nTry again with better lighting.',
                      textAlign: TextAlign.center,
                      style: t.bodyMedium,
                    ),
                  ),
                )
              else ...[
                _buildMacrosCard(t),
                _buildItemsCard(),
                _buildMealTypeSelector(t),
              ],
            ],
          ),
          // Custom header: circular back button + centered "Refine" title.
          Positioned(
            top: topPad + 8,
            left: 0,
            right: 0,
            child: SizedBox(
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: _CircleIconButton(
                        icon: Icons.chevron_left_rounded,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ),
                  Text(
                    widget.isEditing ? 'Edit meal' : 'Refine',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Bottom Save pill — full-bleed
          Positioned(
            left: 16,
            right: 16,
            bottom: MediaQuery.of(context).padding.bottom + 12,
            child: SizedBox(
              height: 56,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.green,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                onPressed: _edits.isEmpty ? null : _save,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      widget.isEditing ? 'Save changes' : 'Save to log',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${_previewKcalTotal.toStringAsFixed(0)} kcal',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============ NEW PIXEL-PERFECT WIDGETS ============

  Widget _buildHero() {
    // Photo card: 220px tall, 24px radii, gradient overlay, name + kcal pill,
    // edit pen top-right. Multi-photo strip below the hero, scrollable.
    final namesShort = _edits.take(4).map((e) => e.displayName).join(', ');
    final mainPhoto = _photos.isNotEmpty ? _photos.first : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Column(
        children: [
          GestureDetector(
            onTap: mainPhoto != null ? () => _openPhoto(0) : null,
            child: Container(
              height: 220,
              decoration: BoxDecoration(
                color: AppTheme.greenSoft,
                borderRadius: BorderRadius.circular(AppTheme.rCard),
                image: mainPhoto != null
                    ? DecorationImage(
                        image: FileImage(File(mainPhoto)),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: Stack(
                children: [
                  // Bottom gradient overlay for legible white text
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppTheme.rCard),
                        gradient: const LinearGradient(
                          begin: Alignment.center,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x00000000),
                            Color(0x8C000000),
                          ],
                          stops: [0.5, 1.0],
                        ),
                      ),
                    ),
                  ),
                  // Full-screen view button top-right (tap photo to expand)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: _CircleIconButton(
                      icon: Icons.fullscreen,
                      size: 36,
                      iconSize: 20,
                      bg: Colors.white,
                      fg: AppTheme.ink,
                      onTap: () {
                        if (mainPhoto != null) _openPhoto(0);
                      },
                    ),
                  ),
                  // Name + kcal pill bottom-left
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '',
                        ),
                        Text(
                          _heroTitle(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: -0.5,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${_previewKcalTotal.toStringAsFixed(0)} kcal · ${namesShort.isEmpty ? "meal" : namesShort.toLowerCase()}',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Extra photos strip (if any)
          if (_photos.length > 1) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 56,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _photos.length - 1,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final path = _photos[i + 1];
                  return GestureDetector(
                    onTap: () => _openPhoto(i + 1),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(path),
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _heroTitle() {
    if (widget.isEditing && widget.existingMeal != null) {
      final names = widget.existingMeal!.items.map((e) => e.displayName);
      if (names.isNotEmpty) return names.first;
    }
    if (_edits.isNotEmpty) {
      // If multiple items, present a friendly combined name. Fall back to
      // the AI scene notes if present.
      if (_edits.length == 1) return _edits.first.displayName;
      final notes = widget.recognition?.sceneNotes;
      if (notes != null && notes.isNotEmpty) return notes;
      return _edits.first.displayName;
    }
    return widget.recognition?.sceneNotes ?? 'Meal';
  }

  Widget _buildMacrosCard(TextTheme t) {
    // Aggregate computed macros across all current edits.
    var protein = 0.0, carbs = 0.0, fat = 0.0;
    for (final e in _edits) {
      final m = services.macros.compute(
        dishKey: e.dishKey,
        portion: e.portion,
        preparation: e.preparation,
        oilLevel: e.oilLevel,
        hasGhee: e.hasGhee,
        gramsEstimate: e.grams,
      );
      protein += m.protein;
      carbs += m.carbs;
      fat += m.fat;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surface2,
          borderRadius: BorderRadius.circular(AppTheme.rCard),
          border: Border.all(color: AppTheme.line),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'MACROS',
                  style: t.labelSmall?.copyWith(
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.06 * 11.5,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.greenSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Snapeto AI · confident',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.greenDeep,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _MacroTile(value: protein, label: 'Protein')),
                const SizedBox(width: 10),
                Expanded(child: _MacroTile(value: carbs, label: 'Carbs')),
                const SizedBox(width: 10),
                Expanded(child: _MacroTile(value: fat, label: 'Fat')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemsCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surface2,
          borderRadius: BorderRadius.circular(AppTheme.rCard),
          border: Border.all(color: AppTheme.line),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Column(
          children: [
            for (var i = 0; i < _edits.length; i++) ...[
              if (i > 0)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Divider(height: 1, color: AppTheme.line),
                ),
              _ItemRow(
                name: _edits[i].displayName,
                qty: _qtyDescription(_edits[i]),
                kcal: _kcalFor(_edits[i]),
                onDelete: () => setState(() => _edits.removeAt(i)),
                onTap: () => _openItemEditor(i),
              ),
            ],
            InkWell(
              onTap: () {}, // hooked up later — opens add-dish flow
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.add_rounded,
                        color: AppTheme.greenDeep, size: 18),
                    SizedBox(width: 6),
                    Text(
                      'Add item',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.greenDeep,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _qtyDescription(_ItemEdits e) {
    final portion = switch (e.portion) {
      PortionSize.small => 'small',
      PortionSize.medium => 'medium',
      PortionSize.large => 'large',
      PortionSize.extraLarge => 'extra large',
    };
    return '$portion · ${e.grams} g';
  }

  double _kcalFor(_ItemEdits e) {
    return services.macros
        .compute(
          dishKey: e.dishKey,
          portion: e.portion,
          preparation: e.preparation,
          oilLevel: e.oilLevel,
          hasGhee: e.hasGhee,
          gramsEstimate: e.grams,
        )
        .kcal;
  }

  Future<void> _openItemEditor(int index) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
                child: _DishBlock(
                  edits: _edits[index],
                  onChanged: () => setState(() {}),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

}

class _DishBlock extends StatelessWidget {
  final _ItemEdits edits;
  final VoidCallback onChanged;
  const _DishBlock({required this.edits, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final dish = services.macros.lookup(edits.dishKey);
    final preview = dish == null
        ? null
        : services.macros.compute(
            dishKey: edits.dishKey,
            portion: edits.portion,
            preparation: edits.preparation,
            oilLevel: edits.oilLevel,
            hasGhee: edits.hasGhee,
            gramsEstimate: edits.grams,
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(AppTheme.rCard),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(edits.displayName,
                style: t.titleLarge?.copyWith(fontSize: 18)),
            const SizedBox(height: 2),
            Text(
              dish?.serving ?? 'Not in macros table — will be skipped',
              style: t.bodyMedium?.copyWith(
                color:
                    dish == null ? AppTheme.danger : t.bodyMedium?.color,
              ),
            ),
            const SizedBox(height: 14),
            SegmentedRow<PortionSize>(
              label: 'Portion',
              value: edits.portion,
              options: const [
                (value: PortionSize.small, label: 'Small'),
                (value: PortionSize.medium, label: 'Medium'),
                (value: PortionSize.large, label: 'Large'),
                (value: PortionSize.extraLarge, label: 'XL'),
              ],
              onChanged: (v) {
                edits.portion = v;
                onChanged();
              },
            ),
            SegmentedRow<Preparation>(
              label: 'Made at',
              value: edits.preparation,
              options: const [
                (value: Preparation.home, label: 'Home'),
                (value: Preparation.restaurant, label: 'Restaurant'),
              ],
              onChanged: (v) {
                edits.preparation = v;
                onChanged();
              },
            ),
            SegmentedRow<OilLevel>(
              label: 'Oil',
              value: edits.oilLevel,
              options: const [
                (value: OilLevel.light, label: 'Light'),
                (value: OilLevel.normal, label: 'Normal'),
                (value: OilLevel.oily, label: 'Oily'),
              ],
              onChanged: (v) {
                edits.oilLevel = v;
                onChanged();
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 72,
                    child: Text(
                      'Ghee on top',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: t.bodyMedium?.color,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Switch(
                    value: edits.hasGhee,
                    onChanged: (v) {
                      edits.hasGhee = v;
                      onChanged();
                    },
                  ),
                ],
              ),
            ),
            if (preview != null) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Theme.of(context).dividerTheme.color ??
                        AppTheme.line,
                  ),
                ),
                child: RichText(
                  text: TextSpan(
                    style: t.bodyLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    children: [
                      TextSpan(
                          text: '${preview.kcal.toStringAsFixed(0)} kcal'),
                      const TextSpan(text: ' · '),
                      const TextSpan(text: 'P '),
                      TextSpan(
                        text: '${preview.protein.toStringAsFixed(0)}g',
                        style: const TextStyle(
                            color: AppTheme.greenDeep,
                            fontWeight: FontWeight.w700),
                      ),
                      const TextSpan(text: ' · C '),
                      TextSpan(
                        text: '${preview.carbs.toStringAsFixed(0)}g',
                        style: const TextStyle(
                            color: AppTheme.greenDeep,
                            fontWeight: FontWeight.w700),
                      ),
                      const TextSpan(text: ' · F '),
                      TextSpan(
                        text: '${preview.fat.toStringAsFixed(0)}g',
                        style: const TextStyle(
                            color: AppTheme.greenDeep,
                            fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MealTypeTrigger extends StatelessWidget {
  final String emoji;
  final String label;
  final VoidCallback onTap;
  const _MealTypeTrigger({
    required this.emoji,
    required this.label,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.rField),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.rField),
          border: Border.all(color: AppTheme.line),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.greenSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 18)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded,
                color: AppTheme.muted, size: 22),
          ],
        ),
      ),
    );
  }
}

class _MealTypeOption extends StatelessWidget {
  final String emoji;
  final String label;
  final bool selected;
  final bool isAccent;
  final VoidCallback onTap;
  const _MealTypeOption({
    required this.emoji,
    required this.label,
    required this.selected,
    this.isAccent = false,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final fg = isAccent ? AppTheme.green : AppTheme.ink;
    final bg = selected
        ? (isAccent ? AppTheme.green.withValues(alpha: 0.08) : AppTheme.greenSoft)
        : Colors.transparent;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color:
                    isAccent ? AppTheme.green.withValues(alpha: 0.12) : AppTheme.greenSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(emoji,
                  style: TextStyle(
                      fontSize: isAccent ? 16 : 17,
                      color: isAccent ? AppTheme.green : null)),
            ),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                fontWeight: isAccent ? FontWeight.w700 : FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final double iconSize;
  final Color? bg;
  final Color? fg;
  const _CircleIconButton({
    required this.icon,
    required this.onTap,
    this.size = 40,
    this.iconSize = 20,
    this.bg,
    this.fg,
  });
  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg ?? AppTheme.surface2,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: iconSize, color: fg ?? AppTheme.ink),
        ),
      ),
    );
  }
}

class _MacroTile extends StatelessWidget {
  final double value;
  final String label;
  const _MacroTile({required this.value, required this.label});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RichText(
            text: TextSpan(
              text: value.toStringAsFixed(0),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
                letterSpacing: -0.4,
                height: 1.0,
              ),
              children: const [
                TextSpan(
                  text: ' g',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.muted,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  final String name;
  final String qty;
  final double kcal;
  final VoidCallback onDelete;
  final VoidCallback onTap;
  const _ItemRow({
    required this.name,
    required this.qty,
    required this.kcal,
    required this.onDelete,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    qty,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.muted,
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${kcal.toStringAsFixed(0)} kcal',
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(width: 10),
            _CircleIconButton(
              icon: Icons.close,
              size: 28,
              iconSize: 14,
              bg: AppTheme.bg,
              fg: AppTheme.muted,
              onTap: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
