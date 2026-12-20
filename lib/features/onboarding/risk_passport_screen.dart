import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/risk_profile.dart';
import '../../state/providers.dart';
import '../common/choice_group.dart';
import '../../l10n/tr.dart';

/// Questionnaire initial : environ une minute, six questions.
/// Sert aussi à modifier le passeport plus tard ([initial] pré-rempli).
class RiskPassportScreen extends ConsumerStatefulWidget {
  const RiskPassportScreen({super.key, this.initial});

  final RiskAnswers? initial;

  @override
  ConsumerState<RiskPassportScreen> createState() => _RiskPassportScreenState();
}

class _RiskPassportScreenState extends ConsumerState<RiskPassportScreen> {
  AgeGroup? _age;
  ParentsMyopic? _parents;
  bool? _sibling;
  Correction? _correction;
  Progression? _progression;
  LastEyeExam? _lastExam;
  bool _guardianConsent = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    if (i != null) {
      _age = i.ageGroup;
      _parents = i.parentsMyopic;
      _sibling = i.siblingMyopic;
      _correction = i.correction;
      _progression = i.progression;
      _lastExam = i.lastEyeExam;
      _guardianConsent = true;
    }
  }

  bool get _isMinor =>
      _age == AgeGroup.under12 || _age == AgeGroup.from12to17;

  bool get _needsProgression =>
      _correction != null && _correction != Correction.none;

  bool get _complete =>
      _age != null &&
      _parents != null &&
      _sibling != null &&
      _correction != null &&
      (!_needsProgression || _progression != null) &&
      _lastExam != null &&
      (!_isMinor || _guardianConsent);

  Future<void> _submit() async {
    setState(() => _saving = true);
    final answers = RiskAnswers(
      ageGroup: _age!,
      parentsMyopic: _parents!,
      siblingMyopic: _sibling!,
      correction: _correction!,
      progression: _needsProgression ? _progression! : Progression.unknown,
      lastEyeExam: _lastExam!,
    );
    await ref.read(riskProfileProvider.notifier).save(answers);
    if (!mounted) return;
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Mon passeport de risque'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text(
              tr("Quelques questions pour adapter Horizon à votre situation. Ce n'est pas un diagnostic, et vos réponses restent sur ce téléphone."),
              style: text.bodyMedium,
            ),
            const SizedBox(height: 24),
            ChoiceGroup<AgeGroup>(
              title: tr('Votre âge'),
              value: _age,
              options: {
                AgeGroup.under12: tr('Moins de 12 ans'),
                AgeGroup.from12to17: tr('12 à 17 ans'),
                AgeGroup.from18to25: tr('18 à 25 ans'),
                AgeGroup.from26to40: tr('26 à 40 ans'),
                AgeGroup.over40: tr('Plus de 40 ans'),
              },
              onChanged: (v) => setState(() => _age = v),
            ),
            if (_isMinor)
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _guardianConsent,
                  onChanged: (v) => setState(() => _guardianConsent = v ?? false),
                  title: Text(
                    tr("Un parent ou tuteur légal a lu ces informations et accepte l'utilisation d'Horizon."),
                  ),
                ),
              ),
            ChoiceGroup<ParentsMyopic>(
              title: tr('Vos parents biologiques sont-ils myopes ?'),
              value: _parents,
              options: {
                ParentsMyopic.none: tr('Aucun'),
                ParentsMyopic.one: tr('Un seul'),
                ParentsMyopic.both: tr('Les deux'),
                ParentsMyopic.unknown: tr('Je ne sais pas'),
              },
              onChanged: (v) => setState(() => _parents = v),
            ),
            ChoiceGroup<bool>(
              title: tr('Avez-vous un frère ou une sœur myope ?'),
              value: _sibling,
              options: {true: tr('Oui'), false: tr('Non')},
              onChanged: (v) => setState(() => _sibling = v),
            ),
            ChoiceGroup<Correction>(
              title: tr('Portez-vous une correction pour voir de loin ?'),
              value: _correction,
              options: {
                Correction.none: tr('Non'),
                Correction.glasses: tr('Lunettes'),
                Correction.contacts: tr('Lentilles'),
                Correction.both: tr('Les deux'),
              },
              onChanged: (v) => setState(() => _correction = v),
            ),
            if (_needsProgression)
              ChoiceGroup<Progression>(
                title: tr('Votre correction a-t-elle changé ces deux dernières années ?'),
                value: _progression,
                options: {
                  Progression.stable: tr('Non, stable'),
                  Progression.slight: tr('Un peu'),
                  Progression.notable: tr('Nettement'),
                  Progression.unknown: tr('Je ne sais pas'),
                },
                onChanged: (v) => setState(() => _progression = v),
              ),
            ChoiceGroup<LastEyeExam>(
              title: tr('Votre dernier contrôle de la vue chez un professionnel'),
              value: _lastExam,
              options: {
                LastEyeExam.lessThanOneYear: tr("Moins d'un an"),
                LastEyeExam.oneToTwoYears: tr('1 à 2 ans'),
                LastEyeExam.moreThanTwoYears: tr('Plus de 2 ans'),
                LastEyeExam.never: tr('Jamais'),
              },
              onChanged: (v) => setState(() => _lastExam = v),
            ),
            FilledButton(
              onPressed: _complete && !_saving ? _submit : null,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(tr('Enregistrer')),
            ),
          ],
        ),
      ),
    );
  }
}
