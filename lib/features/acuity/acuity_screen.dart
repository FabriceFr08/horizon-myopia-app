import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/acuity.dart';
import '../../domain/report_summary.dart';
import '../../state/providers.dart';
import 'acuity_test_screen.dart';
import 'screen_calibration_screen.dart';
import '../../l10n/tr.dart';

/// Test d'acuité : présentation, historique, lancement.
class AcuityScreen extends ConsumerWidget {
  const AcuityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final history = ref.watch(acuityHistoryProvider).valueOrNull ?? const [];
    final screenCalibrated = ref.watch(screenPxPerMmProvider).valueOrNull != null;
    final interval = ref.watch(riskAssessmentProvider)?.acuityTestIntervalDays;

    return Scaffold(
      appBar: AppBar(title: Text(tr("Test d'acuité visuelle"))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            tr('Un dépistage de la vision de loin, œil par œil, à 3 mètres. Il aide à repérer un changement entre deux visites, mais ne remplace pas un examen par un professionnel de la vision.'),
            style: text.bodyMedium,
          ),
          if (interval != null) ...[
            const SizedBox(height: 8),
            Text(tr('Conseillé tous les {0} jours pour ton profil.', [interval]),
                style: text.bodySmall),
          ],
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: Icon(screenCalibrated ? Icons.check_circle : Icons.credit_card),
              title: Text(tr('Taille de l’écran')),
              subtitle: Text(screenCalibrated
                  ? tr('Calibrée. Tu peux la refaire si tu changes de téléphone.')
                  : tr('À calibrer une fois avec une carte bancaire, pour des « E » à la bonne taille.')),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ScreenCalibrationScreen()),
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.visibility),
            label: Text(tr('Commencer un test')),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AcuityTestScreen()),
            ),
          ),
          const SizedBox(height: 24),
          Text(tr('Mes résultats'), style: text.titleMedium),
          const SizedBox(height: 8),
          if (history.isEmpty)
            Text(tr('Aucun test pour l’instant.'))
          else
            for (final r in history)
              Card(
                child: ListTile(
                  title: Text(formatDate(r.takenAt)),
                  subtitle: Text(
                    tr('Œil droit : {0}   ·   Œil gauche : {1}', [acuityLabel(r.rightLogMar), acuityLabel(r.leftLogMar)]) +
                        (r.distanceVerified ? '' : '\n${tr('Distance non vérifiée par la caméra')}'),
                  ),
                  trailing: acuitySuggestsConsultation(r.rightLogMar, r.leftLogMar)
                      ? Icon(Icons.info_outline,
                          color: Theme.of(context).colorScheme.error)
                      : null,
                ),
              ),
        ],
      ),
    );
  }
}
