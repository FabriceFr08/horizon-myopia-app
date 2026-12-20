import 'dart:convert';

import '../data/repositories.dart';
import '../domain/daily_metrics.dart';

/// Ajoute une séance de mesure de distance à la moyenne du jour,
/// pondérée par sa durée. Renvoie la nouvelle moyenne du jour.
Future<double> addDistanceSession({
  required SettingsRepository settings,
  required MetricsRepository metrics,
  required double avgCm,
  required int seconds,
}) async {
  final now = DateTime.now();
  final key = 'dist:${DailyMetrics.isoDay(now)}';
  final raw = await settings.get(key);
  var sum = 0.0;
  var n = 0;
  if (raw != null) {
    final m = jsonDecode(raw) as Map<String, Object?>;
    sum = (m['sum'] as num?)?.toDouble() ?? 0;
    n = (m['n'] as num?)?.toInt() ?? 0;
  }
  sum += avgCm * seconds;
  n += seconds;
  await settings.set(key, jsonEncode({'sum': sum, 'n': n}));
  final dayAvg = sum / n;
  await metrics.update(now, (m) => m.copyWith(avgDistanceCm: dayAvg));
  return dayAvg;
}
