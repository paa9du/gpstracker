import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/location_record.dart';
import '../models/tracking_session.dart';

/// Singleton SQLite service shared between the UI isolate and the
/// background foreground-task isolate.
class DatabaseService {
  DatabaseService._internal();
  static final DatabaseService instance = DatabaseService._internal();

  static Database? _database;

  Future<Database> get database async {
    _database ??= await _openDatabase();
    return _database!;
  }

  Future<Database> _openDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'gps_tracker.db');

    return openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE sessions (
            id TEXT PRIMARY KEY,
            start_time INTEGER NOT NULL,
            end_time INTEGER,
            is_active INTEGER NOT NULL DEFAULT 1
          )
        ''');

        await db.execute('''
          CREATE TABLE locations (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            latitude REAL NOT NULL,
            longitude REAL NOT NULL,
            timestamp INTEGER NOT NULL,
            accuracy REAL NOT NULL,
            session_id TEXT NOT NULL,
            FOREIGN KEY (session_id) REFERENCES sessions(id)
          )
        ''');

        await db.execute(
          'CREATE INDEX idx_locations_session ON locations(session_id)',
        );
        await db.execute(
          'CREATE INDEX idx_locations_timestamp ON locations(timestamp)',
        );
      },
    );
  }

  // ─── Sessions ───────────────────────────────────────────────────────────────

  Future<String> createSession() async {
    final db = await database;
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final session = TrackingSession(
      id: id,
      startTime: DateTime.now(),
      isActive: true,
    );
    await db.insert('sessions', session.toMap());
    return id;
  }

  Future<void> endSession(String sessionId) async {
    final db = await database;
    await db.update(
      'sessions',
      {
        'end_time': DateTime.now().millisecondsSinceEpoch,
        'is_active': 0,
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  /// Returns the ID of the currently active session, or null if none.
  Future<String?> getActiveSessionId() async {
    final db = await database;
    final result = await db.query(
      'sessions',
      columns: ['id'],
      where: 'is_active = 1',
      orderBy: 'start_time DESC',
      limit: 1,
    );
    if (result.isEmpty) return null;
    return result.first['id'] as String;
  }

  Future<List<TrackingSession>> getAllSessions() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT s.*, COUNT(l.id) AS location_count
      FROM sessions s
      LEFT JOIN locations l ON l.session_id = s.id
      GROUP BY s.id
      ORDER BY s.start_time DESC
    ''');
    return rows.map(TrackingSession.fromMap).toList();
  }

  // ─── Locations ───────────────────────────────────────────────────────────────

  Future<int> insertLocation(LocationRecord record) async {
    final db = await database;
    return db.insert('locations', record.toMap());
  }

  Future<List<LocationRecord>> getLocationsBySession(String sessionId) async {
    final db = await database;
    final rows = await db.query(
      'locations',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'timestamp ASC',
    );
    return rows.map(LocationRecord.fromMap).toList();
  }

  Future<LocationRecord?> getLatestLocation() async {
    final db = await database;
    final rows = await db.query(
      'locations',
      orderBy: 'timestamp DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return LocationRecord.fromMap(rows.first);
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
