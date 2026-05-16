class Macros {
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;
  final double fiber;

  const Macros({
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fiber,
  });

  const Macros.zero()
      : kcal = 0,
        protein = 0,
        carbs = 0,
        fat = 0,
        fiber = 0;

  Macros operator +(Macros other) => Macros(
        kcal: kcal + other.kcal,
        protein: protein + other.protein,
        carbs: carbs + other.carbs,
        fat: fat + other.fat,
        fiber: fiber + other.fiber,
      );

  Macros scale(double factor) => Macros(
        kcal: kcal * factor,
        protein: protein * factor,
        carbs: carbs * factor,
        fat: fat * factor,
        fiber: fiber * factor,
      );

  Map<String, dynamic> toJson() => {
        'kcal': kcal,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'fiber': fiber,
      };

  factory Macros.fromJson(Map<String, dynamic> j) => Macros(
        kcal: (j['kcal'] as num).toDouble(),
        protein: (j['protein'] as num).toDouble(),
        carbs: (j['carbs'] as num).toDouble(),
        fat: (j['fat'] as num).toDouble(),
        fiber: (j['fiber'] as num).toDouble(),
      );
}
