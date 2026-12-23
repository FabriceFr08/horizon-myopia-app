import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/daily_metrics.dart';
import '../../domain/lighting.dart';
import '../../platform/native_bridge.dart';
import '../../state/providers.dart';
import '../../l10n/tr.dart';

/// Audit d'éclairage : mesure la lumière du coin lecture avec le capteur.
///
/// Le téléphone posé à plat, le capteur de lumière ambiante (canal natif
/// « horizon/light ») donne l'éclairement en lux. La cible pour lire est de
/// 500 lux, valeur courante des recommandations pour le travail de près.
/// La mesure enregistrée compte pour le défi « Coin lecture éclairé ».
/// Un capteur de téléphone n'est pas un luxmètre : c'est un ordre de grandeur.
class LightingAuditScreen extends ConsumerStatefulWidget {
  const LightingAuditScreen({super.key});

  @override
  ConsumerState<LightingAuditScreen> createState() =>
      _LightingAuditScreenState();
}

class _LightingAuditScreenState extends ConsumerState<LightingAuditScreen> {
  static const _window = 10; // moyenne glissante sur 10 mesures
  final _samples = <double>[];
  StreamSubscription<double>? _sub;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sub = NativeBridge.luxStream().listen(
      (lux) => setState(() {
        _samples.add(lux);
        if (_samples.length > _window) _samples.removeAt(0);
      }),
      onError: (Object e) => setState(() => _error = '$e'),
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  double? get _average => _samples.isEmpty
      ? null
      : _samples.reduce((a, b) => a + b) / _samples.length;

  Future<void> _save(double lux) async {
    final repo = await ref.read(metricsRepositoryProvider.future);
    await repo.update(DateTime.now(), (m) => m.copyWith(studyLux: lux));
    ref.read(metricsVersionProvider.notifier).state++;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Mesure enregistrée : {0} lux', [lux.round()]))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hasSensor = ref.watch(hasLightSensorProvider).valueOrNull;
    final saved = ref.watch(todayMetricsProvider).valueOrNull?.studyLux;
    final avg = _average;
    final level = avg == null ? null : classifyLux(avg);

    if (hasSensor == false || _error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(tr("Audit d'éclairage"))),
        body: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            tr('Ce téléphone ne dispose pas de capteur de lumière ambiante, la mesure n’est donc pas possible.'),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(tr("Audit d'éclairage"))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(tr('Comment mesurer'), style: text.titleMedium),
          const SizedBox(height: 8),
          Text(
            tr('1. Pose le téléphone à plat, écran vers le haut, là où tu lis ou travailles.\n2. Allume l’éclairage que tu utilises d’habitude.\n3. Ne cache pas le haut de l’écran (le capteur s’y trouve) et attends quelques secondes.'),
          ),
          const SizedBox(height: 32),
          Center(
            child: Text(
              avg == null ? '…' : '${avg.round()} lux',
              style: text.displayMedium,
            ),
          ),
          if (level != null) ...[
            const SizedBox(height: 8),
            Center(
              child: Chip(label: Text(lightLevelLabel(level))),
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: (avg! / DailyMetrics.recommendedLux).clamp(0.0, 1.0).toDouble(),
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
            ),
            const SizedBox(height: 4),
            Text(
              tr('Cible pour lire : {0} lux', [DailyMetrics.recommendedLux.round()]),
              style: text.bodySmall,
            ),
            const SizedBox(height: 16),
            Text(studyLightAdvice(level), style: text.bodyLarge),
          ],
          const SizedBox(height: 32),
          FilledButton.icon(
            icon: const Icon(Icons.save_outlined),
            label: Text(tr('Enregistrer cette mesure')),
            onPressed: avg == null || _samples.length < 5
                ? null
                : () => _save(avg),
          ),
          if (saved != null) ...[
            const SizedBox(height: 8),
            Text(
              tr('Dernière mesure du jour : {0} lux', [saved.round()]),
              textAlign: TextAlign.center,
              style: text.bodySmall,
            ),
          ],
          const SizedBox(height: 24),
          Text(
            tr('Le capteur d’un téléphone donne un ordre de grandeur, pas une mesure de laboratoire.'),
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}
