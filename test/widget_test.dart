import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horizon/features/common/choice_group.dart';

void main() {
  testWidgets('ChoiceGroup affiche les options et renvoie le choix', (tester) async {
    String? chosen;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChoiceGroup<String>(
          title: 'Question',
          value: null,
          options: const {'a': 'Oui', 'b': 'Non'},
          onChanged: (v) => chosen = v,
        ),
      ),
    ));

    expect(find.text('Question'), findsOneWidget);
    await tester.tap(find.text('Non'));
    expect(chosen, 'b');
  });
}
