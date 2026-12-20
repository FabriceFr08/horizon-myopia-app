import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/report_summary.dart';
import '../../research/research_service.dart';
import '../../state/providers.dart';
import '../../l10n/tr.dart';

/// Mode Recherche : participation volontaire à une étude sur les habitudes
/// visuelles, avec envoi d'agrégats journaliers pseudonymisés.
class ResearchScreen extends ConsumerStatefulWidget {
  const ResearchScreen({super.key});

  @override
  ConsumerState<ResearchScreen> createState() => _ResearchScreenState();
}

class _ResearchScreenState extends ConsumerState<ResearchScreen> {
  bool _readInfo = false;
  bool _consent = false;
  bool _busy = false;

  Future<void> _run(Future<String> Function() action) async {
    setState(() => _busy = true);
    try {
      final msg = await action();
      ref.invalidate(researchStateProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final state = ref.watch(researchStateProvider);
    final answers = ref.watch(riskProfileProvider).valueOrNull;
    final minor = answers?.isMinor ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Mode Recherche'))),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(tr('Erreur : {0}', [e]))),
        data: (s) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (!researchServerConfigured)
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    tr('Version de développement : le serveur de l’étude n’est pas configuré, aucune donnée ne peut être envoyée.'),
                  ),
                ),
              ),
            if (s == null) ..._enrollView(context, minor, answers != null)
            else ..._enrolledView(context, s),
            const SizedBox(height: 24),
            Text(
              tr('L’étude doit avoir reçu l’avis favorable d’un comité d’éthique et être déclarée auprès de l’autorité de protection des données (CNDP au Maroc) avant d’être ouverte au public.'),
              style: text.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _enrollView(BuildContext context, bool minor, bool hasProfile) {
    final text = Theme.of(context).textTheme;
    return [
      Text(tr('Faire avancer la recherche'), style: text.titleLarge),
      const SizedBox(height: 8),
      Text(
        tr('Le mémoire à l’origine d’Horizon a trouvé des signaux (éclairage, usage nocturne, hérédité) sans pouvoir conclure, faute de données. En participant, tu aides à vérifier ces pistes sur un grand nombre de personnes et sur la durée.'),
      ),
      const SizedBox(height: 16),
      Text(tr('Ce qui est envoyé'), style: text.titleMedium),
      const SizedBox(height: 4),
      Text(
        tr('• Une fois : les réponses du passeport de risque (tranche d’âge, myopie des parents et de la fratrie, correction, dernier examen).\n• Chaque jour : des totaux (minutes dehors, distance moyenne, pauses, temps d’écran, écran après 22 h, éclairage, compteurs de défilement).'),
      ),
      const SizedBox(height: 8),
      Text(tr('Ce qui n’est jamais envoyé'), style: text.titleMedium),
      const SizedBox(height: 4),
      Text(
        tr('• Ni nom, ni e-mail, ni numéro, ni position.\n• Ni image de la caméra, ni contenu de l’écran.\n• Tes données sont rattachées à un code tiré au hasard.'),
      ),
      const SizedBox(height: 8),
      Text(
        tr('Tu peux te retirer à tout moment : tes données envoyées sont alors supprimées du serveur.'),
      ),
      const SizedBox(height: 16),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _readInfo,
        onChanged: (v) => setState(() => _readInfo = v ?? false),
        title: Text(tr('J’ai lu ces informations.')),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _consent,
        onChanged: (v) => setState(() => _consent = v ?? false),
        title: Text(minor
            ? tr('Mon parent ou tuteur légal a lu ces informations et accepte que je participe.')
            : tr('J’accepte de participer à l’étude.')),
      ),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: !_busy &&
                _readInfo &&
                _consent &&
                hasProfile &&
                researchServerConfigured
            ? () => _run(() async {
                  final service = await ref.read(researchServiceProvider.future);
                  final answers = ref.read(riskProfileProvider).valueOrNull!;
                  await service.enroll(answers);
                  return tr('Merci ! Ta participation est enregistrée.');
                })
            : null,
        child: Text(tr('Participer')),
      ),
    ];
  }

  List<Widget> _enrolledView(BuildContext context, ResearchState s) {
    final text = Theme.of(context).textTheme;
    return [
      Text(tr('Tu participes à l’étude'), style: text.titleLarge),
      const SizedBox(height: 8),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(tr('Code participant')),
        subtitle: Text(s.participantId.substring(0, 8).toUpperCase()),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(tr('Depuis le')),
        subtitle: Text(formatDate(s.enrolledOn)),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(tr('Dernière journée envoyée')),
        subtitle: Text(s.lastUploadedDay == null
            ? tr('Aucune pour l’instant')
            : formatDate(s.lastUploadedDay!)),
      ),
      Text(
        tr('Les journées terminées sont envoyées automatiquement quand tu ouvres l’app avec une connexion Internet.'),
      ),
      const SizedBox(height: 16),
      OutlinedButton(
        onPressed: _busy
            ? null
            : () => _run(() async {
                  final service = await ref.read(researchServiceProvider.future);
                  final n = await service.uploadPending(
                      await ref.read(metricsRepositoryProvider.future));
                  return n == 0
                      ? tr('Rien de nouveau à envoyer.')
                      : tr('{0} journée(s) envoyée(s).', [n]);
                }),
        child: Text(tr('Envoyer maintenant')),
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: _busy
            ? null
            : () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: Text(tr('Te retirer de l’étude ?')),
                    content: Text(
                      tr('Toutes les données que tu as envoyées seront supprimées du serveur. Tes données restent sur ton téléphone.'),
                    ),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(c, false),
                          child: Text(tr('Annuler'))),
                      FilledButton(
                          onPressed: () => Navigator.pop(c, true),
                          child: Text(tr('Me retirer'))),
                    ],
                  ),
                );
                if (ok != true) return;
                await _run(() async {
                  final service = await ref.read(researchServiceProvider.future);
                  await service.withdraw();
                  return tr('Tu t’es retiré(e) de l’étude. Tes données ont été supprimées du serveur.');
                });
              },
        child: Text(tr('Me retirer de l’étude')),
      ),
    ];
  }
}
