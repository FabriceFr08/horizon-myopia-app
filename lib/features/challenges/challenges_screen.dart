import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/challenges.dart';
import '../../domain/daily_metrics.dart';
import '../../domain/report_summary.dart';
import '../../state/providers.dart';
import '../../l10n/tr.dart';

/// Défis de la semaine, calculés à partir des mesures.
///
/// Les cinq défis (lumière du jour, pauses, soirées calmes, bonne distance,
/// coin lecture éclairé) sont évalués par lib/domain/challenges.dart sur les
/// mesures des jours passés (lastDaysMetricsProvider). Rien n'est stocké à
/// part : tout se recalcule à partir des mesures, ce qui évite les incohérences.
class ChallengesScreen extends ConsumerWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final days = ref.watch(lastDaysMetricsProvider(56)).valueOrNull;
    if (days == null) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Défis de la semaine'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final monday = weekStart(DateTime.now());
    final week = days.where((d) => !d.day.isBefore(monday)).toList();
    final challenges = weeklyChallenges(week);
    final done = challenges.where((c) => c.done).length;
    final daysLeft = 7 - DailyMetrics.dayKey(DateTime.now()).weekday;
    final history = pastWeeksDone(days).take(6).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Défis de la semaine')),
        actions: [
          IconButton(
            tooltip: tr('Partager ma progression'),
            icon: const Icon(Icons.ios_share),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _shareText(challenges)));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(tr('Progression copiée : colle-la dans un message pour défier ta famille ou tes amis.')),
                ));
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(tr('{0} / {1} défis réussis', [done, challenges.length]), style: text.headlineSmall),
          Text(
            daysLeft == 0 ? tr('Dernier jour de la semaine') : tr('Encore {0} jour(s)', [daysLeft]),
            style: text.bodySmall,
          ),
          const SizedBox(height: 16),
          for (final c in challenges)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(c.title, style: text.titleMedium)),
                        if (c.done) const Icon(Icons.emoji_events, color: Colors.amber),
                      ],
                    ),
                    Text(c.description, style: text.bodySmall),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: c.ratio,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 4),
                    Text('${c.progress} / ${c.target} ${c.unit}', style: text.bodySmall),
                  ],
                ),
              ),
            ),
          if (history.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(tr('Semaines précédentes'), style: text.titleMedium),
            for (final (start, n) in history)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr('Semaine du {0}', [formatDate(start)])),
                trailing: Text('$n / ${challenges.length}'),
              ),
          ],
          const SizedBox(height: 16),
          Text(
            tr('Les défis se remplissent tout seuls avec tes mesures : sorties, pauses, distance, éclairage et temps d’écran le soir.'),
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }

  String _shareText(List<Challenge> challenges) {
    final lines = [
      for (final c in challenges)
        '${c.done ? '✅' : '⬜'} ${c.title} : ${c.progress}/${c.target} ${c.unit}',
    ];
    return tr('Mes défis Horizon cette semaine (prévention de la myopie) :\n{0}\nEt toi, tu relèves le défi ?', [lines.join('\n')]);
  }
}
