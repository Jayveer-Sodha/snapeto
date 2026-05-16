import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../models/meal.dart';

class DbService {
  static const _dbName = 'snapeto.db';
  static const _dbVersion = 1;

  Database? _db;

  Future<Database> get _conn async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, _dbName);
    _db = await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
    );
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE meals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        taken_at INTEGER NOT NULL,
        photo_path TEXT,
        scene_notes TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE meal_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        meal_id INTEGER NOT NULL,
        dish_key TEXT NOT NULL,
        display_name TEXT NOT NULL,
        portion TEXT NOT NULL,
        grams_estimate INTEGER NOT NULL,
        preparation TEXT NOT NULL,
        oil_level TEXT NOT NULL,
        has_ghee INTEGER NOT NULL,
        kcal REAL NOT NULL,
        protein REAL NOT NULL,
        carbs REAL NOT NULL,
        fat REAL NOT NULL,
        fiber REAL NOT NULL,
        FOREIGN KEY (meal_id) REFERENCES meals(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_meals_taken_at ON meals(taken_at)',
    );
  }

  Future<int> insertMeal(Meal meal) async {
    final db = await _conn;
    return db.transaction((tx) async {
      final mealId = await tx.insert('meals', {
        'taken_at': meal.takenAt.millisecondsSinceEpoch,
        'photo_path': meal.photoPath,
        'scene_notes': meal.sceneNotes,
      });
      for (final item in meal.items) {
        await tx.insert('meal_items', {
          ...item.toMap(),
          'meal_id': mealId,
        });
      }
      return mealId;
    });
  }

  Future<List<Meal>> mealsForDay(DateTime day) async {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    final db = await _conn;
    final rows = await db.query(
      'meals',
      where: 'taken_at >= ? AND taken_at < ?',
      whereArgs: [
        start.millisecondsSinceEpoch,
        end.millisecondsSinceEpoch,
      ],
      orderBy: 'taken_at DESC',
    );
    final meals = <Meal>[];
    for (final r in rows) {
      final id = r['id'] as int;
      final itemRows = await db.query(
        'meal_items',
        where: 'meal_id = ?',
        whereArgs: [id],
      );
      meals.add(Meal(
        id: id,
        takenAt:
            DateTime.fromMillisecondsSinceEpoch(r['taken_at'] as int),
        photoPath: r['photo_path'] as String?,
        sceneNotes: r['scene_notes'] as String?,
        items: itemRows.map(MealItem.fromMap).toList(),
      ));
    }
    return meals;
  }

  Future<Map<DateTime, double>> dailyKcalForLastDays(int days) async {
    final db = await _conn;
    final now = DateTime.now();
    final cutoff = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: days - 1));
    final rows = await db.rawQuery(
      '''
      SELECT m.taken_at AS taken_at, SUM(mi.kcal) AS kcal
      FROM meals m
      JOIN meal_items mi ON mi.meal_id = m.id
      WHERE m.taken_at >= ?
      GROUP BY m.id
      ''',
      [cutoff.millisecondsSinceEpoch],
    );
    final out = <DateTime, double>{};
    for (int i = 0; i < days; i++) {
      final d = cutoff.add(Duration(days: i));
      out[d] = 0;
    }
    for (final r in rows) {
      final ts =
          DateTime.fromMillisecondsSinceEpoch(r['taken_at'] as int);
      final day = DateTime(ts.year, ts.month, ts.day);
      out[day] = (out[day] ?? 0) + ((r['kcal'] as num?)?.toDouble() ?? 0);
    }
    return out;
  }

  Future<void> deleteMeal(int id) async {
    final db = await _conn;
    await db.delete('meal_items', where: 'meal_id = ?', whereArgs: [id]);
    await db.delete('meals', where: 'id = ?', whereArgs: [id]);
  }
}
