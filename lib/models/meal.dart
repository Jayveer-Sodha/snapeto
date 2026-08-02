import 'macros.dart';

enum PortionSize { small, medium, large, extraLarge }

enum Preparation { home, restaurant }

enum OilLevel { none, light, normal, oily }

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

/// Built-in meal types. Free-form custom strings (e.g. "Pre-workout") are also
/// allowed and stored as-is — `MealType.custom` is just the sentinel for the
/// "user typed their own label" UI state.
enum MealType { breakfast, lunch, snacks, dinner }

const Map<MealType, String> kMealTypeLabels = {
  MealType.breakfast: 'Breakfast',
  MealType.lunch: 'Lunch',
  MealType.snacks: 'Snacks',
  MealType.dinner: 'Dinner',
};

/// Built-in meal types and labels in display order.
const List<MealType> kMealTypesInOrder = [
  MealType.breakfast,
  MealType.lunch,
  MealType.snacks,
  MealType.dinner,
];

/// Auto-pick a meal type for a given hour-of-day, used as the dropdown default
/// before the user overrides.
MealType mealTypeForHour(int hour) {
  if (hour < 11) return MealType.breakfast;
  if (hour < 15) return MealType.lunch;
  if (hour < 18) return MealType.snacks;
  return MealType.dinner;
}

class Meal {
  final int? id;
  final DateTime takenAt;
  final List<String> photoPaths;
  final List<MealItem> items;
  final String? sceneNotes;
  /// Display label for the meal type. One of the built-in labels in
  /// [kMealTypeLabels] OR a custom user-typed string ("Pre-workout").
  final String mealType;

  const Meal({
    this.id,
    required this.takenAt,
    this.photoPaths = const [],
    required this.items,
    this.sceneNotes,
    this.mealType = 'Lunch',
  });

  /// Convenience — primary photo (or null if photo-less).
  String? get photoPath => photoPaths.isEmpty ? null : photoPaths.first;

  Meal copyWith({
    int? id,
    DateTime? takenAt,
    List<String>? photoPaths,
    List<MealItem>? items,
    String? sceneNotes,
    String? mealType,
  }) =>
      Meal(
        id: id ?? this.id,
        takenAt: takenAt ?? this.takenAt,
        photoPaths: photoPaths ?? this.photoPaths,
        items: items ?? this.items,
        sceneNotes: sceneNotes ?? this.sceneNotes,
        mealType: mealType ?? this.mealType,
      );

  Macros get totals => items.fold(
        const Macros.zero(),
        (a, b) => a + b.macros,
      );
}
