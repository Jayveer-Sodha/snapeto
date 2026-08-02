import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../main.dart' show services;
import '../models/meal.dart';

class DbService {
  static const _dbName = 'snapeto.db';
  static const _dbVersion = 3;

  Database? _db;

  Future<Database> get _conn async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, _dbName);
    _db = await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE meals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        taken_at INTEGER NOT NULL,
        photo_path TEXT,
        photo_paths TEXT,
        scene_notes TEXT,
        meal_type TEXT NOT NULL DEFAULT 'Lunch'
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
    await db.execute('''
      CREATE TABLE chats (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        created_at INTEGER NOT NULL,
        title TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE chat_messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        chat_id INTEGER NOT NULL,
        sent_at INTEGER NOT NULL,
        role TEXT NOT NULL,
        content TEXT NOT NULL,
        FOREIGN KEY (chat_id) REFERENCES chats(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_chat_messages_chat ON chat_messages(chat_id)',
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 3) {
      // Older rows default to 'Lunch'. UI will let the user reassign per-meal.
      await db.execute(
        "ALTER TABLE meals ADD COLUMN meal_type TEXT NOT NULL DEFAULT 'Lunch'",
      );
    }
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE meals ADD COLUMN photo_paths TEXT');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS chats (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          created_at INTEGER NOT NULL,
          title TEXT
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS chat_messages (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          chat_id INTEGER NOT NULL,
          sent_at INTEGER NOT NULL,
          role TEXT NOT NULL,
          content TEXT NOT NULL,
          FOREIGN KEY (chat_id) REFERENCES chats(id) ON DELETE CASCADE
        )
      ''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_chat_messages_chat ON chat_messages(chat_id)',
      );
    }
  }

  // ============ MEALS ============

  void _bumpRev() {
    // Notify any screen listening on services.mealsRev that meals changed.
    services.mealsRev.value = services.mealsRev.value + 1;
  }

  Future<int> insertMeal(Meal meal) async {
    final db = await _conn;
    final id = await db.transaction((tx) async {
      final mealId = await tx.insert('meals', {
        'taken_at': meal.takenAt.millisecondsSinceEpoch,
        'photo_path':
            meal.photoPaths.isNotEmpty ? meal.photoPaths.first : null,
        'photo_paths': jsonEncode(meal.photoPaths),
        'scene_notes': meal.sceneNotes,
        'meal_type': meal.mealType,
      });
      for (final item in meal.items) {
        await tx.insert('meal_items', {
          ...item.toMap(),
          'meal_id': mealId,
        });
      }
      return mealId;
    });
    _bumpRev();
    return id;
  }

  /// Update a meal — replaces the meal's items and metadata. Photo paths are
  /// merged (not replaced) — pass an empty list to keep existing.
  Future<void> updateMeal(Meal meal) async {
    final id = meal.id;
    if (id == null) throw ArgumentError('Meal has no id');
    final db = await _conn;
    await db.transaction((tx) async {
      await tx.update(
        'meals',
        {
          'taken_at': meal.takenAt.millisecondsSinceEpoch,
          'photo_path':
              meal.photoPaths.isNotEmpty ? meal.photoPaths.first : null,
          'photo_paths': jsonEncode(meal.photoPaths),
          'scene_notes': meal.sceneNotes,
          'meal_type': meal.mealType,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await tx.delete('meal_items', where: 'meal_id = ?', whereArgs: [id]);
      for (final item in meal.items) {
        await tx.insert('meal_items', {
          ...item.toMap(),
          'meal_id': id,
        });
      }
    });
    _bumpRev();
  }

  /// Append items to an existing meal — for the "Add to last meal" flow.
  Future<void> appendToMeal(
    int mealId, {
    List<MealItem> items = const [],
    List<String> photos = const [],
  }) async {
    final db = await _conn;
    await db.transaction((tx) async {
      for (final item in items) {
        await tx.insert('meal_items', {
          ...item.toMap(),
          'meal_id': mealId,
        });
      }
      if (photos.isNotEmpty) {
        final row = await tx.query(
          'meals',
          columns: ['photo_paths'],
          where: 'id = ?',
          whereArgs: [mealId],
          limit: 1,
        );
        final existing = <String>[];
        if (row.isNotEmpty) {
          final raw = row.first['photo_paths'] as String?;
          if (raw != null && raw.isNotEmpty) {
            try {
              existing.addAll(
                  (jsonDecode(raw) as List).whereType<String>());
            } catch (_) {}
          }
        }
        existing.addAll(photos);
        await tx.update(
          'meals',
          {
            'photo_path': existing.isNotEmpty ? existing.first : null,
            'photo_paths': jsonEncode(existing),
          },
          where: 'id = ?',
          whereArgs: [mealId],
        );
      }
    });
    _bumpRev();
  }

  Future<Meal?> mealById(int id) async {
    final db = await _conn;
    final rows = await db.query('meals', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return _hydrate(rows.first);
  }

  Future<Meal?> latestMeal() async {
    final db = await _conn;
    final rows =
        await db.query('meals', orderBy: 'taken_at DESC', limit: 1);
    if (rows.isEmpty) return null;
    return _hydrate(rows.first);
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
      meals.add(await _hydrate(r));
    }
    return meals;
  }

  Future<Set<DateTime>> daysWithMealsInMonth(DateTime monthAnchor) async {
    final start = DateTime(monthAnchor.year, monthAnchor.month, 1);
    final end = DateTime(monthAnchor.year, monthAnchor.month + 1, 1);
    final db = await _conn;
    final rows = await db.query(
      'meals',
      columns: ['taken_at'],
      where: 'taken_at >= ? AND taken_at < ?',
      whereArgs: [
        start.millisecondsSinceEpoch,
        end.millisecondsSinceEpoch,
      ],
    );
    final set = <DateTime>{};
    for (final r in rows) {
      final t = DateTime.fromMillisecondsSinceEpoch(r['taken_at'] as int);
      set.add(DateTime(t.year, t.month, t.day));
    }
    return set;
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

  /// Aggregate macros per day for the last N days (for Insights).
  Future<List<Map<String, Object?>>> macroAggregateLastDays(int days) async {
    final db = await _conn;
    final cutoff =
        DateTime.now().subtract(Duration(days: days - 1));
    final startMs =
        DateTime(cutoff.year, cutoff.month, cutoff.day).millisecondsSinceEpoch;
    return db.rawQuery('''
      SELECT
        DATE(m.taken_at/1000, 'unixepoch', 'localtime') AS day,
        SUM(mi.kcal) AS kcal,
        SUM(mi.protein) AS protein,
        SUM(mi.carbs) AS carbs,
        SUM(mi.fat) AS fat
      FROM meals m JOIN meal_items mi ON mi.meal_id = m.id
      WHERE m.taken_at >= ?
      GROUP BY day
      ORDER BY day
    ''', [startMs]);
  }

  /// Top-N dishes by occurrence count over last N days.
  Future<List<({String dishKey, String displayName, int count})>>
      topDishes({int days = 30, int limit = 10}) async {
    final db = await _conn;
    final cutoffMs = DateTime.now()
        .subtract(Duration(days: days))
        .millisecondsSinceEpoch;
    final rows = await db.rawQuery('''
      SELECT mi.dish_key AS k, mi.display_name AS n, COUNT(*) AS c
      FROM meal_items mi JOIN meals m ON m.id = mi.meal_id
      WHERE m.taken_at >= ?
      GROUP BY mi.dish_key
      ORDER BY c DESC
      LIMIT ?
    ''', [cutoffMs, limit]);
    return rows
        .map((r) => (
              dishKey: r['k'] as String,
              displayName: r['n'] as String,
              count: (r['c'] as int),
            ))
        .toList();
  }

  Future<void> deleteMeal(int id) async {
    final db = await _conn;
    await db.delete('meal_items', where: 'meal_id = ?', whereArgs: [id]);
    await db.delete('meals', where: 'id = ?', whereArgs: [id]);
    _bumpRev();
  }

  // ============ CHATS ============

  Future<int> createChat({String? title}) async {
    final db = await _conn;
    return db.insert('chats', {
      'created_at': DateTime.now().millisecondsSinceEpoch,
      'title': title,
    });
  }

  Future<int> insertChatMessage({
    required int chatId,
    required String role,
    required String content,
  }) async {
    final db = await _conn;
    return db.insert('chat_messages', {
      'chat_id': chatId,
      'sent_at': DateTime.now().millisecondsSinceEpoch,
      'role': role,
      'content': content,
    });
  }

  Future<List<Map<String, Object?>>> chats() async {
    final db = await _conn;
    return db.query('chats', orderBy: 'created_at DESC');
  }

  Future<List<Map<String, Object?>>> chatMessages(int chatId) async {
    final db = await _conn;
    return db.query(
      'chat_messages',
      where: 'chat_id = ?',
      whereArgs: [chatId],
      orderBy: 'sent_at ASC',
    );
  }

  Future<void> deleteChat(int chatId) async {
    final db = await _conn;
    await db.delete('chat_messages',
        where: 'chat_id = ?', whereArgs: [chatId]);
    await db.delete('chats', where: 'id = ?', whereArgs: [chatId]);
  }

  Future<void> wipeAll() async {
    final db = await _conn;
    await db.delete('meal_items');
    await db.delete('meals');
    await db.delete('chat_messages');
    await db.delete('chats');
    _bumpRev();
  }

  // ============ INTERNAL ============

  Future<Meal> _hydrate(Map<String, Object?> r) async {
    final id = r['id'] as int;
    final db = await _conn;
    final itemRows = await db.query(
      'meal_items',
      where: 'meal_id = ?',
      whereArgs: [id],
      orderBy: 'id ASC',
    );

    final rawPaths = <String>[];
    final raw = r['photo_paths'] as String?;
    if (raw != null && raw.isNotEmpty) {
      try {
        rawPaths.addAll((jsonDecode(raw) as List).whereType<String>());
      } catch (_) {}
    }
    if (rawPaths.isEmpty) {
      final single = r['photo_path'] as String?;
      if (single != null && single.isNotEmpty) rawPaths.add(single);
    }

    // iOS rotates the Application Container UUID on every install, so absolute
    // paths stored in past sessions point at the wrong sandbox. Resolve each
    // saved path relative to the CURRENT Documents directory using just its
    // filename — that's stable across launches and reinstalls.
    final docsDir = await getApplicationDocumentsDirectory();
    final paths = rawPaths
        .map((stored) => p.join(docsDir.path, 'photos', p.basename(stored)))
        .toList();

    return Meal(
      id: id,
      takenAt: DateTime.fromMillisecondsSinceEpoch(r['taken_at'] as int),
      photoPaths: paths,
      sceneNotes: r['scene_notes'] as String?,
      mealType: (r['meal_type'] as String?) ?? 'Lunch',
      items: itemRows.map(MealItem.fromMap).toList(),
    );
  }
}
