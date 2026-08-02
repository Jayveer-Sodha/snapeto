enum Sex { male, female, other }

enum ActivityLevel {
  sedentary,
  light,
  moderate,
  active,
  veryActive,
}

enum Goal { lose, maintain, gain }

enum Region { north, south, east, west, northeast, pan }

enum Diet { vegetarian, nonVeg, eggetarian, jain, vegan }

enum Cuisine {
  any,
  punjabi,
  gujarati,
  rajasthani,
  maharashtrian,
  bengali,
  southIndian,
  chettinad,
  hyderabadi,
  kashmiri,
  goan,
  bihari,
  parsi,
  awadhi,
  mughlai,
  northeastern,
}

extension SexX on Sex {
  String get label {
    switch (this) {
      case Sex.male:
        return 'Male';
      case Sex.female:
        return 'Female';
      case Sex.other:
        return 'Other';
    }
  }
}

extension ActivityLevelX on ActivityLevel {
  double get pal {
    switch (this) {
      case ActivityLevel.sedentary:
        return 1.2;
      case ActivityLevel.light:
        return 1.375;
      case ActivityLevel.moderate:
        return 1.55;
      case ActivityLevel.active:
        return 1.725;
      case ActivityLevel.veryActive:
        return 1.9;
    }
  }

  String get label {
    switch (this) {
      case ActivityLevel.sedentary:
        return 'Sedentary';
      case ActivityLevel.light:
        return 'Light';
      case ActivityLevel.moderate:
        return 'Moderate';
      case ActivityLevel.active:
        return 'Active';
      case ActivityLevel.veryActive:
        return 'Very active';
    }
  }

  String get desc {
    switch (this) {
      case ActivityLevel.sedentary:
        return 'Desk job · little exercise';
      case ActivityLevel.light:
        return 'Walks · 1–3 workouts / week';
      case ActivityLevel.moderate:
        return '3–5 workouts / week';
      case ActivityLevel.active:
        return '6–7 workouts / week';
      case ActivityLevel.veryActive:
        return 'Athlete · 2× / day';
    }
  }
}

extension GoalX on Goal {
  double get kcalDelta {
    switch (this) {
      case Goal.lose:
        return -500;
      case Goal.maintain:
        return 0;
      case Goal.gain:
        return 350;
    }
  }

  String get label {
    switch (this) {
      case Goal.lose:
        return 'Lose weight';
      case Goal.maintain:
        return 'Maintain';
      case Goal.gain:
        return 'Gain weight';
    }
  }
}

extension RegionX on Region {
  String get label {
    switch (this) {
      case Region.north:
        return 'North India';
      case Region.south:
        return 'South India';
      case Region.east:
        return 'East India';
      case Region.west:
        return 'West India';
      case Region.northeast:
        return 'Northeast India';
      case Region.pan:
        return 'Pan India';
    }
  }
}

extension DietX on Diet {
  String get label {
    switch (this) {
      case Diet.vegetarian:
        return 'Vegetarian';
      case Diet.nonVeg:
        return 'Non-vegetarian';
      case Diet.eggetarian:
        return 'Eggetarian';
      case Diet.jain:
        return 'Jain';
      case Diet.vegan:
        return 'Vegan';
    }
  }

  String get promptHint {
    switch (this) {
      case Diet.vegetarian:
        return 'vegetarian — no meat, fish or egg';
      case Diet.nonVeg:
        return 'non-vegetarian — meat, fish and egg OK';
      case Diet.eggetarian:
        return 'eggetarian — egg OK, no meat or fish';
      case Diet.jain:
        return 'Jain — no meat, fish, egg, onion, garlic or root vegetables';
      case Diet.vegan:
        return 'vegan — no animal products including dairy';
    }
  }
}

extension CuisineX on Cuisine {
  String get label {
    switch (this) {
      case Cuisine.any:
        return 'Any';
      case Cuisine.punjabi:
        return 'Punjabi';
      case Cuisine.gujarati:
        return 'Gujarati';
      case Cuisine.rajasthani:
        return 'Rajasthani';
      case Cuisine.maharashtrian:
        return 'Maharashtrian';
      case Cuisine.bengali:
        return 'Bengali';
      case Cuisine.southIndian:
        return 'South Indian';
      case Cuisine.chettinad:
        return 'Chettinad';
      case Cuisine.hyderabadi:
        return 'Hyderabadi';
      case Cuisine.kashmiri:
        return 'Kashmiri';
      case Cuisine.goan:
        return 'Goan';
      case Cuisine.bihari:
        return 'Bihari';
      case Cuisine.parsi:
        return 'Parsi';
      case Cuisine.awadhi:
        return 'Awadhi';
      case Cuisine.mughlai:
        return 'Mughlai';
      case Cuisine.northeastern:
        return 'Northeastern';
    }
  }
}

class Profile {
  final String? name;
  final int age;
  final Sex sex;
  final double weightKg;
  final double heightCm;
  final ActivityLevel activity;
  final Goal goal;
  final Region region;
  final Diet diet;
  final Cuisine cuisine;

  const Profile({
    this.name,
    required this.age,
    required this.sex,
    required this.weightKg,
    required this.heightCm,
    required this.activity,
    required this.goal,
    this.region = Region.pan,
    this.diet = Diet.vegetarian,
    this.cuisine = Cuisine.any,
  });

  Profile copyWith({
    String? name,
    int? age,
    Sex? sex,
    double? weightKg,
    double? heightCm,
    ActivityLevel? activity,
    Goal? goal,
    Region? region,
    Diet? diet,
    Cuisine? cuisine,
  }) =>
      Profile(
        name: name ?? this.name,
        age: age ?? this.age,
        sex: sex ?? this.sex,
        weightKg: weightKg ?? this.weightKg,
        heightCm: heightCm ?? this.heightCm,
        activity: activity ?? this.activity,
        goal: goal ?? this.goal,
        region: region ?? this.region,
        diet: diet ?? this.diet,
        cuisine: cuisine ?? this.cuisine,
      );

  /// Mifflin–St Jeor BMR.
  double get bmr {
    final base = (10 * weightKg) + (6.25 * heightCm) - (5 * age);
    switch (sex) {
      case Sex.male:
        return base + 5;
      case Sex.female:
        return base - 161;
      case Sex.other:
        return base - 78;
    }
  }

  double get dailyKcalTarget => (bmr * activity.pal) + goal.kcalDelta;

  ({double protein, double carbs, double fat}) get dailyMacroTargets {
    final t = dailyKcalTarget;
    return (
      protein: (t * 0.25) / 4,
      carbs: (t * 0.50) / 4,
      fat: (t * 0.25) / 9,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'age': age,
        'sex': sex.name,
        'weightKg': weightKg,
        'heightCm': heightCm,
        'activity': activity.name,
        'goal': goal.name,
        'region': region.name,
        'diet': diet.name,
        'cuisine': cuisine.name,
      };

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        name: j['name'] as String?,
        age: j['age'] as int,
        sex: Sex.values.byName(j['sex'] as String),
        weightKg: (j['weightKg'] as num).toDouble(),
        heightCm: (j['heightCm'] as num).toDouble(),
        activity: ActivityLevel.values.byName(j['activity'] as String),
        goal: Goal.values.byName(j['goal'] as String),
        region: _enumOr(Region.values, j['region'], Region.pan),
        diet: _enumOr(Diet.values, j['diet'], Diet.vegetarian),
        cuisine: _enumOr(Cuisine.values, j['cuisine'], Cuisine.any),
      );

  static T _enumOr<T extends Enum>(List<T> values, Object? raw, T fallback) {
    if (raw is! String) return fallback;
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return fallback;
  }
}
