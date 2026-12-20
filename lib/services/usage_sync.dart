import '../data/repositories.dart';
import '../platform/native_bridge.dart';

/// Copie le temps d'écran mesuré par Android dans les mesures du jour.
/// Renvoie false si l'utilisateur n'a pas autorisé l'accès.
Future<bool> syncScreenUsage(MetricsRepository repo, {int days = 7}) async {
  if (!await NativeBridge.hasUsageAccess()) return false;
  final usage = await NativeBridge.screenUsage(days);
  for (final u in usage) {
    if (u.screenMinutes == 0 && u.nightMinutes == 0) continue;
    await repo.update(
      u.day,
      (m) => m.copyWith(
        screenMinutes: u.screenMinutes,
        nightScreenMinutes: u.nightMinutes,
      ),
    );
  }
  return true;
}
