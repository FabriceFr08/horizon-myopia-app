![Horizon — prévenir la myopie, au quotidien](docs/banniere.png)

# Horizon

**Une app Android pour prévenir la myopie au quotidien.** Horizon mesure les habitudes qui comptent pour la santé visuelle (lumière du jour, distance de lecture, pauses, écrans le soir) et aide à les améliorer, avec des outils simples et sans rien envoyer sur Internet.

> Horizon n'est pas un dispositif médical et ne pose aucun diagnostic. Elle ne remplace pas un examen par un professionnel de la vision (ophtalmologiste, optométriste).

*English summary: Horizon is an Android app (Flutter) that helps prevent myopia by measuring daily visual habits (outdoor light, reading distance, 20-20-20 breaks, late-night screen time) entirely on the device. The interface is available in French and English.*

---

## Pourquoi Horizon ?

La myopie progresse partout dans le monde, et nos habitudes y jouent un rôle : beaucoup de vision de près, peu de lumière du jour, des écrans tard le soir. Une partie de ces facteurs se corrige au quotidien.

Le projet est né d'une étude que j'ai menée en fin de formation auprès de 51 participants :

| Constat | Résultat |
|---|---|
| Participants myopes (diagnostic confirmé par un ophtalmologiste) | **54,9 %** |
| Pauses visuelles régulières | **3,9 %** seulement |
| Plus de 4 h d'écran par jour | **76,5 %** |
| Téléphone dans le noir chaque soir | **35,3 %** |
| Moins d'1 h par jour à l'extérieur | **25,4 %** |
| Consultation seulement en cas de gêne | **48 %** |

Ces chiffres décrivent un petit échantillon et ne se généralisent pas à toute la population. Ils montrent un écart net entre les recommandations et les habitudes réelles. Horizon cherche à réduire cet écart.

## Fonctionnalités

| | Outil | Ce qu'il fait |
|---|---|---|
| ☀️ | **Banque de lumière** | Compte le temps passé dehors (objectif : 2 h par jour). Le capteur de lumière indique si l'on est vraiment à la lumière du jour. |
| 📏 | **Distance de lecture** | La caméra avant estime la distance entre les yeux et l'écran ; le téléphone vibre sous 30 cm. |
| 💡 | **Audit d'éclairage** | Le capteur de lumière mesure l'éclairement du coin lecture, en lux (cible : 500 lux). |
| ⏱️ | **Pause 20-20-20** | Toutes les 20 min, regarder à 6 m pendant 20 s. Pause guidée, vérifiée par la caméra. |
| 🌙 | **Usage nocturne** | Temps d'écran par jour, dont la part après 22 h. |
| 📜 | **Score de défilement** *(expérimental)* | Mesure le rythme du scroll, sans lire aucun contenu. |
| 🔔 | **Rappels** | Pauses, lumière du jour et rappel du soir, aux heures choisies. |
| 🏆 | **Défis de la semaine** | Cinq défis pour transformer les conseils en habitudes. |
| 👁️ | **Contrôle rapide de la vue** | Dépistage simple de la vision de loin à 3 m, avec des « E » à la bonne taille après calibration de l'écran. |
| 📄 | **Rapport PDF** | Résumé des habitudes sur 7 ou 30 jours, à partager avec son professionnel de la vision. |

Au démarrage, un **passeport de risque** (six questions, environ une minute) adapte les conseils au profil de chacun. L'accueil résume la journée par un **score de santé visuelle** de 0 à 100.

L'app propose les thèmes clair, sombre et noir (pour les écrans OLED), en français ou en anglais.

## Captures d'écran

| Accueil | Lumière du jour | Distance de lecture | Éclairage |
|---|---|---|---|
| ![Accueil](docs/captures/accueil.png) | ![Banque de lumière](docs/captures/lumiere.png) | ![Distance de lecture](docs/captures/distance.png) | ![Audit d'éclairage](docs/captures/eclairage.png) |

| Usage nocturne | Rappels | Défis | Rapport |
|---|---|---|---|
| ![Usage nocturne](docs/captures/usage-nocturne.png) | ![Rappels](docs/captures/rappels.png) | ![Défis](docs/captures/defis.png) | ![Rapport](docs/captures/rapport.png) |

*Sur la capture de la distance de lecture, l'aperçu de la caméra a été masqué.*

## Vie privée

- **Tout reste sur le téléphone.** Les mesures sont stockées dans une base locale. L'app ne demande pas l'autorisation d'accès à Internet.
- **La caméra ne garde aucune image.** Une photo silencieuse par seconde est analysée sur le téléphone (ML Kit), puis effacée aussitôt.
- **Le temps d'écran est mesuré sans savoir quelles apps sont utilisées** : seuls les allumages et extinctions de l'écran sont pris en compte.
- **Le suivi du scroll ne lit aucun contenu** : il ne reçoit que les événements « défilement » et n'en garde que des compteurs par jour.
- **Le rapport n'est partagé que par l'utilisateur**, avec la personne de son choix.

## Comment ça marche

- **Distance de lecture** : la détection de visage repère les deux yeux. Leur écart moyen étant d'environ 62 mm, l'écart mesuré en pixels et la focale de la caméra donnent la distance. Une calibration à 40 cm, mesurés avec une règle, corrige les écarts propres à chaque personne et à chaque téléphone.
- **Éclairage et lumière du jour** : lecture du capteur de lumière ambiante. Un capteur de téléphone donne un ordre de grandeur, pas une mesure de laboratoire.
- **Temps d'écran** : événements « écran allumé / éteint » d'Android (`UsageStatsManager`), découpés minute par minute pour séparer le jour du soir.
- **Contrôle de la vue** : « E » orientés selon une progression logMAR. Leur taille est calculée pour 3 m à partir de la taille réelle de l'écran, mesurée avec une carte au format bancaire.

## Technologies

- **Flutter / Dart**, avec Riverpod pour l'état de l'app et SQLite (`sqflite`) pour les données locales
- **Kotlin** pour les fonctions propres à Android : capteur de lumière, temps d'écran, alarmes de rappel, service d'accessibilité
- **Google ML Kit** pour la détection de visage, et le paquet `camera`
- **`pdf` / `printing`** pour le rapport

```
lib/
  domain/      logique pure et testée : score, profil de risque, défis, contrôle de la vue
  data/        base SQLite et accès aux données
  services/    caméra et détection de visage
  platform/    lien avec le code Android
  state/       état partagé (Riverpod)
  features/    les écrans
  l10n/        traduction anglaise
android/app/src/main/kotlin/   code Android natif
test/                          tests automatiques
```

## Installer et lancer

Prérequis : Flutter 3.22 ou plus récent, Android Studio (SDK Android) et un téléphone Android (Android 9 ou plus récent conseillé : le temps d’écran en dépend).

```bash
git clone https://github.com/FabriceFr08/horizon-myopia-app.git
cd horizon-myopia-app
flutter pub get
flutter run                  # sur un téléphone branché en USB
flutter build apk --release  # pour générer l'APK
flutter test                 # tests automatiques
```

Le [guide de développement](docs/DEVELOPPEMENT.md) détaille l'installation sur Ubuntu, la configuration du téléphone et les erreurs fréquentes.

## Limites et suite du projet

- Les seuils du passeport de risque sont **provisoires** et doivent être validés avec des professionnels de la vision.
- Les mesures (distance, lux, contrôle de la vue) sont des **estimations** qui dépendent du téléphone et des conditions.
- Le contrôle de la vue **ne détecte pas tout** : myopie légère, astigmatisme ou hypermétropie peuvent passer inaperçus.
- **À venir** : un mode Recherche (participation volontaire et anonyme à une étude, déjà préparé dans le code mais désactivé), une version iOS et une évaluation avec des utilisateurs.

Vos retours sont les bienvenus : ouvrez une *issue* ou écrivez-moi.

## Auteur

**Komlan Fabrice ESSOVI**, opticien-optométriste et ingénieur logiciel, passionné de santé numérique, de technologies ophtalmiques et d'imagerie de l'œil.

## Licence

Code distribué sous licence MIT : voir [LICENSE](LICENSE).
