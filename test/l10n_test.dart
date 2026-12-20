import 'package:flutter_test/flutter_test.dart';
import 'package:horizon/domain/acuity.dart';
import 'package:horizon/l10n/strings_en.dart';
import 'package:horizon/l10n/tr.dart';

void main() {
  tearDown(() => currentLanguage = AppLanguage.fr);

  test('français par défaut', () {
    expect(tr('Accueil'), 'Accueil');
  });

  test('anglais', () {
    currentLanguage = AppLanguage.en;
    expect(tr('Accueil'), 'Home');
    expect(tr('Aujourd’hui : {0} / {1} pauses', [3, 8]), 'Today: 3 / 8 breaks');
    expect(acuityLabel(1.1), 'less than 1/10');
  });

  test('phrase inconnue : reste en français', () {
    currentLanguage = AppLanguage.en;
    expect(tr('Phrase absente du dictionnaire'), 'Phrase absente du dictionnaire');
  });

  test('aucune traduction vide', () {
    for (final v in stringsEn.values) {
      expect(v.trim(), isNotEmpty);
    }
  });

  test('réponses vocales en anglais', () {
    expect(parseDirection('up'), EDirection.up);
    expect(parseDirection('Left'), EDirection.left);
    expect(parseDirection('to the right'), EDirection.right);
    expect(parseDirection('down'), EDirection.down);
    expect(isDontKnowAnswer("I can't see"), isTrue);
    expect(isDontKnowAnswer('je ne sais pas'), isTrue);
  });
}
