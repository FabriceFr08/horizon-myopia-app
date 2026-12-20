import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../data/repositories.dart';
import '../domain/daily_metrics.dart';
import '../domain/risk_profile.dart';
import '../platform/native_bridge.dart';

/// Mode Recherche masqué pour l'instant (fonctionnalité future).
/// Passer à true pour le réactiver, une fois l'étude validée.
const researchModeEnabled = false;

/// Adresse et clé publique du projet Supabase de l'étude, fournies au build :
/// flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_ANON_KEY');

bool get researchServerConfigured =>
    researchModeEnabled && _supabaseUrl.isNotEmpty && _supabaseKey.isNotEmpty;

/// État local de la participation (enregistré dans la table settings).
class ResearchState {
  const ResearchState({
    required this.participantId,
    required this.enrolledOn,
    this.lastUploadedDay,
  });

  /// Identifiant aléatoire, sans lien avec l'identité de la personne.
  final String participantId;
  final DateTime enrolledOn;
  final DateTime? lastUploadedDay;

  ResearchState copyWith({DateTime? lastUploadedDay}) => ResearchState(
        participantId: participantId,
        enrolledOn: enrolledOn,
        lastUploadedDay: lastUploadedDay ?? this.lastUploadedDay,
      );

  Map<String, Object?> toMap() => {
        'participantId': participantId,
        'enrolledOn': DailyMetrics.isoDay(enrolledOn),
        'lastUploadedDay':
            lastUploadedDay == null ? null : DailyMetrics.isoDay(lastUploadedDay!),
      };

  factory ResearchState.fromMap(Map<String, Object?> m) => ResearchState(
        participantId: m['participantId']! as String,
        enrolledOn: DateTime.parse(m['enrolledOn']! as String),
        lastUploadedDay: m['lastUploadedDay'] == null
            ? null
            : DateTime.parse(m['lastUploadedDay']! as String),
      );
}

class ResearchException implements Exception {
  ResearchException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// UUID v4 aléatoire.
String newParticipantId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
  final s = List.generate(16, h).join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-'
      '${s.substring(16, 20)}-${s.substring(20)}';
}

/// Envoi des agrégats journaliers vers le serveur de l'étude.
/// Rien n'est envoyé sans inscription explicite.
class ResearchService {
  ResearchService(this._settings);
  final SettingsRepository _settings;

  static const _key = 'research';
  static const appVersion = '0.4.0';

  Future<ResearchState?> load() async {
    final raw = await _settings.get(_key);
    return raw == null
        ? null
        : ResearchState.fromMap(jsonDecode(raw) as Map<String, Object?>);
  }

  Future<void> _save(ResearchState? s) =>
      _settings.set(_key, s == null ? null : jsonEncode(s.toMap()));

  /// Inscription : envoie le profil de départ (catégories du passeport).
  Future<ResearchState> enroll(RiskAnswers answers) async {
    final state = ResearchState(
      participantId: newParticipantId(),
      enrolledOn: DailyMetrics.dayKey(DateTime.now()),
    );
    await _post('/rest/v1/participants', {
      'participant_id': state.participantId,
      'enrolled_on': DailyMetrics.isoDay(state.enrolledOn),
      'age_group': answers.ageGroup.name,
      'parents_myopic': answers.parentsMyopic.name,
      'sibling_myopic': answers.siblingMyopic,
      'correction': answers.correction.name,
      'progression': answers.progression.name,
      'last_eye_exam': answers.lastEyeExam.name,
      'app_version': appVersion,
    });
    await _save(state);
    return state;
  }

  /// Envoie les journées terminées pas encore envoyées (14 jours au plus).
  /// Renvoie le nombre de journées envoyées.
  Future<int> uploadPending(MetricsRepository metrics) async {
    final state = await load();
    if (state == null || !researchServerConfigured) return 0;

    final today = DailyMetrics.dayKey(DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));
    var from = state.lastUploadedDay?.add(const Duration(days: 1)) ?? state.enrolledOn;
    final oldest = today.subtract(const Duration(days: 14));
    if (from.isBefore(oldest)) from = oldest;
    if (from.isAfter(yesterday)) return 0;

    final days = await metrics.lastDays(15);
    List<ScrollDay> scroll = const [];
    try {
      scroll = await NativeBridge.scrollStats(15);
    } catch (_) {}
    final scrollByDay = {for (final s in scroll) DailyMetrics.isoDay(s.day): s};

    final rows = <Map<String, Object?>>[];
    for (final d in days) {
      if (d.day.isBefore(from) || d.day.isAfter(yesterday)) continue;
      final s = scrollByDay[DailyMetrics.isoDay(d.day)];
      rows.add({
        'participant_id': state.participantId,
        'day': DailyMetrics.isoDay(d.day),
        'outdoor_minutes': d.outdoorMinutes,
        'avg_distance_cm': d.avgDistanceCm,
        'pauses_done': d.pausesDone,
        'screen_minutes': d.screenMinutes,
        'night_screen_minutes': d.nightScreenMinutes,
        'study_lux': d.studyLux,
        'scroll_events': s?.events,
        'scroll_active_minutes': s?.activeMinutes,
        'scroll_bursts': s?.bursts,
      });
    }
    if (rows.isEmpty) return 0;
    await _post('/rest/v1/daily_aggregates', rows,
        prefer: 'resolution=ignore-duplicates,return=minimal');
    await _save(state.copyWith(lastUploadedDay: yesterday));
    return rows.length;
  }

  /// Retrait : supprime les données envoyées sur le serveur, puis localement.
  Future<void> withdraw() async {
    final state = await load();
    if (state == null) return;
    if (researchServerConfigured) {
      await _post('/rest/v1/rpc/withdraw_participant',
          {'pid': state.participantId});
    }
    await _save(null);
  }

  Future<void> _post(String path, Object body,
      {String prefer = 'return=minimal'}) async {
    if (!researchServerConfigured) {
      throw ResearchException('Serveur de l’étude non configuré.');
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(Uri.parse('$_supabaseUrl$path'));
      req.headers
        ..set('apikey', _supabaseKey)
        ..set('Authorization', 'Bearer $_supabaseKey')
        ..set('Prefer', prefer)
        ..contentType = ContentType.json;
      req.add(utf8.encode(jsonEncode(body)));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode >= 300) {
        throw ResearchException('Erreur serveur ${res.statusCode} : $text');
      }
    } on SocketException {
      throw ResearchException('Pas de connexion Internet.');
    } finally {
      client.close();
    }
  }
}
