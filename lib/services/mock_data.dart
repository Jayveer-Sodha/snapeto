import 'package:shared_preferences/shared_preferences.dart';
import '../models/macros.dart';
import '../models/meal.dart';
import 'db_service.dart';
import 'macros_service.dart';

/// Seeds the meal log with two days of realistic Indian meals on first launch,
/// so the user sees a populated app immediately. Idempotent — uses a flag.
class MockDataSeeder {
  static const _flag = 'mock_seeded_v2';

  final DbService db;
  final MacrosService macros;
  MockDataSeeder({required this.db, required this.macros});

  Future<void> seedIfFresh() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_flag) == true) return;
    final existing = await db.mealsForDay(DateTime.now());
    final existingYesterday =
        await db.mealsForDay(DateTime.now().subtract(const Duration(days: 1)));
    if (existing.isNotEmpty || existingYesterday.isNotEmpty) {
      // User already has data — don't pollute.
      await prefs.setBool(_flag, true);
      return;
    }
    await _seed();
    await prefs.setBool(_flag, true);
  }

  Future<void> _seed() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    // Yesterday — full day
    await _meal(
      at: yesterday.add(const Duration(hours: 8, minutes: 24)),
      items: [
        _item('poha', PortionSize.medium, Preparation.home, OilLevel.normal, false),
        _item('hot_tea', PortionSize.medium, Preparation.home, OilLevel.normal, false),
      ],
    );
    await _meal(
      at: yesterday.add(const Duration(hours: 13, minutes: 12)),
      items: [
        _item('dal_makhani', PortionSize.medium, Preparation.home, OilLevel.normal, true),
        _item('chapati_roti', PortionSize.large, Preparation.home, OilLevel.normal, false),
        _item('cucumber_raita', PortionSize.small, Preparation.home, OilLevel.normal, false),
      ],
    );
    await _meal(
      at: yesterday.add(const Duration(hours: 17, minutes: 18)),
      items: [
        _item('dhokla', PortionSize.medium, Preparation.home, OilLevel.normal, false),
        _item('hot_tea', PortionSize.medium, Preparation.home, OilLevel.normal, false),
      ],
    );
    await _meal(
      at: yesterday.add(const Duration(hours: 20, minutes: 42)),
      items: [
        _item('masala_dosa', PortionSize.medium, Preparation.restaurant, OilLevel.oily, false),
        _item('sambar', PortionSize.medium, Preparation.restaurant, OilLevel.normal, false),
      ],
    );

    // Today — breakfast + lunch (so user sees partial day)
    await _meal(
      at: today.add(const Duration(hours: 8, minutes: 36)),
      items: [
        _item('idli', PortionSize.medium, Preparation.home, OilLevel.normal, false),
        _item('sambar', PortionSize.small, Preparation.home, OilLevel.normal, false),
        _item('hot_tea', PortionSize.medium, Preparation.home, OilLevel.normal, false),
      ],
    );
    await _meal(
      at: today.add(const Duration(hours: 13, minutes: 5)),
      items: [
        _item('chickpeas_curry', PortionSize.medium, Preparation.home, OilLevel.normal, false),
        _item('chapati_roti', PortionSize.medium, Preparation.home, OilLevel.normal, false),
        _item('cucumber_raita', PortionSize.small, Preparation.home, OilLevel.normal, false),
      ],
    );
  }

  Future<void> _meal({
    required DateTime at,
    required List<MealItem> items,
  }) async {
    final cleaned = items.where((i) => i.macros.kcal > 0).toList();
    if (cleaned.isEmpty) return;
    await db.insertMeal(Meal(
      takenAt: at,
      items: cleaned,
      photoPaths: const [],
    ));
  }

  MealItem _item(
    String dishKey,
    PortionSize portion,
    Preparation preparation,
    OilLevel oilLevel,
    bool hasGhee,
  ) {
    final dish = macros.lookup(dishKey);
    final m = dish == null
        ? const Macros.zero()
        : macros.compute(
            dishKey: dishKey,
            portion: portion,
            preparation: preparation,
            oilLevel: oilLevel,
            hasGhee: hasGhee,
          );
    return MealItem(
      dishKey: dishKey,
      displayName: dish?.displayName ?? dishKey,
      portion: portion,
      gramsEstimate: dish?.serving != null ? 150 : 150,
      preparation: preparation,
      oilLevel: oilLevel,
      hasGhee: hasGhee,
      macros: m,
    );
  }
}
