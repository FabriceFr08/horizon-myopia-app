// Traduction de l'interface : le français est la langue source.
//
// Usage : tr('Mes outils') ; avec des valeurs : tr('{0} min', [minutes]).
// Une phrase absente du dictionnaire anglais reste en français :
// jamais de texte vide ni de plantage.
//
// Pour ajouter une langue (l'arabe par exemple) : créer un dictionnaire
// comme strings_en.dart et l'ajouter à [_dictionaries].

import 'strings_en.dart';

/// Langues proposées dans l'app.
enum AppLanguage { fr, en }

/// Langue active (mise à jour par l'app au démarrage et à chaque changement).
AppLanguage currentLanguage = AppLanguage.fr;

const _dictionaries = <AppLanguage, Map<String, String>>{
  AppLanguage.en: stringsEn,
};

String tr(String fr, [List<Object?> args = const []]) {
  var s = _dictionaries[currentLanguage]?[fr] ?? fr;
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i]}');
  }
  return s;
}
