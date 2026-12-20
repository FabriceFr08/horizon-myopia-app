import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/native_bridge.dart';
import '../../services/usage_sync.dart';
import '../../state/appearance.dart';
import '../../state/providers.dart';
import '../home/home_screen.dart';
import '../profile/profile_screen.dart';
import '../report/report_screen.dart';
import '../tools/tools_screen.dart';
import '../../l10n/tr.dart';

/// Navigation principale : barre d'onglets en bas.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  static const _pages = <Widget>[
    HomeScreen(),
    ToolsScreen(),
    ReportScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _rescheduleReminders();
      await _refreshMeasures();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Au retour dans l'app : temps d'écran à jour, pauses validées
  /// depuis une notification, etc.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshMeasures();
  }

  Future<void> _refreshMeasures() async {
    try {
      final repo = await ref.read(metricsRepositoryProvider.future);
      await syncScreenUsage(repo);
    } catch (_) {
      // Pas d'accès au temps d'écran : rien à synchroniser.
    }
    if (mounted) ref.read(metricsVersionProvider.notifier).state++;
    // Mode Recherche : envoi des journées terminées (si inscrit).
    try {
      final research = await ref.read(researchServiceProvider.future);
      final sent = await research.uploadPending(
          await ref.read(metricsRepositoryProvider.future));
      if (sent > 0 && mounted) ref.invalidate(researchStateProvider);
    } catch (_) {
      // Hors ligne : on réessaiera à la prochaine ouverture.
    }
  }

  /// Réarme les rappels (utile après une mise à jour de l'app).
  Future<void> _rescheduleReminders() async {
    try {
      final settings = await ref.read(reminderSettingsProvider.future);
      if (settings.anyEnabled) await NativeBridge.scheduleReminders(settings);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(tabIndexProvider);
    return Scaffold(
      body: IndexedStack(index: index, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) =>
            ref.read(tabIndexProvider.notifier).state = i,
        destinations: [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: tr('Accueil')),
          NavigationDestination(icon: Icon(Icons.apps_outlined), selectedIcon: Icon(Icons.apps), label: tr('Outils')),
          NavigationDestination(icon: Icon(Icons.description_outlined), selectedIcon: Icon(Icons.description), label: tr('Rapport')),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: tr('Profil')),
        ],
      ),
    );
  }
}
