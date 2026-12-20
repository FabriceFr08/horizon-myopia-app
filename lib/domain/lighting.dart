import '../l10n/tr.dart';
// Interprétation des mesures de lumière (en lux).

enum LightLevel { veryLow, low, fair, good, daylight }

/// Au-delà de ce seuil, on est très probablement dehors
/// (même à l'ombre, la lumière extérieure dépasse en général 1 000 lux).
const double outdoorLuxThreshold = 1000;

LightLevel classifyLux(double lux) {
  if (lux < 100) return LightLevel.veryLow;
  if (lux < 300) return LightLevel.low;
  if (lux < 500) return LightLevel.fair;
  if (lux < outdoorLuxThreshold) return LightLevel.good;
  return LightLevel.daylight;
}

String lightLevelLabel(LightLevel l) => switch (l) {
      LightLevel.veryLow => tr('Très faible'),
      LightLevel.low => tr('Insuffisant'),
      LightLevel.fair => tr('Moyen'),
      LightLevel.good => tr('Bon'),
      LightLevel.daylight => tr('Très lumineux'),
    };

/// Conseil pour un poste de lecture ou d'étude (cible : 500 lux).
String studyLightAdvice(LightLevel l) => switch (l) {
      LightLevel.veryLow =>
        tr('Beaucoup trop sombre pour lire. Allume une lampe de bureau en plus du plafonnier.'),
      LightLevel.low =>
        tr('Trop sombre pour lire longtemps. Ajoute une lampe orientée vers ta feuille ou ton livre.'),
      LightLevel.fair =>
        tr('Presque suffisant. Rapproche la lampe ou installe-toi plus près de la fenêtre.'),
      LightLevel.good => tr('Bon éclairage pour lire et travailler.'),
      LightLevel.daylight =>
        tr('Très lumineux. Évite seulement le soleil direct sur la page ou l’écran.'),
    };
