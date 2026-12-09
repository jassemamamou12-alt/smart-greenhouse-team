# Guide de migration — Smart Greenhouse (15 → 18 décembre 2026)

> ⛔ **Aucune étape de ce guide n'est exécutée sans autorisation explicite.**
> ⛔ **`DATABASE_URL` n'est modifiée qu'en dernier, et seulement après autorisation.**
> ⛔ **La base Render n'est jamais supprimée avant validation complète.**

**Périmètre :** expiration de la base Render le **21/12/2026**.
**Cible proposée :** Neon — PostgreSQL **18.7**, plan Free, 1 Go.
**Plan B :** Render Starter (~6 $/mois) — voir §9.

---

## 0. Prérequis (avant le 15/12)

| # | Condition | Vérification |
|---|---|---|
| 1 | Décision d'hébergeur **tranchée** | avant le **18/12** |
| 2 | Sauvegarde du jour **validée** (SHA + `pg_restore --list`) | `POSTGRESQL_BACKUP_GUIDE.md` |
| 3 | Test de restauration **réussi** | ✅ **fait le 07/12** (avancé) — `POSTGRESQL_RESTORE_GUIDE.md` |
| 4 | Dump final disponible | nom horodaté UTC |
| 5 | Accès au dashboard Render **en lecture** | — |

---

## 1. Création de la nouvelle base

### Option A — Neon (recommandé)

1. Créer un compte (aucune carte bancaire).
2. **New project** :
   - **PostgreSQL version : 18** (défaut) — doit être **18.7** pour coller à Render
   - Région : **Frankfurt (eu-central-1)** — même zone que l'API
   - Nom : `smart-greenhouse`
3. Noter les **deux** hôtes fournis :
   - **Direct** (TCP, pour `pg_dump`/`pg_restore`/`psql`)
   - **Pooled** (pour l'application, port 5432/443)
4. Créer un rôle dédié à la migration, ou utiliser le rôle par défaut.

### Option B — Render Starter (plan B)

1. Dashboard Render → **New** → **PostgreSQL**
2. Plan **Starter**, région **Frankfurt**
3. Récupérer l'**Internal Database URL**

> ⚠️ Aucune de ces opérations n'a été réalisée. **Création soumise à autorisation.**

---

## 2. Configuration réseau et SSL

| Exigence | Neon | Render Starter |
|---|---|---|
| Transport | **TLS obligatoire** | TLS interne |
| Port | 5432 (TCP) ou 443 (pooled) | 5432 |
| **SNI requis** | ✅ **oui** — libpq ≥ 14 | non |
| Accessible depuis Render | ✅ **oui** (sortie internet) | ✅ (réseau interne Render) |

### Point d'attention SNI

Neon route les connexions par **Server Name Indication** dans le TLS.

- `psql` 16 ✅ et `postgres:18-alpine` ✅ supportent SNI.
- **À valider absolument avant de trancher** : la connexion **PHP/pdo_pgsql**
  de l'API Symfony. Test à faire sur une instance de test, **jamais** en
  modifiant `DATABASE_URL` de production.

```powershell
# Test SNI depuis la machine (lecture seule)
docker run --rm -e PGPASSWORD=<mot-de-passe> postgres:18-alpine `
  psql "<URL_NEON_SSL>" -c "SELECT version();"
```

### Chaine de confiance

`sslmode=require` suffit pour le transport. Pour une vérification d'identité
stricte : `sslmode=verify-full` + le racine CA fourni par l'hébergeur.

---

## 3. Restauration du dump

**Toujours avec l'image PostgreSQL 18**, jamais le `pg_restore` 16 local.

```powershell
$d = 'C:\Users\jasse\backups\smart-greenhouse'
$nom = 'smart-greenhouse-db_AAAAMMJJ-HHMM_utc.dump'
$url = '<URL_DE_LA_NOUVELLE_BASE>'      # jamais affichee

# 1. Integrite
Get-FileHash "$d\$nom" -Algorithm SHA256

# 2. pg_restore --list avant (archive complete ?)
docker run --rm -v "${d}:/backup:ro" postgres:18-alpine `
  pg_restore --list "/backup/$nom"

# 3. Restauration
$url | docker run --rm -i -v "${d}:/backup:ro" postgres:18-alpine `
  sh -c 'read -r U; exec pg_restore --no-owner --no-privileges --dbname="$U" "/backup/'"$nom"'"'
```

> L'URL passe par **stdin**, jamais dans la ligne de commande.

**Conditions de réussite :** `pg_restore` exit **0**, et les avertissements
du type `role … does not exist` sont **normaux** grâce à `--no-owner`.

---

## 4. Vérification des données

Exécuter le script de l'étape 2 adapté, ou la checklist de
`POSTGRESQL_RESTORE_GUIDE.md` §4, contre la **nouvelle** base.

| Contrôle | Attendu |
|---|---|
| Tables | **6** |
| Migrations Doctrine | **3** |
| Contraintes | **42** (6 PK · 5 FK · 3 CHECK · 28 NOT NULL) |
| Index | **15** |
| `users` / `devices` / `sensors` | **1 / 3 / 12** |
| `commands` | 0 |
| `measurements` | **= `MAX(id)` du dump de migration** |
| Relations orphelines | **0 / 5** |
| SHA-256 du dump | **inchangé après restauration** |

> ⚠️ Le compteur `measurements` sera **inférieur** à la valeur de Render si
> le flux live continue de tourner pendant la fenêtre de migration. C'est
> **normal** : voir §8 pour rattraper l'écart.

---

## 5. Vérification des séquences

```sql
SELECT 'users', last_value, is_called FROM users_id_seq
UNION ALL SELECT 'devices',      last_value, is_called FROM devices_id_seq
UNION ALL SELECT 'sensors',      last_value, is_called FROM sensors_id_seq
UNION ALL SELECT 'measurements', last_value, is_called FROM measurements_id_seq
UNION ALL SELECT 'commands',     last_value, is_called FROM commands_id_seq;

SELECT max(id) FROM measurements;
```

**Critère de validation :** pour chaque table,
`prochain id = MAX(id) + 1`.

- `is_called = true`  → `last_value = MAX(id)`
- `is_called = false` → `last_value = MAX(id) + 1`

**Si un écart est constaté** : montrer les résultats, obtenir une autorisation,
puis — **uniquement sur la nouvelle base** :

```sql
SELECT setval(pg_get_serial_sequence('measurements', 'id'),
              COALESCE((SELECT MAX(id) FROM measurements), 0) + 1, false);
```

**Jamais sur Render.**

---

## 6. Tests Symfony

Sur une **instance de préproduction**, pas en production :

```powershell
cd backend
php bin/console doctrine:migrations:status       # 3 migrations, toutes appliquees
php bin/console doctrine:schema:validate         # Mapping + schema OK
php bin/console cache:clear --env=prod
```

- [ ] `doctrine:migrations:status` → **0 migration en attente**
- [ ] `doctrine:schema:validate` → mapping et schéma **valides**
- [ ] Aucune erreur `InvalidPlatformVersion`
- [ ] `server_version: '16'` (`doctrine.yaml:14`) **inchangé** — Doctrine ne
      sonde pas le serveur, le réglage vaut pour toute version ≥ 16

---

## 7. Tests des endpoints API

```powershell
# Sante
Invoke-RestMethod 'https://<API>/api/health'          # database=up

# Authentification
POST /api/login     -> 200 + JWT
GET  /api/devices   -> 200, totalItems=3
GET  /api/sensors   -> 200, totalItems=12
GET  /api/users     -> 200, totalItems=1
GET  /api/measurements -> 200
GET  /api/devices/1/measurements -> 200

# Ancien bug de Content-Type (regression)
POST /api/measurements  Content-Type: application/json     -> 401 (pas 415/500)
POST /api/measurements  Content-Type: application/ld+json  -> 401
POST /api/measurements  Content-Type: text/plain           -> 401 (pas 415)
POST /api/measurements  sans X-Device-Token                -> 401
```

- [ ] Toutes les réponses **200/401 attendues**, aucune **500**
- [ ] `totalItems` = valeurs ci-dessus
- [ ] Aucun `hydra:totalItems` (les clés sont **`totalItems`** / **`member`**)

---

## 8. Tests Flutter

- [ ] Écran de connexion, identifiants pré-remplis
- [ ] Login → Dashboard : **3 serres** affichées
- [ ] Détail d'une serre → capteurs (4 par serre)
- [ ] Historique de mesures chargé
- [ ] Envoi d'une commande → statut `pending`
- [ ] Polling toutes les 15 s sans erreur console
- [ ] APK Android installé et connecté (`SmartGreenhouse-1.1.0.apk`)
- [ ] `GET /` et `/api/docs` joignables

---

## 9. Rattrapage du flux live (optionnel mais recommandé)

Pendant la fenêtre de migration, le client ESP32/simulateur continue d'écrire
dans l'**ancienne** base.

**Procédure :**

1. Couper temporairement l'envoi (si possible), **ou**
2. Après bascule, rejouer un dernier `pg_restore` des seules tables
   `measurements` et `devices.last_seen_at`, **ou**
3. Accepter l'écart et le documenter.

**Chaque option doit être présentée et validée avant exécution.**

---

## 10. Mise à jour de `DATABASE_URL` — ⛔ AUTORISATION OBLIGATOIRE

> **Cette étape n'est exécutée que sur ordre exprès.**

### Séquence imposée

1. ✅ Étapes 1 à 9 **toutes** validées
2. ✅ Sauvegarde de la base **source** effectuée
3. ✅ Sauvegarde de la base **cible** effectuée
4. ✅ **Autorisation explicite obtenue**
5. ⬜ Modification de `DATABASE_URL` (Dashboard Render → Environment)
6. ⬜ Redéploiement / restart de l'API
7. ⬜ Reprise des tests des §7 et §8

### En cas d'échec

**Ne pas itérer.** Appliquer §11 (retour arrière) et consigner le problème.

---

## 11. Procédure de retour arrière

| Situation | Action |
|---|---|
| La nouvelle base ne répond pas | **Remettre l'ancienne `DATABASE_URL`** — elle est inchangée et la base Render est **toujours là** |
| Données manquantes | Rejouer le dump sur la nouvelle base |
| Erreur Doctrine | Vérifier `server_version`, puis revenir en arrière |
| Timeout / SNI | basculer sur le **plan B** (Render Starter) |

**Garantie :** tant que la validation n'est pas complète, **rien n'est supprimé**
côté Render. Le retour arrière consiste uniquement à remettre l'ancienne valeur
de `DATABASE_URL` et à redémarrer l'API.

---

## 12. Plan B — Render Starter (~6 $/mois)

Si Neon échoue au test de connexion PHP, ou pour le zéro-risque :

1. Créer une base **Starter** dans Render, région **Frankfurt**
2. Restauration du dump (§3)
3. Vérifications §4, §5
4. `DATABASE_URL` = **Internal URL** → **quasi aucune différence** avec l'existant
5. Autorisation puis bascule (§10)

**Avantage :** réseau interne conservé, aucun SNI, aucune exposition publique,
PITR 3 jours inclus.
**Inconvénient :** ~6 $/mois.

---

## 13. Check-list finale de validation

- [ ] Nouvelle base créée, même version PostgreSQL (**18.7**)
- [ ] SSL/SNI validés depuis un client réel **et** depuis PHP
- [ ] Dump restauré, SHA-256 inchangé
- [ ] 6 tables · 3 migrations · 42 contraintes · 15 index
- [ ] Relations orphelines : **0**
- [ ] Séquences cohérentes (`MAX(id)+1`)
- [ ] Tests Symfony OK
- [ ] Tests API OK (y compris les 3 Content-Type)
- [ ] Tests Flutter + APK OK
- [ ] Sauvegarde **avant** et **après** la bascule
- [ ] `DATABASE_URL` modifiée **avec autorisation**
- [ ] **Base Render non supprimée**
- [ ] Retour arrière testé au moins une fois
