import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/report_summary.dart';
import '../../platform/native_bridge.dart';
import '../../services/usage_sync.dart';
import '../../state/providers.dart';
import '../../l10n/tr.dart';

/// Temps d'écran par jour et usage tard le soir (22 h – 6 h).
///
/// Les chiffres viennent d'Android (ScreenUsage.kt, via NativeBridge) et
/// demandent l'« accès aux données d'utilisation », que l'utilisateur donne
/// dans les réglages. On ne mesure que le temps écran allumé, jamais les
/// apps utilisées. L'écran se met à jour en revenant des réglages
/// (WidgetsBindingObserver), et les totaux sont copiés dans les mesures du jour.
class NightUsageScreen extends ConsumerStatefulWidget {
  const NightUsageScreen({super.key});

  @override
  ConsumerState<NightUsageScreen> createState() => _NightUsageScreenState();
}

class _NightUsageScreenState extends ConsumerState<NightUsageScreen>
    with WidgetsBindingObserver {
  bool? _hasAccess;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Au retour des réglages Android, on revérifie l'autorisation.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    if (_hasAccess != null) setState(() => _syncing = true);
    var ok = false;
    try {
      final repo = await ref.read(metricsRepositoryProvider.future);
      ok = await syncScreenUsage(repo);
      if (ok) ref.read(metricsVersionProvider.notifier).state++;
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _hasAccess = ok;
      _syncing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    if (_hasAccess == null) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Usage nocturne'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_hasAccess == false) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Usage nocturne'))),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(tr('Une autorisation est nécessaire'), style: text.titleLarge),
            const SizedBox(height: 12),
            Text(
              tr('Pour mesurer ton temps d’écran, Horizon a besoin de l’accès « Données d’utilisation » d’Android. Horizon ne lit que les moments où l’écran est allumé ou éteint, pas ce que tu fais dans tes applications. Rien ne quitte ton téléphone.'),
            ),
            const SizedBox(height: 12),
            Text(
              tr('Dans la liste qui va s’ouvrir, choisis Horizon puis active l’autorisation, et reviens dans l’app.'),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: NativeBridge.openUsageAccessSettings,
              child: Text(tr('Ouvrir les réglages')),
            ),
          ],
        ),
      );
    }

    final week = ref.watch(lastDaysMetricsProvider(7)).valueOrNull ?? const [];
    final withScreen = week.where((d) => d.screenMinutes > 0).toList();
    final avgNight = withScreen.isEmpty
        ? 0
        : withScreen.fold<int>(0, (s, d) => s + d.nightScreenMinutes) ~/
            withScreen.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Usage nocturne')),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _syncing ? null : _refresh,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Écran après 22 h, en moyenne'), style: text.titleSmall),
                  const SizedBox(height: 4),
                  Text(tr('{0} / jour', [formatMinutes(avgNight)]),
                      style: text.headlineMedium),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(tr('7 derniers jours'), style: text.titleMedium),
          const SizedBox(height: 8),
          for (final d in week.reversed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(formatDate(d.day)),
              subtitle: Text(tr('Écran : {0}', [formatMinutes(d.screenMinutes)])),
              trailing: Text(
                tr('Soir : {0}', [formatMinutes(d.nightScreenMinutes)]),
                style: d.nightScreenMinutes > 30
                    ? TextStyle(color: Theme.of(context).colorScheme.error)
                    : null,
              ),
            ),
          const SizedBox(height: 16),
          Text(tr('Conseils'), style: text.titleMedium),
          const SizedBox(height: 8),
          Text(
            tr('• Le soir, garde une lampe allumée quand tu regardes un écran.\n• Baisse la luminosité et éloigne l’écran (au moins 40 cm).\n• Pose le téléphone 30 min avant de dormir.'),
          ),
          const SizedBox(height: 16),
          Text(
            tr('Mesure du temps où l’écran est allumé, toutes applications confondues. Android conserve ces données quelques jours.'),
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}
