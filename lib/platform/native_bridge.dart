import 'package:flutter/services.dart';

import '../domain/reminder_settings.dart';
import '../l10n/tr.dart';

/// Temps d'écran d'une journée, mesuré par Android.
class ScreenUsageDay {
  const ScreenUsageDay({
    required this.day,
    required this.screenMinutes,
    required this.nightMinutes,
  });

  final DateTime day;
  final int screenMinutes;
  final int nightMinutes;
}

/// Optique de la caméra avant (pour estimer une distance).
class CameraOptics {
  const CameraOptics({required this.focalMm, required this.sensorLongSideMm});
  final double focalMm;
  final double sensorLongSideMm;
}

/// Compteurs de défilement d'une journée (service expérimental).
class ScrollDay {
  const ScrollDay({
    required this.day,
    required this.events,
    required this.activeMinutes,
    required this.bursts,
  });

  final DateTime day;
  final int events;
  final int activeMinutes;
  final int bursts;
}

/// Pont vers le code Android natif (HorizonActivity.kt).
class NativeBridge {
  NativeBridge._();

  static const _channel = MethodChannel('horizon/native');
  static const _light = EventChannel('horizon/light');

  /// Plage horaire considérée comme « tard le soir ».
  static const nightStartHour = 22;
  static const nightEndHour = 6;

  static Future<bool> hasLightSensor() async =>
      await _channel.invokeMethod<bool>('hasLightSensor') ?? false;

  /// Éclairement ambiant en lux, plusieurs fois par seconde.
  static Stream<double> luxStream() =>
      _light.receiveBroadcastStream().map((e) => (e as num).toDouble());

  static Future<bool> hasUsageAccess() async =>
      await _channel.invokeMethod<bool>('hasUsageAccess') ?? false;

  static Future<void> openUsageAccessSettings() =>
      _channel.invokeMethod<void>('openUsageAccessSettings');

  static Future<List<ScreenUsageDay>> screenUsage(int days) async {
    final raw = await _channel.invokeListMethod<Map<Object?, Object?>>(
          'screenUsage',
          {
            'days': days,
            'nightStartHour': nightStartHour,
            'nightEndHour': nightEndHour,
          },
        ) ??
        const [];
    return [
      for (final r in raw)
        ScreenUsageDay(
          day: DateTime.parse(r['day']! as String),
          screenMinutes: (r['screenMinutes']! as num).toInt(),
          nightMinutes: (r['nightMinutes']! as num).toInt(),
        ),
    ];
  }

  static Future<bool> notificationsEnabled() async =>
      await _channel.invokeMethod<bool>('notificationsEnabled') ?? false;

  /// Affiche la demande d'autorisation (Android 13+). Renvoie true si accordée.
  static Future<bool> requestNotificationPermission() async =>
      await _channel.invokeMethod<bool>('requestNotificationPermission') ?? false;

  /// Programme les rappels. Les textes sont envoyés dans la langue de l'app.
  static Future<void> scheduleReminders(ReminderSettings s) =>
      _channel.invokeMethod<void>('scheduleReminders', {
        ...s.toMap(),
        'texts': {
          'channel': tr('Rappels Horizon'),
          'pauseTitle': tr('Pause 20-20-20'),
          'pauseBody': tr('Regarde un point situé à au moins 6 mètres pendant 20 secondes.'),
          'pauseAction': tr('C’est fait'),
          'outdoorTitle': tr('Lumière du jour'),
          // {0} : minutes manquantes, remplacé par Android.
          'outdoorBody': tr('Il te manque {0} min dehors aujourd’hui. Même une courte sortie compte.'),
          'nightTitle': tr('Mode soirée'),
          'nightBody': tr('Baisse la luminosité, garde une lampe allumée et éloigne l’écran avant de dormir.'),
          'testBody': tr('Les rappels fonctionnent.'),
        },
      });

  static Future<void> showTestNotification() =>
      _channel.invokeMethod<void>('showTestNotification');

  /// Densité physique de l'écran (points par pouce).
  static Future<double?> screenXdpi() async {
    final m = await _channel.invokeMapMethod<String, Object?>('screenDpi');
    final x = m?['xdpi'];
    return x is num && x > 0 ? x.toDouble() : null;
  }

  static Future<CameraOptics?> frontCameraOptics() async {
    final m = await _channel.invokeMapMethod<String, Object?>('frontCameraOptics');
    if (m == null) return null;
    final f = (m['focalMm'] as num?)?.toDouble();
    final w = (m['sensorWidthMm'] as num?)?.toDouble();
    final h = (m['sensorHeightMm'] as num?)?.toDouble();
    if (f == null || w == null || h == null) return null;
    return CameraOptics(focalMm: f, sensorLongSideMm: w > h ? w : h);
  }

  static Future<bool> scrollMonitorEnabled() async =>
      await _channel.invokeMethod<bool>('scrollMonitorEnabled') ?? false;

  static Future<void> openAccessibilitySettings() =>
      _channel.invokeMethod<void>('openAccessibilitySettings');

  /// Les [days] derniers jours, du plus ancien au plus récent.
  static Future<List<ScrollDay>> scrollStats(int days) async {
    final raw = await _channel.invokeListMethod<Map<Object?, Object?>>(
          'scrollStats',
          {'days': days},
        ) ??
        const [];
    return [
      for (final r in raw)
        ScrollDay(
          day: DateTime.parse(r['day']! as String),
          events: (r['events']! as num).toInt(),
          activeMinutes: (r['activeMinutes']! as num).toInt(),
          bursts: (r['bursts']! as num).toInt(),
        ),
    ];
  }

  static Future<void> clearScrollStats() =>
      _channel.invokeMethod<void>('clearScrollStats');
}
