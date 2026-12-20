// Mesures d'une journée et calcul du score du jour.

class DailyMetrics {
  const DailyMetrics({
    required this.day,
    this.outdoorMinutes = 0,
    this.avgDistanceCm,
    this.pausesDone = 0,
    this.pausesTarget = 8,
    this.screenMinutes = 0,
    this.nightScreenMinutes = 0,
    this.studyLux,
  });

  /// Jour concerné, à minuit heure locale.
  final DateTime day;
  final int outdoorMinutes;

  /// Distance moyenne œil-écran ; null si rien n'a été mesuré.
  final double? avgDistanceCm;
  final int pausesDone;
  final int pausesTarget;
  final int screenMinutes;

  /// Minutes d'écran allumé tard le soir (22 h – 6 h).
  final int nightScreenMinutes;

  /// Dernière mesure d'éclairage du poste d'étude ; null si aucun audit.
  final double? studyLux;

  static const int outdoorGoalMinutes = 120;
  static const double recommendedLux = 500;

  factory DailyMetrics.empty(DateTime day) => DailyMetrics(day: dayKey(day));

  /// Ramène une date à minuit (clé d'un jour).
  static DateTime dayKey(DateTime d) => DateTime(d.year, d.month, d.day);

  static String isoDay(DateTime d) {
    final k = dayKey(d);
    final m = k.month.toString().padLeft(2, '0');
    final j = k.day.toString().padLeft(2, '0');
    return '${k.year}-$m-$j';
  }

  DailyMetrics copyWith({
    int? outdoorMinutes,
    double? avgDistanceCm,
    int? pausesDone,
    int? pausesTarget,
    int? screenMinutes,
    int? nightScreenMinutes,
    double? studyLux,
  }) =>
      DailyMetrics(
        day: day,
        outdoorMinutes: outdoorMinutes ?? this.outdoorMinutes,
        avgDistanceCm: avgDistanceCm ?? this.avgDistanceCm,
        pausesDone: pausesDone ?? this.pausesDone,
        pausesTarget: pausesTarget ?? this.pausesTarget,
        screenMinutes: screenMinutes ?? this.screenMinutes,
        nightScreenMinutes: nightScreenMinutes ?? this.nightScreenMinutes,
        studyLux: studyLux ?? this.studyLux,
      );

  Map<String, Object?> toRow() => {
        'day': isoDay(day),
        'outdoor_minutes': outdoorMinutes,
        'avg_distance_cm': avgDistanceCm,
        'pauses_done': pausesDone,
        'pauses_target': pausesTarget,
        'screen_minutes': screenMinutes,
        'night_screen_minutes': nightScreenMinutes,
        'study_lux': studyLux,
      };

  factory DailyMetrics.fromRow(Map<String, Object?> r) => DailyMetrics(
        day: DateTime.parse(r['day']! as String),
        outdoorMinutes: (r['outdoor_minutes'] as int?) ?? 0,
        avgDistanceCm: (r['avg_distance_cm'] as num?)?.toDouble(),
        pausesDone: (r['pauses_done'] as int?) ?? 0,
        pausesTarget: (r['pauses_target'] as int?) ?? 8,
        screenMinutes: (r['screen_minutes'] as int?) ?? 0,
        nightScreenMinutes: (r['night_screen_minutes'] as int?) ?? 0,
        studyLux: (r['study_lux'] as num?)?.toDouble(),
      );
}

/// Score du jour, de 0 à 100.
///
/// Lumière du jour (40 %), distance de lecture (30 %) et pauses (30 %).
/// Une composante non mesurée est retirée et les poids sont recalculés.
/// L'usage nocturne retire jusqu'à 10 points.
int dailyScore(DailyMetrics m) {
  final parts = <(double, double)>[]; // (valeur entre 0 et 1, poids)

  parts.add((
    (m.outdoorMinutes / DailyMetrics.outdoorGoalMinutes).clamp(0.0, 1.0).toDouble(),
    0.4,
  ));

  final d = m.avgDistanceCm;
  if (d != null) {
    // 20 cm ou moins : 0 ; 40 cm ou plus : 1 ; linéaire entre les deux.
    parts.add((((d - 20) / 20).clamp(0.0, 1.0).toDouble(), 0.3));
  }

  if (m.pausesTarget > 0) {
    parts.add(((m.pausesDone / m.pausesTarget).clamp(0.0, 1.0).toDouble(), 0.3));
  }

  final totalWeight = parts.fold<double>(0, (s, p) => s + p.$2);
  final weighted = parts.fold<double>(0, (s, p) => s + p.$1 * p.$2);
  final base = totalWeight == 0 ? 0.0 : 100 * weighted / totalWeight;

  final nightPenalty = (m.nightScreenMinutes / 6).clamp(0.0, 10.0).toDouble();
  return (base - nightPenalty).round().clamp(0, 100).toInt();
}
