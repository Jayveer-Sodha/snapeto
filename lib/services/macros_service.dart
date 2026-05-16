import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import '../models/macros.dart';
import '../models/meal.dart';

class DishEntry {
  final String key;
  final String serving;
  final int grams;
  final Macros perServing;

  const DishEntry({
    required this.key,
    required this.serving,
    required this.grams,
    required this.perServing,
  });
}

class MacrosService {
  static const _assetPath = 'assets/data/indian_food_macros.json';

  final Map<String, DishEntry> _byKey = {};
  Map<String, double> _portionMul = const {};
  Map<String, double> _prepMul = const {};
  Map<String, double> _oilMul = const {};
  Map<String, double> _gheeMul = const {};
  bool _loaded = false;

  bool get isLoaded => _loaded;
  Iterable<DishEntry> get all => _byKey.values;

  Future<void> load() async {
    if (_loaded) return;
    final raw = await rootBundle.loadString(_assetPath);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final meta = json['_meta'] as Map<String, dynamic>;
    final muls = meta['multipliers'] as Map<String, dynamic>;

    _portionMul = (muls['portion'] as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as num).toDouble()));
    _prepMul = (muls['preparation'] as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as num).toDouble()));
    _oilMul = (muls['oil_level'] as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as num).toDouble()));
    _gheeMul = (muls['ghee_added'] as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as num).toDouble()));

    final dishes = json['dishes'] as Map<String, dynamic>;
    for (final entry in dishes.entries) {
      final v = entry.value as Map<String, dynamic>;
      _byKey[entry.key] = DishEntry(
        key: entry.key,
        serving: v['serving'] as String,
        grams: v['grams'] as int,
        perServing: Macros(
          kcal: (v['kcal'] as num).toDouble(),
          protein: (v['p'] as num).toDouble(),
          carbs: (v['c'] as num).toDouble(),
          fat: (v['f'] as num).toDouble(),
          fiber: (v['fb'] as num).toDouble(),
        ),
      );
    }
    _loaded = true;
  }

  DishEntry? lookup(String key) => _byKey[key];

  Macros compute({
    required String dishKey,
    required PortionSize portion,
    required Preparation preparation,
    required OilLevel oilLevel,
    required bool hasGhee,
  }) {
    final dish = _byKey[dishKey];
    if (dish == null) return const Macros.zero();
    final factor = _portionMul[_portionName(portion)]! *
        _prepMul[preparation.name]! *
        _oilMul[oilLevel.name]! *
        _gheeMul[hasGhee ? 'yes' : 'no']!;
    return dish.perServing.scale(factor);
  }

  String _portionName(PortionSize p) {
    switch (p) {
      case PortionSize.small:
        return 'small';
      case PortionSize.medium:
        return 'medium';
      case PortionSize.large:
        return 'large';
      case PortionSize.extraLarge:
        return 'extra_large';
    }
  }
}
