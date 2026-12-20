import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../data/app_database.dart';
import '../data/repositories.dart';
import '../domain/acuity.dart';
import '../domain/daily_metrics.dart';
import '../domain/reminder_settings.dart';
import '../domain/risk_profile.dart';
import '../platform/native_bridge.dart';
import '../research/research_service.dart';

final databaseProvider = FutureProvider<Database>((ref) => AppDatabase.open());

final profileRepositoryProvider = FutureProvider<ProfileRepository>(
  (ref) async => ProfileRepository(await ref.watch(databaseProvider.future)),
);

final metricsRepositoryProvider = FutureProvider<MetricsRepository>(
  (ref) async => MetricsRepository(await ref.watch(databaseProvider.future)),
);

/// Réponses du passeport de risque (null tant qu'il n'est pas rempli).
class RiskProfileNotifier extends AsyncNotifier<RiskAnswers?> {
  @override
  Future<RiskAnswers?> build() async {
    final repo = await ref.watch(profileRepositoryProvider.future);
    return repo.load();
  }

  Future<void> save(RiskAnswers answers) async {
    final repo = await ref.read(profileRepositoryProvider.future);
    await repo.save(answers);
    state = AsyncData(answers);
  }

  Future<void> reset() async {
    final repo = await ref.read(profileRepositoryProvider.future);
    await repo.clear();
    state = const AsyncData(null);
  }
}

final riskProfileProvider =
    AsyncNotifierProvider<RiskProfileNotifier, RiskAnswers?>(
  RiskProfileNotifier.new,
);

final riskAssessmentProvider = Provider<RiskAssessment?>((ref) {
  final answers = ref.watch(riskProfileProvider).valueOrNull;
  return answers == null ? null : assessRisk(answers);
});

/// Incrémenter cette valeur force le rechargement des mesures.
final metricsVersionProvider = StateProvider<int>((ref) => 0);

final todayMetricsProvider = FutureProvider<DailyMetrics>((ref) async {
  ref.watch(metricsVersionProvider);
  final repo = await ref.watch(metricsRepositoryProvider.future);
  return repo.forDay(DateTime.now());
});

/// Mesures des N derniers jours (7, 30…).
final lastDaysMetricsProvider =
    FutureProvider.family<List<DailyMetrics>, int>((ref, days) async {
  ref.watch(metricsVersionProvider);
  final repo = await ref.watch(metricsRepositoryProvider.future);
  return repo.lastDays(days);
});

// ---------------------------------------------------------------------------
// Étape 2 : réglages, sortie en cours, rappels, capteur de lumière.

final settingsRepositoryProvider = FutureProvider<SettingsRepository>(
  (ref) async => SettingsRepository(await ref.watch(databaseProvider.future)),
);

/// Sortie « lumière du jour » en cours : heure de début, ou null.
/// Elle est enregistrée en base pour survivre à la fermeture de l'app.
class OutdoorSessionNotifier extends AsyncNotifier<DateTime?> {
  static const _key = 'outdoor_session_start';

  /// Au-delà, on considère que l'utilisateur a oublié d'arrêter.
  static const maxSessionMinutes = 240;

  @override
  Future<DateTime?> build() async {
    final repo = await ref.watch(settingsRepositoryProvider.future);
    final raw = await repo.get(_key);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<void> start() async {
    final now = DateTime.now();
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.set(_key, now.toIso8601String());
    state = AsyncData(now);
  }

  /// Arrête la sortie et ajoute sa durée au jour. Renvoie les minutes ajoutées.
  Future<int> stop() async {
    final started = state.valueOrNull;
    final settings = await ref.read(settingsRepositoryProvider.future);
    await settings.set(_key, null);
    state = const AsyncData(null);
    if (started == null) return 0;

    final minutes = DateTime.now()
        .difference(started)
        .inMinutes
        .clamp(0, maxSessionMinutes)
        .toInt();
    if (minutes > 0) await addOutdoorMinutes(ref, minutes);
    return minutes;
  }

  Future<void> cancel() async {
    final settings = await ref.read(settingsRepositoryProvider.future);
    await settings.set(_key, null);
    state = const AsyncData(null);
  }
}

final outdoorSessionProvider =
    AsyncNotifierProvider<OutdoorSessionNotifier, DateTime?>(
  OutdoorSessionNotifier.new,
);

/// Ajoute du temps dehors à aujourd'hui.
Future<void> addOutdoorMinutes(Ref ref, int minutes) async {
  final repo = await ref.read(metricsRepositoryProvider.future);
  await repo.update(
    DateTime.now(),
    (m) => m.copyWith(outdoorMinutes: m.outdoorMinutes + minutes),
  );
  ref.read(metricsVersionProvider.notifier).state++;
}

class ReminderSettingsNotifier extends AsyncNotifier<ReminderSettings> {
  static const _key = 'reminders';

  @override
  Future<ReminderSettings> build() async {
    final repo = await ref.watch(settingsRepositoryProvider.future);
    final raw = await repo.get(_key);
    if (raw == null) return const ReminderSettings();
    return ReminderSettings.fromMap(jsonDecode(raw) as Map<String, Object?>);
  }

  Future<void> save(ReminderSettings s) async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.set(_key, jsonEncode(s.toMap()));
    state = AsyncData(s);
    await NativeBridge.scheduleReminders(s);
  }
}

final reminderSettingsProvider =
    AsyncNotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
  ReminderSettingsNotifier.new,
);

final hasLightSensorProvider =
    FutureProvider<bool>((ref) => NativeBridge.hasLightSensor());

/// Lux en direct ; le capteur s'arrête quand plus aucun écran n'écoute.
final luxProvider =
    StreamProvider.autoDispose<double>((ref) => NativeBridge.luxStream());

// ---------------------------------------------------------------------------
// Étape 3 : caméra (distance, pause vérifiée) et test d'acuité.

/// Réglage décimal enregistré dans la table settings.
class StoredDoubleNotifier extends AsyncNotifier<double?> {
  StoredDoubleNotifier(this._key);
  final String _key;

  @override
  Future<double?> build() async {
    final repo = await ref.watch(settingsRepositoryProvider.future);
    final raw = await repo.get(_key);
    return raw == null ? null : double.tryParse(raw);
  }

  Future<void> set(double? value) async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.set(_key, value?.toString());
    state = AsyncData(value);
  }
}

/// Facteur de correction des distances (calibration à 40 cm) ; null = 1.
final distanceCalibrationProvider =
    AsyncNotifierProvider<StoredDoubleNotifier, double?>(
  () => StoredDoubleNotifier('distance_calibration'),
);

/// Pixels logiques par millimètre, mesurés avec une carte bancaire ; null = estimé.
final screenPxPerMmProvider = AsyncNotifierProvider<StoredDoubleNotifier, double?>(
  () => StoredDoubleNotifier('screen_px_per_mm'),
);

final screenXdpiProvider =
    FutureProvider<double?>((ref) => NativeBridge.screenXdpi());

final acuityRepositoryProvider = FutureProvider<AcuityRepository>(
  (ref) async => AcuityRepository(await ref.watch(databaseProvider.future)),
);

/// Historique des tests, du plus récent au plus ancien.
final acuityHistoryProvider = FutureProvider<List<AcuityResult>>((ref) async {
  final repo = await ref.watch(acuityRepositoryProvider.future);
  return repo.all();
});

// ---------------------------------------------------------------------------
// Étape 4 : défis, défilement, mode Recherche.

final researchServiceProvider = FutureProvider<ResearchService>(
  (ref) async => ResearchService(await ref.watch(settingsRepositoryProvider.future)),
);

/// Participation en cours (null = pas inscrit).
final researchStateProvider = FutureProvider<ResearchState?>((ref) async {
  final service = await ref.watch(researchServiceProvider.future);
  return service.load();
});
