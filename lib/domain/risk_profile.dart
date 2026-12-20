import '../l10n/tr.dart';
// Passeport de risque : réponses au questionnaire initial et calcul du profil.
//
// IMPORTANT : ce n'est pas un diagnostic. Les points et les seuils ci-dessous
// sont provisoires ; ils devront être validés avec des professionnels de la
// vision avant toute publication.

enum AgeGroup { under12, from12to17, from18to25, from26to40, over40 }

enum ParentsMyopic { none, one, both, unknown }

enum Correction { none, glasses, contacts, both }

enum Progression { stable, slight, notable, unknown }

enum LastEyeExam { lessThanOneYear, oneToTwoYears, moreThanTwoYears, never }

enum RiskLevel { low, moderate, high }

class RiskAnswers {
  const RiskAnswers({
    required this.ageGroup,
    required this.parentsMyopic,
    required this.siblingMyopic,
    required this.correction,
    required this.progression,
    required this.lastEyeExam,
  });

  final AgeGroup ageGroup;
  final ParentsMyopic parentsMyopic;
  final bool siblingMyopic;
  final Correction correction;

  /// Évolution de la correction sur les deux dernières années
  /// (sans objet si pas de correction).
  final Progression progression;
  final LastEyeExam lastEyeExam;

  bool get isMinor =>
      ageGroup == AgeGroup.under12 || ageGroup == AgeGroup.from12to17;

  Map<String, Object?> toMap() => {
        'ageGroup': ageGroup.name,
        'parentsMyopic': parentsMyopic.name,
        'siblingMyopic': siblingMyopic,
        'correction': correction.name,
        'progression': progression.name,
        'lastEyeExam': lastEyeExam.name,
      };

  factory RiskAnswers.fromMap(Map<String, Object?> map) => RiskAnswers(
        ageGroup: AgeGroup.values.byName(map['ageGroup']! as String),
        parentsMyopic:
            ParentsMyopic.values.byName(map['parentsMyopic']! as String),
        siblingMyopic: map['siblingMyopic']! as bool,
        correction: Correction.values.byName(map['correction']! as String),
        progression: Progression.values.byName(map['progression']! as String),
        lastEyeExam: LastEyeExam.values.byName(map['lastEyeExam']! as String),
      );
}

class RiskAssessment {
  const RiskAssessment({
    required this.score,
    required this.level,
    required this.reasons,
    required this.acuityTestIntervalDays,
    required this.suggestConsultation,
  });

  final int score;
  final RiskLevel level;

  /// Explications lisibles, affichées à l'utilisateur.
  final List<String> reasons;

  /// Fréquence conseillée du test d'acuité dans l'app.
  final int acuityTestIntervalDays;

  /// Vrai si l'app doit inviter à consulter un professionnel.
  final bool suggestConsultation;
}

RiskAssessment assessRisk(RiskAnswers a) {
  var score = 0;
  final reasons = <String>[];

  switch (a.parentsMyopic) {
    case ParentsMyopic.both:
      score += 3;
      reasons.add(tr('Vos deux parents sont myopes.'));
    case ParentsMyopic.one:
      score += 2;
      reasons.add(tr('Un de vos parents est myope.'));
    case ParentsMyopic.none:
    case ParentsMyopic.unknown:
      break;
  }

  if (a.siblingMyopic) {
    score += 1;
    reasons.add(tr('Un frère ou une sœur est myope.'));
  }

  if (a.correction != Correction.none) {
    switch (a.progression) {
      case Progression.notable:
        score += 2;
        reasons.add(tr('Votre correction a nettement changé ces deux dernières années.'));
      case Progression.slight:
        score += 1;
        reasons.add(tr('Votre correction a un peu changé ces deux dernières années.'));
      case Progression.stable:
      case Progression.unknown:
        break;
    }
  }

  // La prévention agit le plus pendant l'enfance et l'adolescence.
  if (a.isMinor) {
    score += 1;
    reasons.add(tr("Avant 18 ans, l'œil grandit encore : la prévention compte beaucoup."));
  }

  final neverOrLongAgo = a.lastEyeExam == LastEyeExam.never ||
      a.lastEyeExam == LastEyeExam.moreThanTwoYears;
  if (neverOrLongAgo) {
    reasons.add(tr('Votre dernier contrôle de la vue date de plus de deux ans, ou n’a jamais eu lieu.'));
  }

  final level = score >= 4
      ? RiskLevel.high
      : score >= 2
          ? RiskLevel.moderate
          : RiskLevel.low;

  final interval = switch (level) {
    RiskLevel.high => 60,
    RiskLevel.moderate => 90,
    RiskLevel.low => 180,
  };

  return RiskAssessment(
    score: score,
    level: level,
    reasons: reasons,
    acuityTestIntervalDays: interval,
    suggestConsultation: neverOrLongAgo || level == RiskLevel.high,
  );
}

String riskLevelLabel(RiskLevel level) => switch (level) {
      RiskLevel.low => tr('Faible'),
      RiskLevel.moderate => tr('Modéré'),
      RiskLevel.high => tr('Élevé'),
    };
