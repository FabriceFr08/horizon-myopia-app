import 'daily_metrics.dart';

/// Résumé d'une période (un jour, 7 jours, 30 jours…) pour le rapport.
class ReportSummary {
  const ReportSummary({
    required this.from,
    required this.to,
    required this.daysWithData,
    required this.avgScore,
    required this.avgOutdoorMinutes,
    required this.daysOutdoorGoalReached,
    required this.avgDistanceCm,
    required this.totalPauses,
    required this.avgScreenMinutes,
    required this.avgNightScreenMinutes,
    required this.lastStudyLux,
    required this.outdoorTrend,
  });

  final DateTime from;
  final DateTime to;

  /// Jours où au moins une mesure existe.
  final int daysWithData;
  final int avgScore;
  final int avgOutdoorMinutes;
  final int daysOutdoorGoalReached;
  final double? avgDistanceCm;
  final int totalPauses;
  final int avgScreenMinutes;
  final int avgNightScreenMinutes;
  final double? lastStudyLux;

  /// Évolution du temps dehors entre la 1re et la 2e moitié de la période,
  /// en minutes par jour (positif = en hausse). Null si période trop courte.
  final int? outdoorTrend;
}

bool _hasData(DailyMetrics m) =>
    m.outdoorMinutes > 0 ||
    m.avgDistanceCm != null ||
    m.pausesDone > 0 ||
    m.screenMinutes > 0 ||
    m.nightScreenMinutes > 0 ||
    m.studyLux != null;

int _avg(Iterable<int> xs) =>
    xs.isEmpty ? 0 : (xs.reduce((a, b) => a + b) / xs.length).round();

/// [days] doit être trié du plus ancien au plus récent.
ReportSummary summarize(List<DailyMetrics> days) {
  assert(days.isNotEmpty);
  final withData = days.where(_hasData).toList();

  final distances =
      withData.map((d) => d.avgDistanceCm).whereType<double>().toList();
  final luxValues =
      days.reversed.map((d) => d.studyLux).whereType<double>();

  int? trend;
  if (withData.length >= 4) {
    final half = withData.length ~/ 2;
    final first = _avg(withData.take(half).map((d) => d.outdoorMinutes));
    final second = _avg(withData.skip(half).map((d) => d.outdoorMinutes));
    trend = second - first;
  }

  return ReportSummary(
    from: days.first.day,
    to: days.last.day,
    daysWithData: withData.length,
    avgScore: _avg(withData.map(dailyScore)),
    avgOutdoorMinutes: _avg(withData.map((d) => d.outdoorMinutes)),
    daysOutdoorGoalReached: withData
        .where((d) => d.outdoorMinutes >= DailyMetrics.outdoorGoalMinutes)
        .length,
    avgDistanceCm: distances.isEmpty
        ? null
        : distances.reduce((a, b) => a + b) / distances.length,
    totalPauses: withData.fold(0, (s, d) => s + d.pausesDone),
    avgScreenMinutes: _avg(withData.map((d) => d.screenMinutes)),
    avgNightScreenMinutes: _avg(withData.map((d) => d.nightScreenMinutes)),
    lastStudyLux: luxValues.isEmpty ? null : luxValues.first,
    outdoorTrend: trend,
  );
}

String formatDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String formatMinutes(int minutes) {
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')}';
}
