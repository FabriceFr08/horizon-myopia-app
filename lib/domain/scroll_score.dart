import '../l10n/tr.dart';
// Score de défilement (expérimental).
//
// Hypothèse issue du mémoire, NON démontrée : un défilement rapide et
// continu sollicite davantage l'accommodation. Ce score sert à l'explorer
// (mode Recherche) ; il n'entre pas dans le score du jour.

/// Score de 0 à 100 (100 = défilement calme). Null si trop peu de données.
///
/// 5 défilements par minute active ou moins : 100 ; 25 ou plus : 0.
/// Chaque rafale (8 défilements en 10 s) retire 1 point, 20 au maximum.
int? scrollScore({
  required int events,
  required int activeMinutes,
  required int bursts,
}) {
  if (activeMinutes < 5) return null;
  final rate = events / activeMinutes;
  final base = 100 * (1 - ((rate - 5) / 20).clamp(0.0, 1.0));
  final penalty = bursts.clamp(0, 20);
  return (base - penalty).round().clamp(0, 100).toInt();
}

String scrollScoreLabel(int score) {
  if (score >= 75) return tr('Défilement calme');
  if (score >= 45) return tr('Défilement soutenu');
  return tr('Défilement intense');
}
