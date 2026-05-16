import 'macros.dart';

enum PortionSize { small, medium, large, extraLarge }

enum Preparation { home, restaurant }

enum OilLevel { light, normal, oily }

class MealItem {
  final String dishKey;
  final String displayName;
  final PortionSize portion;
  final int gramsEstimate;
  final Preparation preparation;
  final OilLevel oilLevel;
  final bool hasGhee;
  final Macros macros;

  const MealItem({
    required this.dishKey,
    required this.displayName,
    required this.portion,
    required this.gramsEstimate,
    required this.preparation,
    required this.oilLevel,
    required this.hasGhee,
    required this.macros,
  });

  Map<String, dynamic> toMap() => {
        'dish_key': dishKey,
        'display_name': displayName,
        'portion': portion.name,
        'grams_estimate': gramsEstimate,
        'preparation': preparation.name,
        'oil_level': oilLevel.name,
        'has_ghee': hasGhee ? 1 : 0,
        'kcal': macros.kcal,
        'protein': macros.protein,
        'carbs': macros.carbs,
        'fat': macros.fat,
        'fiber': macros.fiber,
      };

  factory MealItem.fromMap(Map<String, dynamic> m) => MealItem(
        dishKey: m['dish_key'] as String,
        displayName: m['display_name'] as String,
        portion: PortionSize.values.byName(m['portion'] as String),
        gramsEstimate: m['grams_estimate'] as int,
        preparation: Preparation.values.byName(m['preparation'] as String),
        oilLevel: OilLevel.values.byName(m['oil_level'] as String),
        hasGhee: (m['has_ghee'] as int) == 1,
        macros: Macros(
          kcal: (m['kcal'] as num).toDouble(),
          protein: (m['protein'] as num).toDouble(),
          carbs: (m['carbs'] as num).toDouble(),
          fat: (m['fat'] as num).toDouble(),
          fiber: (m['fiber'] as num).toDouble(),
        ),
      );
}

class Meal {
  final int? id;
  final DateTime takenAt;
  final String? photoPath;
  final List<MealItem> items;
  final String? sceneNotes;

  const Meal({
    this.id,
    required this.takenAt,
    this.photoPath,
    required this.items,
    this.sceneNotes,
  });

  Macros get totals => items.fold(
        const Macros.zero(),
        (a, b) => a + b.macros,
      );
}
