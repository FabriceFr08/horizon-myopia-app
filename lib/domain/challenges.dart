import 'daily_metrics.dart';
import '../l10n/tr.dart';

/// Un défi de la semaine (du lundi au dimanche).
class Challenge {
  const Challenge({
    required this.id,
    required this.title,
    required this.description,
    required this.target,
    required this.progress,
    required this.unit,
  });

  final String id;
  final String title;
  final String description;
  final int target;
  final int progress;
  final String unit;

  bool get done => progress >= target;
  double get ratio => target == 0 ? 1 : (progress / target).clamp(0.0, 1.0).toDouble();
}

/// Lundi de la semaine de [d], à minuit.
DateTime weekStart(DateTime d) {
  final k = DailyMetrics.dayKey(d);
  return k.subtract(Duration(days: k.weekday - 1));
}

/// Calcule les défis à partir des jours de la semaine (au plus 7).
List<Challenge> weeklyChallenges(List<DailyMetrics> week) {
  final daysOutdoor =
      week.where((d) => d.outdoorMinutes >= DailyMetrics.outdoorGoalMinutes).length;
  final pauses = week.fold<int>(0, (s, d) => s + d.pausesDone);
  final calmEvenings = week
      .where((d) => d.screenMinutes > 0 && d.nightScreenMinutes < 15)
      .length;
  final goodDistance = week
      .where((d) => d.avgDistanceCm != null && d.avgDistanceCm! >= 35)
      .length;
  final goodLight =
      week.any((d) => d.studyLux != null && d.studyLux! >= DailyMetrics.recommendedLux);

  return [
    Challenge(
      id: 'outdoor',
      title: tr('Lumière du jour'),
      description: tr('2 h dehors, 4 jours dans la semaine'),
      target: 4,
      progress: daysOutdoor,
      unit: tr('jours'),
    ),
    Challenge(
      id: 'pauses',
      title: tr('Pauses 20-20-20'),
      description: tr('30 pauses dans la semaine'),
      target: 30,
      progress: pauses,
      unit: tr('pauses'),
    ),
    Challenge(
      id: 'evenings',
      title: tr('Soirées calmes'),
      description: tr('4 soirs avec moins de 15 min d’écran après 22 h'),
      target: 4,
      progress: calmEvenings,
      unit: tr('soirs'),
    ),
    Challenge(
      id: 'distance',
      title: tr('Bonne distance'),
      description: tr('3 jours avec une distance moyenne d’au moins 35 cm'),
      target: 3,
      progress: goodDistance,
      unit: tr('jours'),
    ),
    Challenge(
      id: 'light',
      title: tr('Coin lecture éclairé'),
      description: tr('Un audit d’éclairage à 500 lux ou plus'),
      target: 1,
      progress: goodLight ? 1 : 0,
      unit: tr('audit'),
    ),
  ];
}

/// Découpe une liste de jours (du plus ancien au plus récent) en semaines
/// complètes du lundi au dimanche, et compte les défis réussis par semaine.
List<(DateTime, int)> pastWeeksDone(List<DailyMetrics> days) {
  final byWeek = <DateTime, List<DailyMetrics>>{};
  for (final d in days) {
    byWeek.putIfAbsent(weekStart(d.day), () => []).add(d);
  }
  final current = weekStart(DateTime.now());
  final weeks = byWeek.keys.where((w) => w.isBefore(current)).toList()..sort();
  return [
    for (final w in weeks.reversed)
      (w, weeklyChallenges(byWeek[w]!).where((c) => c.done).length),
  ];
}
