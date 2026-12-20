import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Base de données locale. Tout reste sur le téléphone.
class AppDatabase {
  static const _name = 'horizon.db';
  static const _version = 3;

  static Future<Database> open() async {
    final dir = await getDatabasesPath();
    return openDatabase(
      p.join(dir, _name),
      version: _version,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createSettings(db);
        if (oldVersion < 3) await _createAcuity(db);
      },
      onCreate: (db, version) async {
        await _createSettings(db);
        await _createAcuity(db);
        await db.execute('''
          CREATE TABLE risk_profile (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            answers_json TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE daily_metrics (
            day TEXT PRIMARY KEY,
            outdoor_minutes INTEGER NOT NULL DEFAULT 0,
            avg_distance_cm REAL,
            pauses_done INTEGER NOT NULL DEFAULT 0,
            pauses_target INTEGER NOT NULL DEFAULT 8,
            screen_minutes INTEGER NOT NULL DEFAULT 0,
            night_screen_minutes INTEGER NOT NULL DEFAULT 0,
            study_lux REAL
          )
        ''');
      },
    );
  }

  /// Réglages clé/valeur (rappels, sortie en cours…).
  static Future<void> _createSettings(Database db) => db.execute('''
        CREATE TABLE IF NOT EXISTS settings (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        )
      ''');

  /// Résultats des tests d'acuité (logMAR par œil).
  static Future<void> _createAcuity(Database db) => db.execute('''
        CREATE TABLE IF NOT EXISTS acuity_results (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          taken_at TEXT NOT NULL,
          right_logmar REAL NOT NULL,
          left_logmar REAL NOT NULL,
          mode TEXT NOT NULL,
          distance_verified INTEGER NOT NULL DEFAULT 0
        )
      ''');
}
