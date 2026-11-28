# CONTRIBUTING — Smart Greenhouse

Guide pratique pour contribuer au projet.
Le [`README.md`](README.md) couvre l'équipe et la vision d'ensemble ;
ce document décrit la **procédure quotidienne**.

---

## 1. Prérequis

| Outil | Version | Rôle |
|---|---|---|
| Git | 2.40+ | gestion de version |
| Docker Desktop | récent | backend (Symfony + PostgreSQL) en local |
| PHP | 8.4 | exécuter Symfony et PHPUnit hors Docker |
| Composer | 2 | dépendances PHP |
| Flutter | **3.50.0** (stable) | frontend — version épinglée, identique à Render |
| Dart | 3.14.0 | fourni par Flutter |

> La version Flutter doit rester **identique entre les postes et Render** :
> `scripts/build-frontend.sh` clone le tag `3.50.0`. Une divergence de
> version produirait des builds non reproductibles.

---

## 2. Première installation

```bash
git clone https://github.com/jassemamamou12-alt/smart-greenhouse-team.git
cd smart-greenhouse-team
```

### Backend (API Symfony)

```bash
docker compose up --build
```

| Service | URL / coordonnées |
|---|---|
| API | <http://localhost:8000/api/health> |
| Health check court | <http://localhost:8000/health> |
| BDD | `postgresql://app:app@localhost:5432/greenhouse` |

La base est **créée automatiquement** : rien à configurer.
`docker compose` installe aussi les dépendances de **dev** (voir plus bas).

### Frontend (Flutter)

```bash
cd frontend
flutter pub get
flutter run -d chrome
```

`API_URL` vaut `http://localhost:8000` par défaut (`String.fromEnvironment`),
ce qui correspond à l'API locale.

---

## 3. Flux de branches

```
feature/xxx  ──PR──▶  development  ──PR──▶  preprod  ──PR──▶  prod
```

| Branche | Rôle | Protégée | Approbations | Checks requis |
|---|---|---|---|---|
| `development` | intégration quotidienne | ✅ | 1 | 4 |
| `preprod` | recette, version candidate | ✅ | 1 | 4 |
| `prod` | code réellement en production | ✅ | 1 | 4 |
| `main` | point de synchronisation | ✅ | 1 | 4 |

**Règles non négociables :**

- Jamais de `push` direct sur `development`, `preprod` ou `prod` : tout passe par une PR.
- `main` n'est **jamais** une base de PR : c'est un miroir de synchronisation.
- Pas de `push --force` sur les branches protégées (`non_fast_forward`).
- La suppression des branches protégées est interdite.
- **Impossible d'approuver sa propre PR** : un autre membre avec accès
  *write* doit donner l'approbation (`Anwerbr`, `youssefhml`, `troudi123`).

---

## 4. Créer une contribution

```bash
# 1. Mettre development à jour
git checkout development
git pull origin development

# 2. Créer la branche de travail
git checkout -b feature/sujet-court

# 3. Travailler, puis commiter (voir §6)

# 4. Vérifier localement avant de pousser
#    (voir §5 — mêmes commandes que la CI)

# 5. Pousser et ouvrir la PR
git push -u origin feature/sujet-court
```

Ouvrez ensuite une PR sur **`development`** (pas sur `main`).

**Définition de « terminé » :**

- [ ] Les 4 checks CI sont verts
- [ ] Au moins **1 approbation** obtenue
- [ ] Tests ajoutés ou mis à jour si la logique change
- [ ] Aucun secret ni fichier de build dans le diff

---

## 5. Les 4 checks CI

| Check | Workflow | Ce qu'il vérifie |
|---|---|---|
| **API Symfony** | `ci-backend.yml` | `composer validate`, `lint:container`, `lint:yaml`, `debug:router`, création de la base de tests, **`phpunit`** |
| **Build Docker** | `ci-backend.yml` | `docker build` (valide le `Dockerfile`) |
| **App Flutter** | `ci-frontend.yml` | `flutter analyze` + `flutter test` |
| **Build Flutter Web** | `ci-frontend.yml` | `flutter build web --release` + présence de `index.html` |

Un check **strict** est exigé : si `development` avance pendant que ta PR
tourne, tu dois **mettre à jour la branche** avant le merge.

---

## 6. Lancer les tests en local

### Backend

```bash
# Via Docker (recommandé — rien à installer)
docker exec greenhouse-api php vendor/bin/phpunit

# Ou en local
cd backend
composer install
php vendor/bin/phpunit
```

> Les tests tournent en `APP_ENV=test` et Doctrine ajoute le suffixe
> `_test` au nom de base. En local, `docker compose` crée `greenhouse_test`
> via `doctrine:database:create --if-not-exists`.

Vérification rapide de tout le backend (identique à la CI) :

```bash
cd backend
composer validate --no-check-publish
php bin/console lint:container
php bin/console lint:yaml config
php bin/console debug:router
php bin/console doctrine:database:create --if-not-exists
php vendor/bin/phpunit
```

### Frontend

```bash
cd frontend
flutter analyze --no-fatal-infos
flutter test
flutter build web --release
```

Ou, exactement comme Render le fait :

```bash
bash scripts/build-frontend.sh
```

---

## 7. Règles de code et de commit

- Messages de commit en **français**, détaillés : un sujet clair, puis un
  corps qui explique **le pourquoi** et comment c'est vérifié.
- Un commit = **une idée cohérente**. Pas de « fix + feature » mélangés.
- Chaque nouvelle logique métier s'accompagne d'un test.
- `backend/` = Symfony 7.4 (PHP 8.4) · `frontend/` = Flutter 3.50.
- Respecter l'arborescence existante (`src/Controller/Api/`,
  `src/EventSubscriber/`, `lib/services/`…).

### Ce qui ne se committe **jamais**

| Fichier | Raison |
|---|---|
| `.env.local`, `.env.*.local` | surcharge locale |
| `*.pem`, clés JWT | secrets |
| `vendor/`, `var/`, `build/`, `.dart_tool/` | artefacts générés |
| `*.sql` contenant des données réelles | données personnelles |

> `backend/.env` est versionné **volontairement** : c'est le fichier
> d'exemple de Symfony. Il ne contient **aucun secret**
> (`APP_SECRET=` vide, `DATABASE_URL` = placeholder local).
> Les vraies valeurs vivent dans les variables d'environnement de **Render**.

---

## 8. Déploiement

| Composant | Hébergeur | Déclencheur |
|---|---|---|
| API Symfony | Render — Web Service (Docker) | push sur `main` |
| PostgreSQL | Render — PostgreSQL (plan Free) | — |
| Frontend Flutter | Render — **Static Site** (`render.yaml`) | push sur `development` si CI verte (`autoDeploy: checksPass`) |

Points d'attention :

- **Render n'a pas Flutter préinstallé** : c'est `scripts/build-frontend.sh`
  qui installe le SDK. Ne pas retirer cette étape du `buildCommand`.
- L'API doit autoriser le domaine du frontend via la variable
  `CORS_ALLOWED_ORIGINS` (sinon le navigateur bloque les appels).
- Le frontend reçoit son URL d'API à la compilation via
  `--dart-define=API_URL=…` : `String.fromEnvironment` est une constante
  **compile-time**, elle ne peut pas changer après le build.

---

## 9. Aide-mémoire git

```bash
git status
git add <fichiers>
git commit -m "sujet" -m "corps détaillé"
git pull --rebase origin development   # avant de pousser
git push origin feature/sujet-court
```

Pour mettre à jour une PR avec la dernière `development` :

```bash
git checkout feature/sujet-court
git merge development
git push
```
