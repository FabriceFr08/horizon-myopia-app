import 'package:flutter_test/flutter_test.dart';
import 'package:horizon/domain/lighting.dart';
import 'package:horizon/domain/reminder_settings.dart';

void main() {
  group('Éclairage', () {
    test('classement des niveaux', () {
      expect(classifyLux(50), LightLevel.veryLow);
      expect(classifyLux(250), LightLevel.low);
      expect(classifyLux(450), LightLevel.fair);
      expect(classifyLux(500), LightLevel.good);
      expect(classifyLux(15000), LightLevel.daylight);
    });

    test('chaque niveau a un libellé et un conseil', () {
      for (final l in LightLevel.values) {
        expect(lightLevelLabel(l), isNotEmpty);
        expect(studyLightAdvice(l), isNotEmpty);
      }
    });
  });

  group('Rappels', () {
    test('tout est désactivé par défaut', () {
      expect(const ReminderSettings().anyEnabled, isFalse);
    });

    test('aller-retour toMap / fromMap', () {
      const s = ReminderSettings(
        pauses: true,
        pauseInterval: 45,
        activeStart: 9,
        activeEnd: 21,
        outdoor: true,
        outdoorHour: 14,
        night: true,
        nightHour: 23,
      );
      final back = ReminderSettings.fromMap(s.toMap());
      expect(back.toMap(), s.toMap());
    });

    test('valeurs manquantes : valeurs par défaut', () {
      final s = ReminderSettings.fromMap({'pauses': true});
      expect(s.pauses, isTrue);
      expect(s.pauseInterval, 20);
      expect(s.outdoor, isFalse);
    });
  });
}
