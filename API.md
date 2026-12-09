# 📡 Contrat API — Smart Greenhouse

> **Document de référence commun** (frontend, backend, IoT).
> Définit **chaque endpoint**, le format JSON exact et les règles d'authentification.
> Version : basée sur la **PR #4** (`feature/backend-api-platform`).
> Dernière mise à jour : 29/11/2026.

---

## 1. Base

| | |
|---|---|
| **URL prod** | `https://smart-greenhouse-api-em2b.onrender.com` |
| **Format** | JSON (`Content-Type: application/json`) encodage UTF-8 |
| **CORS** | Origine frontend autorisée : `https://smart-greenhouse-frontend.onrender.com` (preflight `OPTIONS` → 204) |
| **Frontend** | `AppConfig.apiBaseUrl` (injecté au build — ne jamais coder l'url en dur) |

### Toutes les réponses d'erreur ont la même forme

```json
{
  "error": {
    "code": "validation_failed",
    "message": "Donnees invalides",
    "details": [
      { "field": "name", "message": "Le nom de l'appareil est obligatoire" }
    ]
  }
}
```

`details` est absent pour la plupart des erreurs (uniquement pour les échecs de validation).

---

## 2. Authentification — 2 mécanismes

### 2.1 Utilisateur (frontend) → **JWT**

```
POST /api/login
```

| | |
|---|---|
| Corps | `{ "email": "amel@example.com", "password": "serre2026" }` |
| Succès | `200` + `{ "token": "<JWT>" }` |
| Échec | `401` `{"error":{"code":"...","message":"..."}}` |
| Ensuite | Toutes les requêtes utilisateurs portent : `Authorization: Bearer <JWT>` |

> ⚠️ Le token expire (config Lexik par défaut : 1 h). Après expiration : re-login.
> Côté Flutter : stocker dans `flutter_secure_storage`, jamais en clair dans SharedPreferences.

### 2.2 Appareil IoT (ESP32 / simulateur) → **jeton d'appareil**

```
X-Device-Token: <deviceToken>
```

- Le jeton est **donné une seule fois**, à la création de l'appareil (champ `deviceToken` de `POST /api/devices`)
- Stocké en base **uniquement sous forme de hash SHA-256** (RG8)
- **Ne porte jamais `Authorization`** : c'est un autre mécanisme

### 2.3 Routes publiques (aucun token)

`GET /` · `GET /api/health` · `GET /health` · `POST /api/login` · `POST /api/measurements` · `GET|POST /api/devices/{id}/commands` · `PATCH /api/commands/{id}`
*(les 3 dernières sont « publiques » mais **exigent** le jeton d'appareil en header — voir plus bas)*

---

## 3. Endpoints UTILISATEUR (JWT requis)

### 3.1 Appareils — `/api/devices`

| Méthode | Route | Rôle | Succès |
|---|---|---|---|
| `GET` | `/api/devices` | Lister **mes** appareils | `200` |
| `POST` | `/api/devices` | Créer un appareil (+4 capteurs par défaut) | `201` |
| `GET` | `/api/devices/{id}` | Détail d'un appareil | `200` |
| `PUT` | `/api/devices/{id}` | Modifier (nom, lieu, actif) | `200` |
| `DELETE` | `/api/devices/{id}` | Supprimer | `204` |

**`GET /api/devices` → `200`**

```json
[
  {
    "id": 1,
    "name": "Serre A",
    "location": "Toit",
    "isActive": true,
    "lastSeenAt": "2026-11-29T14:03:12+00:00",
    "createdAt": "2026-11-29T10:00:00+00:00"
  }
]
```

**`POST /api/devices`**

```json
{ "name": "Serre A", "location": "Toit", "isActive": true }
```

→ `201` + header `Location: /api/devices/1`, corps :

```json
{
  "id": 1, "name": "Serre A", "location": "Toit", "isActive": true,
  "lastSeenAt": null, "createdAt": "2026-11-29T10:00:00+00:00",
  "deviceToken": "9f3c...64 hex ...a1"
}
```

> 🔑 **`deviceToken` n'est renvoyé qu'une fois** (à la création) → à copier immédiatement
> dans `secrets.h` de l'ESP32 / le simulateur. Jamais récupérable ensuite.
>
> La création crée aussi **automatiquement les 4 capteurs** (Tableau 9.6) :
> `temperature` (°C), `air_humidity` (%), `light` (%), `soil_moisture` (%).

**Erreurs** : `422` si `name` manquant/vide · `404` appareil introuvable · `403` appareil d'un autre utilisateur.

---

### 3.2 Historique des mesures — `GET /api/devices/{id}/measurements`

| Paramètre query | Défaut | Bornes |
|---|---|---|
| `limit` | 50 | 1 … 500 |
| `sensor` | tous | `temperature` \| `air_humidity` \| `light` \| `soil_moisture` |
| `from` | — | ISO 8601 |
| `to` | — | ISO 8601 |

**`200`** (tri : mesures les plus récentes d'abord)

```json
[
  {
    "id": 42,
    "deviceId": 1,
    "sensor": "temperature",
    "value": 21.4,
    "unit": "°C",
    "measuredAt": "2026-11-29T14:00:00+00:00"
  }
]
```

Erreurs : `404` appareil introuvable · `403` pas le propriétaire · `401` sans JWT.

---

### 3.3 Commandes (envoyées par l'utilisateur) — `POST /api/devices/{id}/commands`

```json
{ "actuator": "pump", "action": "on", "durationSeconds": 30 }
```

| Champ | Requis | Valeurs |
|---|---|---|
| `actuator` | ✅ | `pump` \| `led` \| `fan` \| `servo` |
| `action` | ✅ | `on` \| `off` |
| `durationSeconds` | ❌ | entier 1…1800 |

**`201`** + `Location: /api/commands/7`

```json
{
  "id": 7, "deviceId": 1, "actuator": "pump", "action": "on",
  "durationSeconds": 30, "status": "pending",
  "createdAt": "2026-11-29T14:05:00+00:00", "executedAt": null
}
```

Erreurs : `422` (valeurs invalides, détail par champ) · `404` · `403`.

---

## 4. Endpoints IoT (jeton d'appareil)

### 4.1 Envoyer des mesures — `POST /api/measurements`

> C'est l'entrée des données du projet : **l'ESP32 / le simulateur** pousse ici.
> En-tête **`X-Device-Token`** obligatoire (pas de JWT).

```json
{
  "readings": [
    { "sensor": "temperature",   "value": 21.5 },
    { "sensor": "air_humidity",  "value": 60 },
    { "sensor": "light",         "value": 75 },
    { "sensor": "soil_moisture", "value": 40 }
  ],
  "measuredAt": "2026-11-29T14:00:00+00:00"
}
```

- `measuredAt` optionnel (ISO 8601, défaut = maintenant)
- `deviceId` optionnel : s'il est présent, il **doit** correspondre au jeton (`403` sinon)

**Plages valides** (sinon `422` avec le détail) :

| sensor | plage |
|---|---|
| `temperature` | -10 … 60 |
| `air_humidity` | 0 … 100 |
| `light` | 0 … 100 |
| `soil_moisture` | 0 … 100 |

**`201`**

```json
{ "statut": "enregistre", "count": 4, "measuredAt": "2026-11-29T14:00:00+00:00" }
```

| Code | Cas |
|---|---|
| `401` | header `X-Device-Token` manquant, jeton invalide, ou appareil inactif |
| `400` | JSON invalide / `readings` absent |
| `403` | `deviceId` ≠ appareil du jeton |
| `409` | mesure **déjà enregistrée** pour ce capteur à cet instant (anti-doublon RG4) |
| `422` | capteur inconnu, valeur non numérique, hors plage, capteur non configuré |

> ✅ La création met aussi à jour `lastSeenAt` de l'appareil (visible dans le dashboard).

### 4.2 Lister les commandes en attente — `GET /api/devices/{id}/commands`

- Header **`X-Device-Token`** (l'appareil récupère ce qu'il doit exécuter)
- Query optionnelle : `?status=pending` (ou `executed`, `failed`)
- → `200` : tableau de commandes (même forme que §3.3)

### 4.3 Accuser exécution — `PATCH /api/commands/{id}`

- Header **`X-Device-Token`**
- Corps : `{ "status": "executed" }` ou `{ "status": "failed" }`
- → `200` : commande mise à jour (`executedAt` renseigné si `executed`)
- Erreurs : `401` jeton manquant/invalide · `404` commande introuvable · `403` commande d'un autre appareil · `422` statut invalide

---

## 5. Santé

```http
GET /api/health   →  200  {"status":"ok","service":"smart-greenhouse-api","environment":"prod","database":"up","time":"..."}
                     503  si la base est injoignable ("database":"down")
GET /             →  200  toujours (health check Render) — voir ci-dessous
```

### `GET /` — carte de l'API

Ce endpoint sert **deux rôles** distincts, volontairement séparés :

1. **Health check Render** : Render juge le service sain si `/` renvoie 2xx/3xx.
   Il répond donc **toujours 200**, même si la base est en panne — sinon une
   panne de base déclencherait une boucle de redémarrage. L'état réel de la
   base est porté par `/api/health` (503 en cas de panne).
2. **Carte des endpoints** : la liste est **dérivée automatiquement** des
   routes Symfony — impossible d'oublier de la mettre à jour.

```http
GET /  →  200
{
  "service":      "smart-greenhouse-api",
  "status":       "ok",
  "environment":  "prod",
  "version":      "dev",
  "time":         "2026-12-09T00:11:26Z",
  "endpoints":    [ {"path": "/api/devices", "methods": ["GET","POST"]}, ... ],
  "health":       "/api/health",
  "documentation": "API.md"
}
```

- `endpoints` : **trié par chemin**, déterministe (donc mis en cache possible),
  méthodes `HEAD` exclues, routes internes Symfony (`_profiler`, `_wdt`,
  `_error`, `_fragment`) exclues, `GET /` ne se liste pas lui-même.
- `version` : variable `APP_VERSION`, sinon champ `version` de `composer.json`,
  sinon `"dev"`.
- Aucune donnée sensible publiée : seuls chemins et méthodes HTTP, déjà
  décrits dans ce document.

---

## 6. Codes HTTP utilisés

| Code | Signification |
|---|---|
| `200` / `201` / `204` | OK / créé / supprimé |
| `400` | JSON malformé |
| `401` | Non authentifié (JWT ou jeton appareil absent/invalide) |
| `403` | Authentifié mais accès refusé (propriétaire / jeton) |
| `404` | Ressource introuvable |
| `409` | Conflit (mesure déjà enregistrée) |
| `422` | Validation échouée (détails dans `error.details`) |
| `503` | Base de données injoignable |

---

## 7. Exemples Flutter (à recopier tel quel)

```dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';

/// Connexion : renvoie le JWT ou null.
Future<String?> login(String email, String password) async {
  final res = await http.post(
    Uri.parse('${AppConfig.apiBaseUrl}/api/login'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'email': email, 'password': password}),
  );
  if (res.statusCode != 200) return null;
  return jsonDecode(res.body)['token'] as String;
}

/// Appel authentifié (JWT).
Future<List<dynamic>> fetchDevices(String token) async {
  final res = await http.get(
    Uri.parse('${AppConfig.apiBaseUrl}/api/devices'),
    headers: {'Authorization': 'Bearer $token'},
  );
  // 401 -> token expire : re-login
  return res.statusCode == 200 ? jsonDecode(res.body) as List : [];
}
```

```bash
# Côté simulateur / ESP32
curl -X POST https://smart-greenhouse-api-em2b.onrender.com/api/measurements \
  -H 'Content-Type: application/json' \
  -H 'X-Device-Token: <deviceToken>' \
  -d '{"readings":[{"sensor":"temperature","value":21.5}]}'
```

---

## 8. ⚠️ Lacunes connues (à combler — ne pas les inventer côté frontend)

| # | Lacune | Impact | Statut |
|---|---|---|---|
| 1 | **`POST /api/register` absent** — la route est prévue dans `security.yaml` mais aucun contrôleur | Impossible de créer un utilisateur depuis l'app | À faire (backend) — en attendant : **seed** avec un compte admin |
| 2 | **`GET /api/me` absent** — `/api/login` ne renvoie que le token | Le frontend ne connaît pas le nom/id de l'utilisateur connecté (modèle `Utilisateur` non rempli) | À faire (backend) : `GET /api/me` → `{id, email, fullName}` |
| 3 | **Pas d'endpoint capteurs** (`GET /api/devices/{id}/sensors`) | Le détail d'appareil ne peut pas lister ses 4 capteurs (uniquement via l'historique des mesures) | Optionnel |
| 4 | **Base vide** (aucun user/device) | Rien à afficher dès le branchement | Seed à faire |
| 5 | **Clés JWT absentes de Render** | `/api/login` échouera en prod tant qu'elles ne sont pas générées au deploy | En cours (PR DevOps) |

---

## 9. Flux complet attendu (schéma)

```
┌────────────┐  POST /api/login (email+password)   ┌─────────────┐
│  Frontend  │ ───────────────────────────────────►│     API     │
│  (Anwer)   │ ◄───────────────────────────────────│  (Symfony)  │
│            │  { token }  →  Bearer sur chaque appel│             │
└────────────┘                                     └──────┬──────┘
                                                          │
┌────────────┐  POST /api/measurements (X-Device-Token)   │
│ ESP32 /    │ ──────────────────────────────────────────►│
│ simulateur │ ◄──────────────────────────────────────────│
│            │  GET .../commands (liste à executer)       │  ┌──────────┐
└────────────┘  PATCH /api/commands/{id} (executed)       │  │   BDD    │
                                                          └─►│ Postgres │
                                                             └──────────┘
```
