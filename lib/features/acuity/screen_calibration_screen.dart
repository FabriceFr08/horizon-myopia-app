import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import 'acuity_common.dart';
import '../../l10n/tr.dart';

/// Calibration de la taille de l'écran avec une carte au format bancaire
/// (85,6 mm de large) : indispensable pour que les « E » aient la bonne taille.
class ScreenCalibrationScreen extends ConsumerStatefulWidget {
  const ScreenCalibrationScreen({super.key});

  @override
  ConsumerState<ScreenCalibrationScreen> createState() =>
      _ScreenCalibrationScreenState();
}

class _ScreenCalibrationScreenState
    extends ConsumerState<ScreenCalibrationScreen> {
  static const cardWidthMm = 85.6;
  static const cardHeightMm = 53.98;
  double? _width;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final maxWidth = MediaQuery.sizeOf(context).width - 16;
    final estimated = cardWidthMm * logicalPxPerMm(ref, context);
    final width = (_width ?? estimated).clamp(100.0, maxWidth).toDouble();

    return Scaffold(
      appBar: AppBar(title: Text(tr('Taille de l’écran'))),
      body: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              tr('Pose une carte au format carte bancaire (carte de fidélité, de transport…) sur le rectangle, coin contre coin, et règle le curseur jusqu’à ce que le rectangle ait exactement la largeur de la carte.'),
              style: text.bodyMedium,
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: width,
              height: width * cardHeightMm / cardWidthMm,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                border: Border.all(width: 2),
                borderRadius: BorderRadius.circular(width * 3 / cardWidthMm),
              ),
            ),
          ),
          Slider(
            min: 100,
            max: maxWidth,
            value: width,
            onChanged: (v) => setState(() => _width = v),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: FilledButton(
              onPressed: () async {
                await ref
                    .read(screenPxPerMmProvider.notifier)
                    .set(width / cardWidthMm);
                if (context.mounted) Navigator.of(context).pop();
              },
              child: Text(tr('Enregistrer')),
            ),
          ),
        ],
      ),
    );
  }
}
