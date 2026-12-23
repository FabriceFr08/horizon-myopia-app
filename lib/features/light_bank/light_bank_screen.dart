import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/brand.dart';
import '../../domain/daily_metrics.dart';
import '../../domain/lighting.dart';
import '../../domain/report_summary.dart';
import '../../state/providers.dart';
import '../../l10n/tr.dart';

/// Banque de lumière : le temps passé dehors, à la lumière du jour.
///
/// L'objectif est de 2 h par jour, le facteur protecteur contre la myopie le
/// mieux documenté. Deux façons de compter : « Je sors » lance un chrono
/// (qui continue app fermée, voir outdoorSessionProvider), ou l'ajout d'une
/// sortie déjà faite (+10, +20, +30, +60 min). Le total est enregistré dans
/// les mesures du jour (metricsRepository). Le capteur de lumière, s'il
/// existe, indique en direct si l'on est vraiment dehors (plus de 1 000 lux).
class LightBankScreen extends ConsumerStatefulWidget {
  const LightBankScreen({super.key});

  @override
  ConsumerState<LightBankScreen> createState() => _LightBankScreenState();
}

class _LightBankScreenState extends ConsumerState<LightBankScreen> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Rafraîchit la durée de la sortie en cours.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _addMinutes(int minutes) async {
    final repo = await ref.read(metricsRepositoryProvider.future);
    await repo.update(
      DateTime.now(),
      (m) => m.copyWith(outdoorMinutes: m.outdoorMinutes + minutes),
    );
    ref.read(metricsVersionProvider.notifier).state++;
    _snack(tr('+{0} min ajoutées', [minutes]));
  }

  Future<void> _stop() async {
    final added = await ref.read(outdoorSessionProvider.notifier).stop();
    _snack(added > 0
        ? tr('Sortie terminée : +{0}', [formatMinutes(added)])
        : tr('Sortie trop courte pour être comptée'));
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final today = ref.watch(todayMetricsProvider).valueOrNull;
    final session = ref.watch(outdoorSessionProvider).valueOrNull;
    final week = ref.watch(lastDaysMetricsProvider(7)).valueOrNull;
    final hasSensor = ref.watch(hasLightSensorProvider).valueOrNull ?? false;

    final minutes = today?.outdoorMinutes ?? 0;
    const goal = DailyMetrics.outdoorGoalMinutes;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Banque de lumière'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(tr('Aujourd’hui'), style: text.titleMedium),
          const SizedBox(height: 8),
          Text('${formatMinutes(minutes)} / ${formatMinutes(goal)}',
              style: text.headlineMedium),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: (minutes / goal).clamp(0.0, 1.0).toDouble(),
            minHeight: 10,
            borderRadius: BorderRadius.circular(5),
            color: Brand.light,
            backgroundColor: Brand.light.withValues(alpha: 0.15),
          ),
          const SizedBox(height: 24),
          if (session == null)
            FilledButton.icon(
              icon: const Icon(Icons.directions_walk),
              label: Text(tr('Je sors')),
              onPressed: () =>
                  ref.read(outdoorSessionProvider.notifier).start(),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tr('Sortie en cours depuis {0}', [formatMinutes(DateTime.now().difference(session).inMinutes)]),
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                        tr('Tu peux fermer l’app : la sortie continue de compter.')),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      icon: const Icon(Icons.home_outlined),
                      label: Text(tr('Je suis rentré(e)')),
                      onPressed: _stop,
                    ),
                    TextButton(
                      onPressed: () =>
                          ref.read(outdoorSessionProvider.notifier).cancel(),
                      child: Text(tr('Annuler cette sortie')),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(tr('Ajouter une sortie déjà faite'), style: text.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final m in const [10, 20, 30, 60])
                ActionChip(
                  label: Text(tr('+{0} min', [m])),
                  onPressed: () => _addMinutes(m),
                ),
            ],
          ),
          if (hasSensor) ...[
            const SizedBox(height: 24),
            const _LiveLightCard(),
          ],
          if (week != null) ...[
            const SizedBox(height: 24),
            Text(tr('7 derniers jours'), style: text.titleMedium),
            const SizedBox(height: 12),
            _WeekBars(days: week),
          ],
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                tr('Pourquoi ? Le temps passé dehors, à la lumière du jour, est le facteur de prévention de la myopie le mieux documenté, surtout chez les enfants et les adolescents. L’objectif de 2 h par jour peut se faire en plusieurs fois.'),
                style: text.bodySmall,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Indique, grâce au capteur, si l'on est vraiment à la lumière du jour.
class _LiveLightCard extends ConsumerWidget {
  const _LiveLightCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lux = ref.watch(luxProvider).valueOrNull;
    final text = Theme.of(context).textTheme;
    final outside = lux != null && lux >= outdoorLuxThreshold;
    return Card(
      child: ListTile(
        leading: Icon(outside ? Icons.wb_sunny : Icons.wb_cloudy_outlined),
        title: Text(lux == null ? tr('Mesure de la lumière…') : '${lux.round()} lux'),
        subtitle: Text(
          lux == null
              ? tr('Le capteur se trouve en haut de l’écran.')
              : outside
                  ? tr('Lumière du jour : idéal.')
                  : tr('Lumière d’intérieur. Dehors, même à l’ombre, on dépasse en général 1 000 lux.'),
          style: text.bodySmall,
        ),
      ),
    );
  }
}

class _WeekBars extends StatelessWidget {
  const _WeekBars({required this.days});
  final List<DailyMetrics> days;


  @override
  Widget build(BuildContext context) {
    const goal = DailyMetrics.outdoorGoalMinutes;
    return SizedBox(
      height: 120,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final d in days)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    height: 90.0 * (d.outdoorMinutes / goal).clamp(0.02, 1.0).toDouble(),
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: d.outdoorMinutes >= goal
                          ? Brand.light
                          : Brand.light.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(tr('L M M J V S D').split(' ')[d.day.weekday - 1]),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
