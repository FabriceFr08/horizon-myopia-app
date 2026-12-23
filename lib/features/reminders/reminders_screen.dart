import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/reminder_settings.dart';
import '../../platform/native_bridge.dart';
import '../../state/providers.dart';
import '../common/choice_group.dart';
import '../../l10n/tr.dart';

/// Réglage des rappels (notifications locales).
///
/// Les réglages (pauses 20-20-20, fréquence, plage horaire, lumière du jour,
/// rappel du soir) sont enregistrés par reminderSettingsProvider puis
/// transmis à Android (Reminders.kt), qui programme les alarmes. Les textes
/// des notifications sont envoyés déjà traduits, dans la langue de l'app.
class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  bool? _notificationsOn;

  @override
  void initState() {
    super.initState();
    _checkNotifications();
  }

  Future<void> _checkNotifications() async {
    final on = await NativeBridge.notificationsEnabled();
    if (mounted) setState(() => _notificationsOn = on);
  }

  /// Enregistre ; si un rappel est activé, demande d'abord l'autorisation.
  Future<void> _save(ReminderSettings s) async {
    if (s.anyEnabled && _notificationsOn != true) {
      final granted = await NativeBridge.requestNotificationPermission();
      if (mounted) setState(() => _notificationsOn = granted);
      if (!granted && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            tr('Notifications refusées : active-les dans les réglages Android pour recevoir les rappels.'),
          ),
        ));
      }
    }
    await ref.read(reminderSettingsProvider.notifier).save(s);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final s = ref.watch(reminderSettingsProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Rappels'))),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_notificationsOn == false && s.anyEnabled)
                  Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: ListTile(
                      leading: Icon(Icons.notifications_off_outlined),
                      title: Text(tr('Notifications désactivées')),
                      subtitle: Text(
                          tr('Active-les pour Horizon dans les réglages Android.')),
                    ),
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Pauses 20-20-20')),
                  subtitle: Text(
                      tr('Seulement quand l’écran est allumé, aux heures choisies.')),
                  value: s.pauses,
                  onChanged: (v) => _save(s.copyWith(pauses: v)),
                ),
                if (s.pauses) ...[
                  ChoiceGroup<int>(
                    title: tr('Fréquence'),
                    options: {
                      20: tr('20 min'),
                      30: tr('30 min'),
                      45: tr('45 min'),
                      60: '1 h',
                    },
                    value: s.pauseInterval,
                    onChanged: (v) => _save(s.copyWith(pauseInterval: v)),
                  ),
                  Text(tr('Entre {0} h et {1} h', [s.activeStart, s.activeEnd]),
                      style: text.titleSmall),
                  RangeSlider(
                    min: 5,
                    max: 24,
                    divisions: 19,
                    values: RangeValues(
                      s.activeStart.toDouble(),
                      s.activeEnd.toDouble(),
                    ),
                    labels: RangeLabels('${s.activeStart} h', '${s.activeEnd} h'),
                    onChanged: (r) {
                      if (r.end - r.start < 1) return;
                      _save(s.copyWith(
                        activeStart: r.start.round(),
                        activeEnd: r.end.round(),
                      ));
                    },
                  ),
                ],
                const Divider(height: 32),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Lumière du jour')),
                  subtitle: Text(
                      tr('Un rappel si tu n’as pas encore atteint 2 h dehors.')),
                  value: s.outdoor,
                  onChanged: (v) => _save(s.copyWith(outdoor: v)),
                ),
                if (s.outdoor)
                  ChoiceGroup<int>(
                    title: tr('À quelle heure ?'),
                    options: const {12: '12 h', 14: '14 h', 16: '16 h', 17: '17 h'},
                    value: s.outdoorHour,
                    onChanged: (v) => _save(s.copyWith(outdoorHour: v)),
                  ),
                const Divider(height: 32),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Rappel du soir')),
                  subtitle: Text(
                      tr('Baisser la luminosité, garder une lampe, poser l’écran.')),
                  value: s.night,
                  onChanged: (v) => _save(s.copyWith(night: v)),
                ),
                if (s.night)
                  ChoiceGroup<int>(
                    title: tr('À quelle heure ?'),
                    options: const {21: '21 h', 22: '22 h', 23: '23 h'},
                    value: s.nightHour,
                    onChanged: (v) => _save(s.copyWith(nightHour: v)),
                  ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: Text(tr('Envoyer une notification de test')),
                  onPressed: () async {
                    if (_notificationsOn != true) {
                      final granted =
                          await NativeBridge.requestNotificationPermission();
                      if (mounted) setState(() => _notificationsOn = granted);
                      if (!granted) return;
                    }
                    await NativeBridge.showTestNotification();
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  tr('Android peut décaler les rappels de quelques minutes pour économiser la batterie. Les rappels sont créés par ton téléphone : rien n’est envoyé sur Internet.'),
                  style: text.bodySmall,
                ),
              ],
            ),
    );
  }
}
