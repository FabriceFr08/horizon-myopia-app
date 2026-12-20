import 'package:flutter_test/flutter_test.dart';
import 'package:horizon/domain/challenges.dart';
import 'package:horizon/domain/daily_metrics.dart';
import 'package:horizon/domain/scroll_score.dart';
import 'package:horizon/research/research_service.dart';

void main() {
  group('Score de défilement', () {
    test('pas assez de données', () {
      expect(scrollScore(events: 10, activeMinutes: 2, bursts: 0), isNull);
    });
    test('calme et intense', () {
      expect(scrollScore(events: 100, activeMinutes: 30, bursts: 0), 100);
      expect(scrollScore(events: 900, activeMinutes: 30, bursts: 0), 0);
      expect(scrollScore(events: 450, activeMinutes: 30, bursts: 5), 45);
    });
  });

  group('Défis', () {
    test('le lundi de la semaine', () {
      expect(weekStart(DateTime(2026, 12, 10)), DateTime(2026, 12, 7));
      expect(weekStart(DateTime(2026, 12, 7)), DateTime(2026, 12, 7));
    });

    test('progression calculée depuis les mesures', () {
      final week = [
        for (var i = 0; i < 5; i++)
          DailyMetrics(
            day: DateTime(2026, 12, 7 + i),
            outdoorMinutes: i < 4 ? 130 : 10,
            pausesDone: 6,
            screenMinutes: 200,
            nightScreenMinutes: i.isEven ? 5 : 40,
            avgDistanceCm: 36,
            studyLux: i == 2 ? 520 : null,
          ),
      ];
      final c = {for (final x in weeklyChallenges(week)) x.id: x};
      expect(c['outdoor']!.progress, 4);
      expect(c['outdoor']!.done, isTrue);
      expect(c['pauses']!.progress, 30);
      expect(c['evenings']!.progress, 3);
      expect(c['distance']!.done, isTrue);
      expect(c['light']!.done, isTrue);
    });
  });

  group('Mode Recherche', () {
    test('identifiant aléatoire au format UUID v4', () {
      final id = newParticipantId();
      expect(
        RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')
            .hasMatch(id),
        isTrue,
      );
      expect(newParticipantId(), isNot(id));
    });

    test('aller-retour de l’état local', () {
      final s = ResearchState(
        participantId: newParticipantId(),
        enrolledOn: DateTime(2026, 12, 1),
        lastUploadedDay: DateTime(2026, 12, 6),
      );
      final back = ResearchState.fromMap(s.toMap());
      expect(back.toMap(), s.toMap());
    });

    test('sans configuration, le serveur est désactivé', () {
      expect(researchServerConfigured, isFalse);
    });
  });
}
