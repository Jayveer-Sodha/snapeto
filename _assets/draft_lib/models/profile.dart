enum Sex { male, female, other }

enum ActivityLevel {
  sedentary,
  light,
  moderate,
  active,
  veryActive,
}

extension ActivityLevelMultiplier on ActivityLevel {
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
}

enum Goal { lose, maintain, gain }

extension GoalAdjustment on Goal {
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
}

class Profile {
  final int age;
  final Sex sex;
  final double weightKg;
  final double heightCm;
  final ActivityLevel activity;
  final Goal goal;

  const Profile({
    required this.age,
    required this.sex,
    required this.weightKg,
    required this.heightCm,
    required this.activity,
    required this.goal,
  });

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

  /// Rough split: 25 % protein, 50 % carbs, 25 % fat.
  ({double protein, double carbs, double fat}) get dailyMacroTargets {
    final t = dailyKcalTarget;
    return (
      protein: (t * 0.25) / 4,
      carbs: (t * 0.50) / 4,
      fat: (t * 0.25) / 9,
    );
  }

  Map<String, dynamic> toJson() => {
        'age': age,
        'sex': sex.name,
        'weightKg': weightKg,
        'heightCm': heightCm,
        'activity': activity.name,
        'goal': goal.name,
      };

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        age: j['age'] as int,
        sex: Sex.values.byName(j['sex'] as String),
        weightKg: (j['weightKg'] as num).toDouble(),
        heightCm: (j['heightCm'] as num).toDouble(),
        activity: ActivityLevel.values.byName(j['activity'] as String),
        goal: Goal.values.byName(j['goal'] as String),
      );
}
