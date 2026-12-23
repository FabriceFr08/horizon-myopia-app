import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../domain/report_summary.dart';
import '../../state/providers.dart';
import 'report_pdf.dart';
import '../../l10n/tr.dart';

/// Rapport : résumé d'une période (aujourd'hui, 7 ou 30 jours), partageable
/// en PDF à tout moment.
///
/// Le résumé (lib/domain/report_summary.dart) part des mesures quotidiennes,
/// du profil de risque et des contrôles de la vue. Le PDF est construit par
/// report_pdf.dart puis confié au partage Android : c'est l'utilisateur qui
/// choisit à qui l'envoyer.
/// Rien n'est envoyé sans le geste de l'utilisateur.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key});

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  int _days = 7;
  bool _sharing = false;

  Future<void> _share() async {
    setState(() => _sharing = true);
    try {
      final days = await ref.read(lastDaysMetricsProvider(_days).future);
      final bytes = await buildReportPdf(
        summary: summarize(days),
        days: days,
        assessment: ref.read(riskAssessmentProvider),
        acuity: await ref.read(acuityHistoryProvider.future),
      );
      final stamp = formatDate(DateTime.now()).replaceAll('/', '-');
      await Printing.sharePdf(bytes: bytes, filename: '${tr('rapport')}-horizon-$stamp.pdf');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Impossible de créer le rapport : {0}', [e]))),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final metrics = ref.watch(lastDaysMetricsProvider(_days));
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Mon rapport'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 1, label: Text(tr("Aujourd'hui"))),
              ButtonSegment(value: 7, label: Text(tr('7 jours'))),
              ButtonSegment(value: 30, label: Text(tr('30 jours'))),
            ],
            selected: {_days},
            onSelectionChanged: (s) => setState(() => _days = s.first),
          ),
          const SizedBox(height: 20),
          metrics.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text(tr('Erreur : {0}', [e])),
            data: (days) {
              final s = summarize(days);
              if (s.daysWithData == 0) {
                return Text(
                  tr("Pas encore de mesures sur cette période. Dans l'onglet Profil, vous pouvez ajouter des données de démonstration pour essayer."),
                  style: text.bodyMedium,
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _line(tr('Score moyen'), '${s.avgScore} / 100'),
                  _line(tr('Temps dehors'), tr('{0} / jour', [formatMinutes(s.avgOutdoorMinutes)])),
                  _line(tr('Objectif de 2 h atteint'), '${s.daysOutdoorGoalReached} jour(s)'),
                  _line(tr('Distance de lecture'),
                      s.avgDistanceCm == null ? tr('non mesurée') : '${s.avgDistanceCm!.round()} cm'),
                  _line(tr('Pauses 20-20-20'), '${s.totalPauses}'),
                  _line(tr("Temps d'écran"), tr('{0} / jour', [formatMinutes(s.avgScreenMinutes)])),
                  _line(tr('Écran tard le soir'), tr('{0} / jour', [formatMinutes(s.avgNightScreenMinutes)])),
                  if (s.outdoorTrend != null)
                    _line(tr('Évolution du temps dehors'),
                        tr('{0}{1} min / jour', [s.outdoorTrend! >= 0 ? '+' : '', s.outdoorTrend])),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            icon: _sharing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.share_outlined),
            label: Text(tr('Partager le rapport (PDF)')),
            onPressed: _sharing ? null : _share,
          ),
          const SizedBox(height: 8),
          Text(
            tr('Vous choisissez à qui l’envoyer : praticien, proche… Horizon n’envoie rien de lui-même.'),
            style: text.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
