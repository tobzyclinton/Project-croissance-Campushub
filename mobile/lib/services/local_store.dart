import 'dart:convert';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Everything the app needs to work with zero connectivity lives here.
/// "Pinning" a Course Space = fetching its offline-manifest from ApiService
/// once, then writing it into this local DB so every future read is local.
class LocalStore {
  static Database? _db;

  static Future<Database> get db async {
    if (_db != null) return _db!;
    final path = join(await getDatabasesPath(), 'campushub.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE pinned_course_spaces (
            id TEXT PRIMARY KEY,
            unitCode TEXT,
            session TEXT,
            title TEXT,
            manifestJson TEXT,
            pinnedAt TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE timetable_entries (
            id TEXT PRIMARY KEY,
            unitCode TEXT,
            day TEXT,
            startTime TEXT,
            endTime TEXT,
            venue TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE cached_map (
            campusId TEXT PRIMARY KEY,
            manifestJson TEXT,
            cachedAt TEXT
          )
        ''');
      },
    );
    return _db!;
  }

  static Future<void> pinCourseSpace(Map<String, dynamic> manifest) async {
    final database = await db;
    await database.insert(
      'pinned_course_spaces',
      {
        'id': manifest['id'],
        'unitCode': manifest['unitCode'],
        'session': manifest['session'],
        'title': manifest['unitCode'],
        'manifestJson': jsonEncode(manifest),
        'pinnedAt': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    // NOTE: actually downloading the referenced files (PDFs/images) to local
    // disk is a separate step — loop through manifest['files'] and
    // manifest['notes'][].imageUrl and save each with e.g. dio or http,
    // storing local paths so the UI never needs network to render them.
  }

  static Future<List<Map<String, dynamic>>> getPinnedCourseSpaces() async {
    final database = await db;
    return database.query('pinned_course_spaces');
  }

  static Future<void> cacheMapManifest(String campusId, Map<String, dynamic> manifest) async {
    final database = await db;
    await database.insert(
      'cached_map',
      {
        'campusId': campusId,
        'manifestJson': jsonEncode(manifest),
        'cachedAt': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
