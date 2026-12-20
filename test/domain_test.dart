import 'package:flutter_test/flutter_test.dart';
import 'package:horizon/domain/daily_metrics.dart';
import 'package:horizon/domain/report_summary.dart';
import 'package:horizon/domain/risk_profile.dart';

RiskAnswers answers({
  AgeGroup age = AgeGroup.from18to25,
  ParentsMyopic parents = ParentsMyopic.none,
  bool sibling = false,
  Correction correction = Correction.none,
  Progression progression = Progression.unknown,
  LastEyeExam exam = LastEyeExam.lessThanOneYear,
}) =>
    RiskAnswers(
      ageGroup: age,
      parentsMyopic: parents,
      siblingMyopic: sibling,
      correction: correction,
      progression: progression,
      lastEyeExam: exam,
    );

void main() {
  group('Passeport de risque', () {
    test('aucun facteur : risque faible, pas de consultation conseillée', () {
      final r = assessRisk(answers());
      expect(r.level, RiskLevel.low);
      expect(r.suggestConsultation, isFalse);
      expect(r.acuityTestIntervalDays, 180);
    });

    test('deux parents myopes et correction qui évolue : risque élevé', () {
      final r = assessRisk(answers(
        parents: ParentsMyopic.both,
        correction: Correction.glasses,
        progression: Progression.notable,
      ));
      expect(r.level, RiskLevel.high);
      expect(r.suggestConsultation, isTrue);
    });

    test("l'évolution est ignorée sans correction", () {
      final r = assessRisk(answers(progression: Progression.notable));
      expect(r.score, 0);
    });

    test('jamais consulté : consultation conseillée même si risque faible', () {
      final r = assessRisk(answers(exam: LastEyeExam.never));
      expect(r.level, RiskLevel.low);
      expect(r.suggestConsultation, isTrue);
    });

    test('aller-retour en Map', () {
      final a = answers(parents: ParentsMyopic.one, sibling: true);
      final b = RiskAnswers.fromMap(a.toMap());
      expect(b.toMap(), a.toMap());
    });
  });

  group('Score du jour', () {
    final day = DateTime(2026, 12, 6);

    test('journée vide : 0', () {
      expect(dailyScore(DailyMetrics.empty(day)), 0);
    });

    test('journée parfaite : 100', () {
      final m = DailyMetrics(
        day: day,
        outdoorMinutes: 150,
        avgDistanceCm: 45,
        pausesDone: 8,
      );
      expect(dailyScore(m), 100);
    });

    test("l'usage nocturne retire au plus 10 points", () {
      final m = DailyMetrics(
        day: day,
        outdoorMinutes: 150,
        avgDistanceCm: 45,
        pausesDone: 8,
        nightScreenMinutes: 600,
      );
      expect(dailyScore(m), 90);
    });

    test('distance non mesurée : les poids sont recalculés', () {
      final m = DailyMetrics(day: day, outdoorMinutes: 120, pausesDone: 8);
      expect(dailyScore(m), 100);
    });
  });

  group('Résumé du rapport', () {
    test('moyennes calculées sur les seuls jours avec des mesures', () {
      final days = [
        DailyMetrics.empty(DateTime(2026, 12, 1)),
        DailyMetrics(day: DateTime(2026, 12, 2), outdoorMinutes: 60),
        DailyMetrics(day: DateTime(2026, 12, 3), outdoorMinutes: 120),
      ];
      final s = summarize(days);
      expect(s.daysWithData, 2);
      expect(s.avgOutdoorMinutes, 90);
      expect(s.daysOutdoorGoalReached, 1);
      expect(s.avgDistanceCm, isNull);
    });
  });

  test('format des minutes', () {
    expect(formatMinutes(45), '45 min');
    expect(formatMinutes(120), '2 h');
    expect(formatMinutes(135), '2 h 15');
  });
}
