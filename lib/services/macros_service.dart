import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import '../models/macros.dart';
import '../models/meal.dart';

class DishEntry {
  final String key;
  final String foodCode;
  final String displayName;
  final String serving;
  final Macros perServing;
  final Macros per100g;

  const DishEntry({
    required this.key,
    required this.foodCode,
    required this.displayName,
    required this.serving,
    required this.perServing,
    required this.per100g,
  });
}

class MacrosService {
  static const _assetPath = 'assets/data/indian_food_macros.json';

  final Map<String, DishEntry> _byKey = {};
  final Map<String, String> _aliases = {};
  final Map<String, String> _normNameIndex = {};

  Map<String, double> _portionMul = const {};
  Map<String, double> _prepMul = const {};
  Map<String, double> _oilMul = const {};
  Map<String, double> _gheeMul = const {};
  bool _loaded = false;

  bool get isLoaded => _loaded;
  Iterable<DishEntry> get all => _byKey.values;

  String get sourceLabel => 'ICMR-NIN INDB';
  int get totalDishes => _byKey.length;

  Future<void> load() async {
    if (_loaded) return;
    final raw = await rootBundle.loadString(_assetPath);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final meta = json['_meta'] as Map<String, dynamic>;
    final muls = meta['multipliers'] as Map<String, dynamic>;

    _portionMul = _readMul(muls, 'portion');
    _prepMul = _readMul(muls, 'preparation');
    _oilMul = _readMul(muls, 'oil_level');
    _gheeMul = _readMul(muls, 'ghee_added');

    final aliases = (meta['aliases'] as Map<String, dynamic>?) ?? const {};
    aliases.forEach((k, v) {
      _aliases[k.toString().toLowerCase()] = v.toString();
    });

    final dishes = json['dishes'] as Map<String, dynamic>;
    for (final entry in dishes.entries) {
      final v = entry.value as Map<String, dynamic>;
      final perServing = _readMacros(v);
      final per100gMap = (v['per100g'] as Map<String, dynamic>?) ?? v;
      final per100g = _readMacros(per100gMap);
      final displayName = (v['display_name'] as String?) ?? entry.key;
      final dish = DishEntry(
        key: entry.key,
        foodCode: (v['food_code'] as String?) ?? '',
        displayName: displayName,
        serving: (v['serving'] as String?) ?? '1 serving',
        perServing: perServing,
        per100g: per100g,
      );
      _byKey[entry.key] = dish;
      _normNameIndex[_normalise(displayName)] = entry.key;
    }
    _loaded = true;
  }

  Map<String, double> _readMul(Map<String, dynamic> root, String key) =>
      (root[key] as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, (v as num).toDouble()));

  Macros _readMacros(Map<String, dynamic> v) => Macros(
        kcal: (v['kcal'] as num?)?.toDouble() ?? 0,
        protein: (v['p'] as num?)?.toDouble() ?? 0,
        carbs: (v['c'] as num?)?.toDouble() ?? 0,
        fat: (v['f'] as num?)?.toDouble() ?? 0,
        fiber: (v['fb'] as num?)?.toDouble() ?? 0,
      );

  String _normalise(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  /// Resolve a possibly-noisy key (from Gemma) to an INDB key.
  /// Returns null if no reasonable match exists.
  String? resolveKey(String input) {
    final raw = input.toLowerCase().trim();
    if (raw.isEmpty) return null;

    if (_byKey.containsKey(raw)) return raw;
    final aliased = _aliases[raw];
    if (aliased != null && _byKey.containsKey(aliased)) return aliased;

    final canonical =
        raw.replaceAll('_', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    final normHit = _normNameIndex[canonical];
    if (normHit != null) return normHit;

    final tokens =
        canonical.split(' ').where((t) => t.length >= 3).toList();
    if (tokens.isEmpty) return null;
    String? bestKey;
    int bestScore = 0;
    for (final entry in _normNameIndex.entries) {
      final hay = entry.key;
      int score = 0;
      for (final t in tokens) {
        if (hay.contains(t)) score++;
      }
      if (score > bestScore) {
        bestScore = score;
        bestKey = entry.value;
      }
    }
    if (bestScore >= (tokens.length / 2).ceil()) return bestKey;
    return null;
  }

  DishEntry? lookup(String key) {
    final resolved = resolveKey(key);
    if (resolved == null) return null;
    return _byKey[resolved];
  }

  /// Compute macros for a recognised dish.
  ///
  /// The MOST accurate path is when [gramsEstimate] is provided (Gemma always
  /// returns one) AND the dish has `per100g` data — we scale per-gram and
  /// then apply cooking modifiers (oil/ghee/preparation). This makes a 350g
  /// portion of paneer curry yield 3.5× the per-100g macros, not "medium" ×
  /// some heuristic factor.
  ///
  /// We fall back to the per-serving × portion-enum factor only when grams
  /// are missing or the dish has no per100g data.
  Macros compute({
    required String dishKey,
    required PortionSize portion,
    required Preparation preparation,
    required OilLevel oilLevel,
    required bool hasGhee,
    int? gramsEstimate,
  }) {
    final dish = lookup(dishKey);
    if (dish == null) return const Macros.zero();
    final modifierFactor = (_prepMul[preparation.name] ?? 1.0) *
        (_oilMul[oilLevel.name] ?? 1.0) *
        (_gheeMul[hasGhee ? 'yes' : 'no'] ?? 1.0);
    final hasPer100g = dish.per100g.kcal > 0;
    if (gramsEstimate != null && gramsEstimate > 0 && hasPer100g) {
      return dish.per100g.scale(gramsEstimate / 100.0 * modifierFactor);
    }
    final portionFactor = (_portionMul[_portionName(portion)] ?? 1.0);
    return dish.perServing.scale(portionFactor * modifierFactor);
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
