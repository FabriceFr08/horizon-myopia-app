import 'dart:convert';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../domain/acuity.dart';
import '../domain/daily_metrics.dart';
import '../domain/risk_profile.dart';

class ProfileRepository {
  ProfileRepository(this._db);
  final Database _db;

  Future<RiskAnswers?> load() async {
    final rows = await _db.query('risk_profile', where: 'id = 1');
    if (rows.isEmpty) return null;
    final map = jsonDecode(rows.first['answers_json']! as String)
        as Map<String, Object?>;
    return RiskAnswers.fromMap(map);
  }

  Future<void> save(RiskAnswers answers) async {
    await _db.insert(
      'risk_profile',
      {
        'id': 1,
        'answers_json': jsonEncode(answers.toMap()),
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clear() => _db.delete('risk_profile');
}

class MetricsRepository {
  MetricsRepository(this._db);
  final Database _db;

  Future<DailyMetrics> forDay(DateTime day) async {
    final rows = await _db.query(
      'daily_metrics',
      where: 'day = ?',
      whereArgs: [DailyMetrics.isoDay(day)],
    );
    return rows.isEmpty
        ? DailyMetrics.empty(day)
        : DailyMetrics.fromRow(rows.first);
  }

  /// Les [days] derniers jours, du plus ancien au plus récent,
  /// jours sans données compris (valeurs à zéro).
  Future<List<DailyMetrics>> lastDays(int days) async {
    final today = DailyMetrics.dayKey(DateTime.now());
    final from = today.subtract(Duration(days: days - 1));
    final rows = await _db.query(
      'daily_metrics',
      where: 'day >= ?',
      whereArgs: [DailyMetrics.isoDay(from)],
    );
    final byDay = {
      for (final r in rows) r['day']! as String: DailyMetrics.fromRow(r),
    };
    return [
      for (var i = 0; i < days; i++)
        byDay[DailyMetrics.isoDay(from.add(Duration(days: i)))] ??
            DailyMetrics.empty(from.add(Duration(days: i))),
    ];
  }

  /// Lit le jour, applique [change], enregistre.
  Future<void> update(
    DateTime day,
    DailyMetrics Function(DailyMetrics m) change,
  ) async {
    final current = await forDay(day);
    await upsert(change(current));
  }

  Future<void> upsert(DailyMetrics m) => _db.insert(
        'daily_metrics',
        m.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  /// Remplit les 30 derniers jours avec des valeurs fictives,
  /// pour tester l'interface avant que les capteurs ne soient branchés.
  Future<void> seedDemoData() async {
    final rnd = Random(42);
    final today = DailyMetrics.dayKey(DateTime.now());
    for (var i = 0; i < 30; i++) {
      final day = today.subtract(Duration(days: i));
      await upsert(DailyMetrics(
        day: day,
        outdoorMinutes: 30 + rnd.nextInt(120),
        avgDistanceCm: 22 + rnd.nextDouble() * 18,
        pausesDone: rnd.nextInt(9),
        screenMinutes: 180 + rnd.nextInt(300),
        nightScreenMinutes: rnd.nextInt(60),
        studyLux: 250 + rnd.nextDouble() * 400,
      ));
    }
  }

  Future<void> clear() => _db.delete('daily_metrics');
}

class SettingsRepository {
  SettingsRepository(this._db);
  final Database _db;

  Future<String?> get(String key) async {
    final rows = await _db.query('settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  /// [value] null : supprime la clé.
  Future<void> set(String key, String? value) async {
    if (value == null) {
      await _db.delete('settings', where: 'key = ?', whereArgs: [key]);
    } else {
      await _db.insert(
        'settings',
        {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<void> clear() => _db.delete('settings');
}

class AcuityRepository {
  AcuityRepository(this._db);
  final Database _db;

  Future<void> add(AcuityResult r) => _db.insert('acuity_results', r.toRow());

  /// Du plus récent au plus ancien.
  Future<List<AcuityResult>> all() async {
    final rows = await _db.query('acuity_results', orderBy: 'taken_at DESC');
    return rows.map(AcuityResult.fromRow).toList();
  }

  Future<void> clear() => _db.delete('acuity_results');
}
