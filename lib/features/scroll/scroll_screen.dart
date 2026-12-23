import 'package:flutter/material.dart';

import '../../domain/report_summary.dart';
import '../../domain/scroll_score.dart';
import '../../platform/native_bridge.dart';
import '../../l10n/tr.dart';

/// Score de défilement (expérimental, Android).
///
/// Les compteurs viennent du service d'accessibilité ScrollMonitorService
/// (Kotlin), que l'utilisateur active lui-même dans les réglages : nombre de
/// défilements, minutes actives et rafales, par jour, sans aucun contenu.
/// Le score (lib/domain/scroll_score.dart) vaut 100 pour un défilement calme
/// et baisse avec le rythme et les rafales. L'écran se met à jour en
/// revenant des réglages d'accessibilité.
class ScrollScreen extends StatefulWidget {
  const ScrollScreen({super.key});

  @override
  State<ScrollScreen> createState() => _ScrollScreenState();
}

class _ScrollScreenState extends State<ScrollScreen> with WidgetsBindingObserver {
  bool? _enabled;
  List<ScrollDay> _days = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    var enabled = false;
    var days = const <ScrollDay>[];
    try {
      enabled = await NativeBridge.scrollMonitorEnabled();
      days = await NativeBridge.scrollStats(7);
    } catch (_) {}
    if (mounted) {
      setState(() {
        _enabled = enabled;
        _days = days;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Score de défilement'))),
      body: _enabled == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  color: Theme.of(context).colorScheme.tertiaryContainer,
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      tr('Fonction expérimentale. Elle explore une hypothèse du mémoire, non démontrée : un défilement rapide et continu fatiguerait davantage la vision de près. Ce score n’entre pas dans ton score du jour.'),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_enabled == false) ...[
                  Text(tr('Activer la mesure'), style: text.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    tr('Android passe pour cela par un « service d’accessibilité ». Celui d’Horizon ne reçoit que les événements de défilement et n’en garde que des compteurs par jour : il ne lit aucun texte, aucun contenu, et ne note pas les applications utilisées. Tu peux le désactiver à tout moment.'),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr('Dans les réglages : Applications installées (ou Services téléchargés) → « Horizon – mesure du défilement » → Activer.'),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: NativeBridge.openAccessibilitySettings,
                    child: Text(tr('Ouvrir les réglages')),
                  ),
                ] else ...[
                  Text(tr('7 derniers jours'), style: text.titleMedium),
                  const SizedBox(height: 8),
                  for (final d in _days.reversed) _dayTile(context, d),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: NativeBridge.openAccessibilitySettings,
                    child: Text(tr('Désactiver la mesure')),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _dayTile(BuildContext context, ScrollDay d) {
    final score = scrollScore(
      events: d.events,
      activeMinutes: d.activeMinutes,
      bursts: d.bursts,
    );
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(formatDate(d.day)),
      subtitle: Text(score == null
          ? tr('Pas assez de données')
          : tr('{0} · {1} défilements en {2}', [scrollScoreLabel(score), d.events, formatMinutes(d.activeMinutes)])),
      trailing: Text(score == null ? '–' : '$score',
          style: Theme.of(context).textTheme.titleLarge),
    );
  }
}
