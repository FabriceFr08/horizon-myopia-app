import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/acuity.dart';
import '../../domain/daily_metrics.dart';
import '../../domain/report_summary.dart';
import '../../domain/risk_profile.dart';
import '../../l10n/tr.dart';

/// Construit le rapport PDF que l'utilisateur peut partager lui-même.
///
/// Mise en page A4 avec le paquet « pdf » : en-tête, période, tableau des
/// moyennes, profil de risque, contrôles de la vue, puis un rappel que le
/// rapport n'est pas un diagnostic. Les textes passent par tr() : le PDF
/// est dans la langue choisie dans l'app.
Future<Uint8List> buildReportPdf({
  required ReportSummary summary,
  required List<DailyMetrics> days,
  required RiskAssessment? assessment,
  List<AcuityResult> acuity = const [],
}) async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Bold.ttf'));
  final theme = pw.ThemeData.withFont(base: regular, bold: bold);

  final doc = pw.Document(title: tr('Rapport Horizon'), author: tr('Horizon'));

  pw.Widget row(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Row(children: [
          pw.Expanded(child: pw.Text(label)),
          pw.Text(value, style: const pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        ]),
      );

  final period = summary.from == summary.to
      ? tr('Journée du {0}', [formatDate(summary.from)])
      : tr('Du {0} au {1}', [formatDate(summary.from), formatDate(summary.to)]);

  doc.addPage(
    pw.MultiPage(
      theme: theme,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build: (context) => [
        pw.Text(tr('Rapport Horizon'), style: const pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text(period),
        pw.Text(tr('Généré le {0}', [formatDate(DateTime.now())]), style: const pw.TextStyle(color: PdfColors.grey700)),
        pw.SizedBox(height: 16),
        if (assessment != null) ...[
          pw.Text(tr('Profil de risque : {0}', [riskLevelLabel(assessment.level)]),
              style: const pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          for (final r in assessment.reasons) pw.Bullet(text: r),
          pw.SizedBox(height: 12),
        ],
        pw.Text(tr('Habitudes visuelles'), style: const pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        row(tr('Jours avec des mesures'), '${summary.daysWithData}'),
        row(tr('Score moyen'), '${summary.avgScore} / 100'),
        row(tr('Temps dehors à la lumière du jour (moyenne)'), tr('{0} / jour', [formatMinutes(summary.avgOutdoorMinutes)])),
        row(tr('Jours avec objectif de 2 h atteint'), '${summary.daysOutdoorGoalReached}'),
        row(tr('Distance moyenne de lecture'),
            summary.avgDistanceCm == null ? tr('non mesurée') : '${summary.avgDistanceCm!.round()} cm'),
        row(tr('Pauses 20-20-20'), '${summary.totalPauses}'),
        row(tr("Temps d'écran (moyenne)"), tr('{0} / jour', [formatMinutes(summary.avgScreenMinutes)])),
        row(tr('Écran tard le soir, 22 h – 6 h (moyenne)'), tr('{0} / jour', [formatMinutes(summary.avgNightScreenMinutes)])),
        row(tr('Éclairage du poste (dernière mesure)'),
            summary.lastStudyLux == null ? tr('non mesuré') : '${summary.lastStudyLux!.round()} lux'),
        if (summary.outdoorTrend != null)
          row(tr('Évolution du temps dehors'),
              tr('{0}{1} min / jour', [summary.outdoorTrend! >= 0 ? '+' : '', summary.outdoorTrend])),
        if (acuity.isNotEmpty) ...[
          pw.SizedBox(height: 16),
          pw.Text(tr('Contrôles rapides de la vue (dépistage à 3 m)'),
              style: const pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: [tr('Date'), tr('Œil droit'), tr('Œil gauche'), tr('Distance vérifiée')],
            data: [
              for (final r in acuity.take(5))
                [
                  formatDate(r.takenAt),
                  tr('{0} (logMAR {1})', [acuityLabel(r.rightLogMar), r.rightLogMar.toStringAsFixed(1)]),
                  tr('{0} (logMAR {1})', [acuityLabel(r.leftLogMar), r.leftLogMar.toStringAsFixed(1)]),
                  r.distanceVerified ? tr('oui') : tr('non'),
                ],
            ],
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerStyle: const pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
        ],
        if (days.length > 1) ...[
          pw.SizedBox(height: 16),
          pw.Text(tr('Détail par jour'), style: const pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: [tr('Jour'), tr('Score'), tr('Dehors'), tr('Distance'), tr('Pauses'), tr('Écran'), tr('Nuit')],
            data: [
              for (final d in days)
                [
                  formatDate(d.day),
                  '${dailyScore(d)}',
                  '${d.outdoorMinutes} min',
                  d.avgDistanceCm == null ? '-' : '${d.avgDistanceCm!.round()} cm',
                  '${d.pausesDone}/${d.pausesTarget}',
                  formatMinutes(d.screenMinutes),
                  '${d.nightScreenMinutes} min',
                ],
            ],
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerStyle: const pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
        ],
        pw.SizedBox(height: 20),
        pw.Text(
          tr("Ce rapport décrit des habitudes mesurées par l'application. Il ne constitue pas un diagnostic et ne remplace pas un examen par un professionnel de la vision."),
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
        ),
      ],
    ),
  );

  return doc.save();
}
