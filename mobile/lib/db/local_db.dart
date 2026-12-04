import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class LocalDb {
  static Database? _db;

  static Future<Database> instance() async {
    if (_db != null) return _db!;
    final dbPath = p.join(await getDatabasesPath(), 'chinese_app_offline.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE lesson_progress (
            lesson_id TEXT PRIMARY KEY,
            accuracy REAL NOT NULL,
            xp_earned INTEGER NOT NULL,
            completed_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE sync_queue (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            event_type TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE kv_cache (
            k TEXT PRIMARY KEY,
            v TEXT NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  static Future<void> saveLessonCompleted({
    required String lessonId,
    required double accuracy,
    required int xpEarned,
  }) async {
    final db = await instance();
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert(
      'lesson_progress',
      {
        'lesson_id': lessonId,
        'accuracy': accuracy,
        'xp_earned': xpEarned,
        'completed_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.insert('sync_queue', {
      'event_type': 'lesson_complete',
      'payload_json': jsonEncode({
        'lesson_id': lessonId,
        'accuracy': accuracy,
        'xp_earned': xpEarned,
        'completed_at': now,
      }),
      'created_at': now,
    });
  }

  static Future<void> enqueueSrsReview(String vocabId, int rating) async {
    final db = await instance();
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('sync_queue', {
      'event_type': 'srs_review',
      'payload_json': jsonEncode({'vocab_id': vocabId, 'rating': rating}),
      'created_at': now,
    });
  }

  static Future<Set<String>> getCompletedLessonIds() async {
    try {
      final db = await instance();
      final rows = await db.query('lesson_progress', columns: ['lesson_id']);
      return rows.map((r) => r['lesson_id'] as String).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  static Future<List<Map<String, dynamic>>> getPendingSyncQueue() async {
    final db = await instance();
    return db.query('sync_queue', orderBy: 'id ASC');
  }

  static Future<void> clearSyncQueueUpTo(int maxId) async {
    final db = await instance();
    await db.delete('sync_queue', where: 'id <= ?', whereArgs: [maxId]);
  }

  static Future<void> setCache(String key, String value) async {
    final db = await instance();
    await db.insert('kv_cache', {'k': key, 'v': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<String?> getCache(String key) async {
    final db = await instance();
    final rows = await db.query('kv_cache', where: 'k = ?', whereArgs: [key]);
    if (rows.isEmpty) return null;
    return rows.first['v'] as String;
  }
}
