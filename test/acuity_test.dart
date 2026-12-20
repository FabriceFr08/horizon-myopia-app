import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:horizon/domain/acuity.dart';

void main() {
  test('taille du E à 3 m', () {
    expect(optotypeHeightMm(0), closeTo(4.36, 0.01));
    expect(optotypeHeightMm(1.0), closeTo(43.6, 0.1));
  });

  test('libellés', () {
    expect(acuityLabel(0), '10/10');
    expect(acuityLabel(0.3), '5/10');
    expect(acuityLabel(1.1), 'moins de 1/10');
  });

  test('réponses vocales', () {
    expect(parseDirection('en haut'), EDirection.up);
    expect(parseDirection('Droite'), EDirection.right);
    expect(parseDirection('vers la gauche'), EDirection.left);
    expect(parseDirection('en bas'), EDirection.down);
    expect(parseDirection('euh'), isNull);
  });

  test('toujours juste : tous les niveaux réussis', () {
    final s = AcuityStaircase(random: Random(1));
    var guard = 0;
    while (!s.finished && guard++ < 100) {
      s.answer(s.current);
    }
    expect(s.finished, isTrue);
    expect(s.resultLogMar, -0.1);
  });

  test('toujours faux : arrêt au premier niveau', () {
    final s = AcuityStaircase(random: Random(1));
    var guard = 0;
    while (!s.finished && guard++ < 100) {
      s.answer(null);
    }
    expect(s.resultLogMar, 1.1);
  });

  test('voit jusqu’à 0,3 puis plus rien', () {
    final s = AcuityStaircase(random: Random(2));
    var guard = 0;
    while (!s.finished && guard++ < 100) {
      s.answer(s.currentLogMar >= 0.3 ? s.current : null);
    }
    expect(s.resultLogMar, 0.3);
  });

  test('conseil de consultation', () {
    expect(acuitySuggestsConsultation(0, 0), isFalse);
    expect(acuitySuggestsConsultation(0.3, 0), isTrue);
    expect(acuitySuggestsConsultation(0.1, -0.1), isTrue); // 2 lignes d'écart
  });
}
