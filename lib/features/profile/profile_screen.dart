import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/reminder_settings.dart';
import '../../domain/risk_profile.dart';
import '../../core/theme.dart';
import '../../state/appearance.dart';
import '../../state/providers.dart';
import '../common/choice_group.dart';
import '../../platform/native_bridge.dart';
import '../onboarding/risk_passport_screen.dart';
import '../../research/research_service.dart';
import '../research/research_screen.dart';
import '../../l10n/tr.dart';

/// Profil : résultat du passeport de risque et réglages.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final answers = ref.watch(riskProfileProvider).valueOrNull;
    final assessment = ref.watch(riskAssessmentProvider);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Mon profil'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (assessment != null) ...[
            Text(tr('Profil de risque'), style: text.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(riskLevelLabel(assessment.level), style: text.headlineSmall),
                    const SizedBox(height: 8),
                    if (assessment.reasons.isEmpty)
                      Text(tr('Aucun facteur de risque particulier signalé.'))
                    else
                      for (final r in assessment.reasons)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text('• $r'),
                        ),
                    const SizedBox(height: 8),
                    Text(
                      tr('Contrôle rapide de la vue conseillé tous les {0} jours.', [assessment.acuityTestIntervalDays]),
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr("Ce profil n'est pas un diagnostic. Seul un professionnel de la vision peut évaluer votre vue."),
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.edit_outlined),
              label: Text(tr('Modifier mon passeport')),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => RiskPassportScreen(initial: answers),
                ),
              ),
            ),
          ],
          const SizedBox(height: 32),
          Text(tr('Apparence et langue'), style: text.titleMedium),
          const SizedBox(height: 12),
          _AppearanceSection(),
          if (researchModeEnabled) ...[
          const SizedBox(height: 32),
          Text(tr('Recherche'), style: text.titleMedium),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.biotech_outlined),
            title: Text(tr('Participer à l’étude')),
            subtitle: Text(ref.watch(researchStateProvider).valueOrNull == null
                ? tr('Volontaire, anonyme, retrait possible à tout moment')
                : tr('Tu participes à l’étude')),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ResearchScreen()),
            ),
          ),
          ],
          const SizedBox(height: 32),
          Text(tr('Outils de test'), style: text.titleMedium),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.science_outlined),
            title: Text(tr('Remplir avec des données de démonstration')),
            subtitle: Text(tr('30 jours fictifs, pour essayer l’accueil et le rapport')),
            onTap: () async {
              final repo = await ref.read(metricsRepositoryProvider.future);
              await repo.seedDemoData();
              ref.read(metricsVersionProvider.notifier).state++;
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(tr('Données de démonstration ajoutées'))),
                );
              }
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.delete_outline),
            title: Text(tr('Effacer toutes mes données')),
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text(tr('Tout effacer ?')),
                  content: Text(
                    tr('Le passeport, les mesures, les tests et les rappels seront supprimés de ce téléphone. Cette action est définitive.'),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Annuler'))),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Effacer'))),
                  ],
                ),
              );
              if (ok != true) return;
              // Retrait de l'étude d'abord (supprime les données du serveur).
              try {
                final research = await ref.read(researchServiceProvider.future);
                await research.withdraw();
              } catch (_) {}
              try {
                await NativeBridge.clearScrollStats();
              } catch (_) {}
              final metrics = await ref.read(metricsRepositoryProvider.future);
              await metrics.clear();
              // Rappels désactivés et réglages effacés.
              await ref
                  .read(reminderSettingsProvider.notifier)
                  .save(const ReminderSettings());
              final settings = await ref.read(settingsRepositoryProvider.future);
              await settings.clear();
              final acuity = await ref.read(acuityRepositoryProvider.future);
              await acuity.clear();
              ref.invalidate(acuityHistoryProvider);
              ref.invalidate(distanceCalibrationProvider);
              ref.invalidate(screenPxPerMmProvider);
              ref.invalidate(researchStateProvider);
              ref.invalidate(reminderSettingsProvider);
              ref.invalidate(outdoorSessionProvider);
              ref.read(metricsVersionProvider.notifier).state++;
              await ref.read(riskProfileProvider.notifier).reset();
            },
          ),
        ],
      ),
    );
  }
}

/// Thème (automatique, clair, sombre, noir) et langue (français, anglais).
class _AppearanceSection extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(appearanceProvider).valueOrNull;
    if (a == null) return const SizedBox.shrink();
    final notifier = ref.read(appearanceProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChoiceGroup<ThemeChoice>(
          title: tr('Thème'),
          helper: tr('« Noir » est le plus reposant le soir et économise la batterie des écrans OLED.'),
          options: {
            ThemeChoice.system: tr('Automatique'),
            ThemeChoice.light: tr('Clair'),
            ThemeChoice.dark: tr('Sombre'),
            ThemeChoice.black: tr('Noir'),
          },
          value: a.theme,
          onChanged: (t) => notifier.save(AppearanceSettings(theme: t, language: a.language)),
        ),
        ChoiceGroup<AppLanguage?>(
          title: tr('Langue'),
          options: {
            null: tr('Celle du téléphone'),
            AppLanguage.fr: 'Français',
            AppLanguage.en: 'English',
          },
          value: a.language,
          onChanged: (l) => notifier.save(AppearanceSettings(theme: a.theme, language: l)),
        ),
      ],
    );
  }
}
