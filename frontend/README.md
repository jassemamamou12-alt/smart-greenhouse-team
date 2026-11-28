# Smart Greenhouse — Frontend Flutter

Application Flutter (web) de la serre connectée **Smart Greenhouse**.

## Prérequis

- Flutter **3.50+** (`flutter --version`)
- Le backend tourne sur `http://localhost:8000` (`docker compose up` à la racine)

## Démarrage

```
cd frontend
flutter pub get
flutter run -d chrome
```

Compte de démonstration (données simulées) : `amel@example.com` / `serre2026`

## Configuration de l'API

L'URL de l'API est injectée **au moment du build** via `--dart-define` :

```
# Local (valeur par défaut : http://localhost:8000)
flutter run -d chrome

# Contre l'API de production Render
flutter build web --release --dart-define=API_URL=https://smart-greenhouse-api-em2b.onrender.com
```

La variable est lue dans [`lib/config.dart`](lib/config.dart).

## Structure

Architecture en couches du chapitre 16 : chaque couche ignore les
détails de celle du dessous. **Les écrans n'appellent jamais le
réseau**, ils lisent un provider ; seul `services/` touche à HTTP.

```
lib/
├── config.dart                 # URL de l'API (String.fromEnvironment)
├── main.dart                   # MultiProvider + thème + routes nommées
├── models/                     # COUCHE 1 — structure des données (fromJson/toJson)
│   ├── device.dart             #   appareil (serre) : emplacement, état, capteurs
│   ├── sensor.dart             #   temperature | air_humidity | light | soil_moisture
│   ├── measurement.dart        #   valeur + unité + measuredAt (ISO 8601)
│   ├── command.dart            #   commande d'actionneur (pending/executed/failed)
│   └── utilisateur.dart        #   compte connecté
├── providers/                  # COUCHE 2 — état partagé (ChangeNotifier)
│   ├── auth_provider.dart      #   session : connexion / déconnexion simulées
│   └── devices_provider.dart   #   appareils, mesures, commandes, ChargementEtat
├── screens/                    # COUCHE 3 — les 7 écrans
│   ├── login_screen.dart       #   1. connexion (formulaire + validation)
│   ├── dashboard_screen.dart   #   2. tableau de bord (résumé + dernières mesures)
│   ├── device_list_screen.dart #   3. liste des serres
│   ├── device_details_screen.dart # 4. détail : infos + commandes + capteurs
│   ├── sensor_screen.dart      #   5. valeur courante + seuil + min/moy/max
│   ├── measurement_screen.dart #   6. historique chronologique
│   └── settings_screen.dart    #   7. réglages + déconnexion
├── widgets/                    # COUCHE 4 — composants réutilisables
│   ├── capteurs.dart           #   icônes, libellés, seuils et couleurs centralisés
│   ├── carte_appareil.dart     #   carte de serre (Dashboard + liste)
│   ├── badge_statut_api.dart   #   pastille API en ligne / hors ligne
│   └── etat_vide.dart          #   état vide / erreur + « Réessayer »
└── services/                   # COUCHE 5 — réseau (chapitre 17)
    └── api_client.dart         #   client HTTP (health, getJson)
test/
└── widget_test.dart            # 10 tests, sans appel réseau (client factice)
```

## Navigation

| Type | Écrans | Usage |
| --- | --- | --- |
| Routes nommées `/login`, `/dashboard`, `/devices`, `/settings` | sans paramètre | déclarées dans `main.dart` |
| `Navigator.push` + constructeur | détail, capteur, historique | transmettent `deviceId` / `sensor` |
| `pushReplacementNamed` | Login → Dashboard | empêche le retour arrière vers la connexion |
| `pushNamedAndRemoveUntil` | déconnexion → Login | vide toute la pile de navigation |

## État de chargement

Tout écran qui dépend de données affiche l'un des quatre états de
`ChargementEtat` (`initial`, `enCours`, `succes`, `erreur`) : jamais
d'écran vide sans explication.

## Tests & analyse

```
flutter analyze
flutter test
```

> La CI GitHub (`App Flutter` + `Build Flutter Web`) exécute exactement ces deux commandes à chaque PR.
>
> ⚠️ Dans cet environnement, `package:flutter/material.dart` est déprécié :
> importer **`package:material_ui/material_ui.dart`** (c'est ce que fait le squelette).

## Convention de travail

~~~
git checkout development && git pull
git checkout -b feature/nom-courte
# ... modifications ...
git push -u origin feature/nom-courte
# → ouvrir une PR vers `development`
~~~

**Jamais de push direct sur `development`, `main` ou `prod`.**

## Prochaine étape (chapitre 17)

Remplacer l'intérieur de `DevicesProvider.charger()` et
`AuthProvider.connecter()` par de vrais appels HTTP (`services/`) :
**aucun écran ne devra changer**.
