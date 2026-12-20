# Horizon — app de prévention de la myopie

Étape 1 : base de l'app, passeport de risque, accueil (score du jour),
rapport partageable en PDF, profil. Les outils caméra et capteurs arrivent
aux étapes suivantes.

## 1. Installer Flutter sur Ubuntu (une seule fois)

```bash
sudo snap install flutter --classic
flutter --version          # le premier lancement télécharge le SDK Dart
flutter doctor             # liste ce qui manque
```

Si `flutter doctor` signale un problème Android :

- **Android SDK introuvable** : installe Android Studio
  (`sudo snap install android-studio --classic`), ouvre-le une fois et laisse
  l'assistant installer le SDK. Puis, si besoin :
  `flutter config --android-sdk ~/Android/Sdk`
- **Licences Android non acceptées** : `flutter doctor --android-licenses`
  (réponds `y` à chaque question).

Relance `flutter doctor` jusqu'à avoir une coche verte sur « Flutter » et
« Android toolchain ». Les lignes Chrome, Linux desktop ou Xcode peuvent
rester en erreur : on ne les utilise pas.

## 2. Générer la partie Android du projet (une seule fois)

Dans ce dossier :

```bash
cd ~/Documents/Projet/horizon
flutter create . --project-name horizon --org com.horizonapp --platforms=android
flutter pub get
```

`flutter create .` ajoute le dossier `android/` sans toucher au code dans
`lib/`.

## 3. Lancer l'app sur ton téléphone Android

1. Sur le téléphone : **Paramètres → À propos du téléphone**, touche 7 fois
   « Numéro de build » pour activer les options développeur.
2. **Options développeur → Débogage USB** : active-le.
3. Branche le téléphone en USB et accepte l'autorisation qui s'affiche.
4. Sur l'ordinateur :

```bash
flutter devices   # le téléphone doit apparaître
flutter run
```

La première compilation prend plusieurs minutes. Ensuite, pendant que l'app
tourne, appuie sur `r` dans le terminal pour recharger après une
modification.

## 4. Lancer les tests

```bash
flutter test
```

## En cas d'erreur

Copie le message d'erreur complet (les dernières lignes du terminal) et
envoie-le dans la conversation : je corrige.

## Pour essayer sans capteurs

Onglet **Profil → Remplir avec des données de démonstration** : 30 jours
fictifs pour voir l'accueil et le rapport.

## Organisation du code

```
lib/
  main.dart, app.dart        démarrage, choix passeport / app
  core/theme.dart            couleurs et style
  domain/                    logique pure, testée (risque, score, rapport)
  data/                      base locale SQLite, accès aux données
  state/providers.dart       état de l'app (Riverpod)
  features/                  écrans : onboarding, home, report, profile…
test/                        tests automatiques
assets/fonts/                police Noto Sans (accents dans le PDF)
```

Les points et seuils du passeport de risque (`lib/domain/risk_profile.dart`)
sont provisoires et doivent être validés avec des professionnels de la vision.

## Fonctions par étape

| Étape | Contenu |
|---|---|
| 1 | Passeport de risque, accueil et score du jour, rapport PDF partageable |
| 2 | Banque de lumière, pause 20-20-20, audit d'éclairage, usage nocturne, rappels |
| 3 | Distance de lecture (caméra), pause vérifiée, test d'acuité à 3 m |
| 4 | Défis de la semaine, score de défilement (expérimental), mode Recherche |

Bibliothèques ajoutées à l'étape 3 :

```bash
flutter pub add camera google_mlkit_face_detection speech_to_text
```

## Apparence et langue

Dans Profil → Apparence et langue :

- **Thème** : automatique (comme le téléphone), clair, sombre ou noir pur.
  Le test d'acuité reste toujours en noir sur blanc (norme du test).
- **Langue** : celle du téléphone, français ou anglais.

Traduction : le français est la langue source. Chaque texte passe par
`tr('…')` (`lib/l10n/tr.dart`) ; l'anglais est dans
`lib/l10n/strings_en.dart`. Un texte absent du dictionnaire reste en
français. Pour ajouter une langue (l'arabe, par exemple), créer un
dictionnaire sur le même modèle et l'ajouter dans `tr.dart`.

## Mode Recherche (Supabase)

0. Passer `researchModeEnabled` à `true` dans `lib/research/research_service.dart` et décommenter la permission INTERNET dans `AndroidManifest.xml`.
1. Créer un projet sur supabase.com, puis exécuter `supabase/schema.sql`
   dans l'éditeur SQL. L'application peut seulement **ajouter** des lignes ;
   seule la clé de service (côté chercheurs) permet de les lire.
2. Lancer l'app avec l'adresse et la clé publique du projet :

   ```bash
   flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
               --dart-define=SUPABASE_ANON_KEY=xxxx
   ```

   Sans ces valeurs, le mode Recherche s'affiche mais n'envoie rien.
3. Analyse : exporter les tables `participants` et `daily_aggregates` en CSV,
   puis :

   ```bash
   pip install pandas statsmodels
   python research/analysis.py participants.csv daily_aggregates.csv
   python research/analysis.py --demo   # données fictives, pour tester
   ```

Avant toute ouverture au public : avis d'un comité d'éthique, déclaration
à la CNDP (loi 09-08), et note d'information validée.

## Points d'attention pour la publication

- **Score de défilement** : il repose sur un service d'accessibilité.
  Google Play encadre strictement cet usage ; la fonction devra sans doute
  rester réservée à une version « recherche » distribuée hors Play Store.
- **Test d'acuité** : outil de dépistage, pas un dispositif médical. Ne pas
  le présenter comme un diagnostic.
