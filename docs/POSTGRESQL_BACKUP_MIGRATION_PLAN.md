# Smart Greenhouse — Plan de sauvegarde et de migration PostgreSQL

> **Statut au 07/12/2026** — document vivant, mis à jour à chaque étape franchie.
> **Aucun résultat de ce document n'est théorique** : tout ce qui est marqué
> « ✅ fait » a été réellement exécuté et sa sortie conservée.

---

## 1. Contexte

| | |
|---|---|
| Projet | Smart Greenhouse |
| Backend | Symfony 7.4 / PHP 8.4 |
| Frontend | Flutter Web + APK Android |
| Base | **PostgreSQL 18.7** sur Render (Frankfurt) |
| ⏰ **Expiration Render** | **21 décembre 2026** |
| 💀 **Suppression des données** | **~04 janvier 2027** (grâce de 14 jours) |
| Dépôt | `jassemamamou12-alt/smart-greenhouse-team` |
| Volume actuel | 2 232 mesures ≈ **20 Ko** de dump · ~110 o/mesure |
| Projection au 21/12 | ~35 000 mesures/jour ≈ **3,8 Mo/jour** ≈ **60 Mo** |

**Objectif** : ne perdre aucune donnée, disposer d'une restauration prouvée, et
migrer avant l'expiration — sans jamais risquer la base de production.

### 1.1 Ce qui se passe exactement le 21/12 (vérifié le 08/12/2026)

Deux dates distinctes, souvent confondues — sources :
[render.com/docs/free — *30-day limit*](https://render.com/docs/free#30-day-limit) et
[render.com/changelog](https://render.com/changelog/free-postgresql-instances-now-expire-after-30-days-previously-90).

| Jour | Événement | Conséquence réelle |
|---|---|---|
| **21/12/2026** | **Expiration** (30 jours après création) | La base devient **inaccessible** → l'API ne lit ni n'écrit plus : **service coupé**, mais les données **existent encore** |
| 21/12 → **04/01/2027** | **Période de grâce de 14 jours** | Données présentes mais **illisibles** tant que le plan n'est pas payant |
| **~04/01/2027** | Fin de la grâce | Render **supprime la base et toutes les données** — **définitif** |

> **Le 21/12, ce n'est pas la donnée qui meurt, c'est le service.** La donnée
> meurt **14 jours plus tard**. Cette fenêtre ne doit **jamais** servir de
> prétexte à reporter : la coupure de service seule suffit à rater une
> démonstration, et Render envoie des e-mails d'avertissement avant chaque seuil.

> ⚠️ **Le plan Free n'a AUCUNE sauvegarde**, « de quelque nature que ce soit ».
> Nos dumps sont la **seule** sauvegarde qui existe — c'est toute la
> justification de cette mission.

> 📄 **Livrable complet** (`strategie-expiration-bdd.md` + `.html` + `.pdf`,
> dans `bdd-expiry-mission\`) : 5 options chiffrées en €, recommandation,
> plan de bascule en 11 étapes, retour arrière, critères de succès, checklist
> datée et 7 sources.

---

## 2. Règles absolues

1. Jamais d'affichage de `.source_url`, de mot de passe, de DSN, de JWT, de `test-db.php`, de `.pem`.
2. Jamais de modification des données de production sans autorisation explicite.
3. **Jamais de suppression de dump.**
4. Jamais de `setval()` sur les séquences de production sans autorisation.
5. Jamais de `DATABASE_URL` modifiée sans autorisation.
6. Jamais de ressource payante créée sans autorisation.
7. Jamais de commande destructive lancée sans autorisation.
8. Aucune autorisation n'est permanente : chaque opération sensible est présentée puis exécutée.
9. **Ne jamais confondre préparation et exécution.**

---

## 3. État d'avancement

| # | Étape | Échéance | Statut |
|---|---|---|---|
| **1** | Audit de l'existant | 05–06/12 | ✅ **FAIT** |
| **2** | Comparaison Render ↔ restauration locale | 05–06/12 | ✅ **FAIT** |
| **3** | Vérification des séquences | 05–06/12 | ✅ **FAIT** — aucune correction nécessaire |
| **4** | Chiffrement GPG des dumps **15:06** et **2010** | 07/12 | 🟡 **script prêt**, en attente de la saisie de la phrase secrète |
| **5** | Système de sauvegarde reproductible | **07/12** | ✅ **FAIT** — dump 20:10, 34 172 o, exit 0, SHA-256 vérifié |
| **6** | Test de restauration complet | **14/12** | ✅ **FAIT le 07/12** — exécution **avancée de 7 jours**, validation réussie |
| **7** | Comparatif hébergeurs + choix | **avant 18/12** | ✅ **FAIT** — proposition faite, validation en attente |
| **8** | Procédure de migration | 15–18/12 | ✅ **DOCUMENTÉE** (`POSTGRESQL_MIGRATION_GUIDE.md`) |
| **9** | Documentation finale | avant 18/12 | ✅ **4 guides créés** |
| **10** | Amélioration de `GET /` | après la démo | ⬜ **reportée** — via PR normale |

---

## 4. Résultats réellement exécutés

### 4.1 Étape 1 — Audit

**Trouvé :**

| Élément | Emplacement | État |
|---|---|---|
| `.source_url` | `C:\Users\jasse\backups\smart-greenhouse\` | ✅ présent — **jamais affiché** |
| Dump 05/12 14:41 (17 077 o) | idem | ✅ + `.sha256` + **`.gpg` (AES256)** |
| Dump 05/12 15:06 (18 253 o) | idem | ✅ + `.sha256` — **`.gpg` absent** |
| SHA-256 du 15:06 | recalculé | ✅ `df026c1d…f623f` — identique au fichier `.sha256` |
| Conteneur `greenhouse-restore-test` | port 5433, `postgres:18-alpine` | ✅ PostgreSQL **18.7**, données intactes |
| Plan de migration | `Desktop\smart-greenhouse-antigravity\docs\POSTGRESQL_BACKUP_MIGRATION_PLAN.md` (38 017 o) | ✅ **désormais versionné ici** — PR #29 |
| Dossier de mission | `Desktop\bdd-expiry-mission\` | ✅ livrables déposés (`docs/`, `scripts/`) — désormais versionnés ici |
| Ancien script | `Desktop\smart-greenhouse-backups\backup-db.ps1` | ⚠️ **supprime automatiquement les vieux dumps** — à ne pas utiliser tel quel |
| Identifiants en clair | `Desktop\smart-greenhouse-backups\db-credentials.json`, `jwt-keys\*.pem` | ⚠️ **risque** |

**Outils :** `docker` 29.9.3 ✅ · image `postgres:18-alpine` ✅ · `gpg` 2.4.9
(présent mais **hors PATH**, dans `C:\Program Files\Git\usr\bin\`) ·
`pg_dump`/`psql` **16.15 uniquement** (hors PATH) → **incompatible avec un
serveur 18.7**, d'où l'usage obligatoire de Docker.

### 4.2 Étape 2 — Comparaison Render ↔ local ✅

Exécution **lecture seule** : `SET default_transaction_read_only = on` +
`PGOPTIONS`, confirmé par le serveur des deux côtés, `EXIT=0`.

**Identique (le schéma est fidèle) :**

| Élément | Local | Render |
|---|---|---|
| Version | 18.7 | **18.7** |
| Tables | 6 | **6** |
| Migrations Doctrine | 3 | **3 — mêmes versions, mêmes horodatages, mêmes durées** |
| Contraintes | 42 (6 PK · 5 FK · 3 CHECK · 28 NOT NULL) | **42 — identiques** |
| Index | 15 | **15 — mêmes noms** |
| users / devices / sensors / commands | 1 / 3 / 12 / 0 | **1 / 3 / 12 / 0** |
| Relations orphelines | 0 / 5 | **0 / 5** |

**Différent (écarts attendus) :**

| Élément | Local (dump 15:06) | Render | Cause |
|---|---|---|---|
| `measurements` | 120 | **2 232** | dump périmé + flux live |
| `measurements.id_max` | 120 | **2 232** | idem |
| `measured_at_max` | 05/12 14:44:53 | 05/12 **19:41:48** | télémétrie en cours |
| `devices.last_seen_at_max` | 05/12 14:44:53 | 05/12 **19:41:48** | l'appareil se déclare vivant |

> **Le seul écart est `measurements`.** Tout le reste est rigoureusement
> identique. `last_seen_at` bougeant aussi prouve qu'un client (ESP32 ou
> simulateur) écrit **à la fois** les mesures et le statut de l'appareil.

### 4.3 Étape 3 — Séquences ✅

| Séquence | `last_value` | `is_called` | `MAX(id)` | Diagnostic |
|---|---|---|---|---|
| `users_id_seq` | 2 | `f` | 1 | ✅ prochain INSERT = 2 |
| `devices_id_seq` | 3 | `t` | 3 | ✅ prochain = 4 |
| `sensors_id_seq` | 12 | `t` | 12 | ✅ prochain = 13 |
| `measurements_id_seq` | 120 | `t` | 120 | ✅ prochain = 121 |
| `commands_id_seq` | 1 | `f` | ∅ | ✅ prochain = 1 |

**Aucune incohérence : ni collision, ni trou. Aucun `setval()` nécessaire.**

**Deux pièges constatés :**

1. Les clés sont `GENERATED BY DEFAULT AS IDENTITY`, pas `serial`.
2. **`pg_sequences.last_value` renvoie `NULL` quand `is_called = false`**
   (`users`, `commands`) alors que la requête directe donne la vraie valeur.
   Ne pas confondre avec une séquence vide.

**Bon signe pour la suite** : le `pg_restore --list` du dump contient bien des
entrées **`SEQUENCE SET`** pour les 5 séquences → l'état des séquences est
embarqué dans le dump.

### 4.4 Étape 7 — Comparatif d'hébergement ✅

Dimensionnement : **~110 o/mesure**, ~3,8 Mo/jour, **~60 Mo le 21/12**.

| Critère | Render gratuit | 🟢 **Neon** | Supabase | Aiven | Render payant |
|---|---|---|---|---|---|
| Coût | $0 — **expire 21/12** | **$0** sans CB | **$0** | **$0** sans CB | **~6 $/mois** |
| Version PG | 18.7 | **18.7** ✅ | 17/18 | 17/18 | 18.x |
| Stockage | 1 Go | **1 Go/projet** | 500 Mo | 1 Go | 1 Go + 0,30 $/Go |
| Disponibilité | coupe le 21/12 | *scale-to-zero* (~1-2 s) | ⚠️ pause après 1 sem. d'inactivité | VM dédiée | continue |
| Sauvegardes | ❌ aucune | basiques | basiques | ✅ incluses | ✅ PITR 3 j |
| Connexion depuis Render | interne | **publique + SSL + SNI** | publique | publique | **interne** |
| Région | Frankfurt | au choix | au choix | ⚠️ non choisissable | **Frankfurt** |

**Proposition : Neon (Free, PostgreSQL 18.7, 1 Go).**
Justification : même version exacte → aucun risque Doctrine ; aucune carte
bancaire ; 16× la capacité nécessaire ; migration par le `pg_restore` déjà
validé ; seul `DATABASE_URL` change ; la base survit à Render.

**Plan B : Render Starter (~6 $/mois)** — `DATABASE_URL` interne inchangée,
**quasi aucune migration**, PITR 3 jours. À retenir si le test de connexion
PHP/Neon échoue ou si l'on veut le zéro-risque.

> Aucune ressource n'a été créée. **Création soumise à autorisation.**

**Facteur facilitant** : `backend/config/packages/doctrine.yaml:14` force
`server_version: '16'` → Doctrine **n'interroge jamais le serveur**.
Réglage valable contre toute version ≥ 16 : **aucune modification de code.**

### 4.5 Étape 5 — Première sauvegarde reproductible ✅ (07/12/2026)

Exécution réelle de `scripts/backup-db.ps1` à 20:10 UTC.

| Contrôle | Résultat |
|---|---|
| Fichier | `smart-greenhouse-db_20261207-2010_utc.dump` — **34 172 octets** |
| Code retour | **exit 0** |
| SHA-256 | `a3408e75…ac79` — **identique** au fichier `.sha256` produit à chaud |
| `pg_restore --list` | exit 0 — **48 entrées TOC**, `pg_dump 18.7` |
| Contenu | **6 tables** + **5 `SEQUENCE SET`** |
| Journal | `Fin de sauvegarde - OK` |
| Dumps existants | **aucun supprimé ni modifié** |

**Bug trouvé puis corrigé au passage** (PR #30) : PowerShell 5.1 ajoute un CR
en fin de ligne lors d'un pipe vers un programme natif → `sslmode=require\r`
→ *invalid sslmode value*. Correctif = écriture des octets bruts par
`ProcessStartInfo` avec un **LF seul**. Vérifié par la suite : la commande
ci-dessus est sortie de ce correctif.

### 4.6 Étape 6 — Test de restauration complet ✅ (07/12/2026, avancé)

Exécution réelle de `scripts/etape6-restauration.ps1` sur le dump 20:10,
**7 jours avant l'échéance du 14/12**. **Aucune touche à la production.**

| Contrôle | Résultat |
|---|---|
| Conteneur | `greenhouse-restore-1412` (PostgreSQL **18.7**, port **5434**) — séparé de `greenhouse-restore-test` |
| SHA-256 avant / après | `a3408e75…ac79` **des deux côtés** — le dump n'a pas bougé |
| `pg_restore` | **exit 0** |
| Tables restaurées | 6 — `users`, `devices`, `sensors`, `measurements`, `commands`, `doctrine_migration_versions` |
| Migrations | 3 — mêmes versions et horodatages que la production |
| Contraintes / index | 42 (3 c · 5 f · 28 n · 6 p) / **15** |
| Lignes | users 1 · devices 3 · sensors 12 · **measurements 2 476** · commands 2 |
| Intervalles d'ID | `users 1..1` · `devices 1..3` · `sensors 1..12` · `measurements 1..2476` — **aucun trou** |
| Dernière mesure | `2026-12-07 18:52:21` |
| Relations orphelines | **0 / 0 / 0** |
| Séquences | `measurements 2477 (is_called=f)` → prochain INSERT = **2477**, soit `MAX(id)+1` — **cohérent, aucun `setval()` nécessaire** |
| Requêtes de validation | **exit 0**, en `SET default_transaction_read_only = on` |
| Rapport | `RAPPORT_RESTORE_1412.md` — **STATUT : VALIDATION REUSSIE** |

**Deux bugs corrigés pendant l'exécution** (PR #30) :

1. **BOM UTF-8 absent** des scripts → PowerShell 5.1 les lisait en CP1252, le
   tiret cadratin devenait un guillemet intelligent et cassait le parsing
   (`CommandNotFoundException : "exit=$LASTEXITCODE"`).
2. **`PGPASSWORD` absent** → `pg_restore` ouvrait un prompt `Password:` sur
   stderr, transformé en erreur fatale par `$ErrorActionPreference = 'Stop'`.

---

## 5. Calendrier

| Date | Action | Statut |
|---|---|---|
| 05–06/12 | Audit + comparaison + séquences | ✅ fait |
| **07/12** | **1ʳᵉ sauvegarde reproductible** (`backup-db.ps1`) | ✅ **fait** — 34 172 o, exit 0 |
| **07/12** | **Test de restauration complet** (`etape6-restauration.ps1`) | ✅ **fait — avancé de 7 jours** |
| 08–13/12 | Vérification quotidienne des sauvegardes, préparation migration | ⬜ |
| ~~14/12~~ | ~~Test de restauration complet~~ | ✅ **désormais inutile** — réalisé le 07/12 |
| **avant 18/12** | **Décision définitive sur l'hébergeur** | ⬜ **décision de l'utilisateur** |
| 15–18/12 | Migration + validation | ⬜ procédure documentée |
| **21/12** | **Expiration Render** — **sauvegarde avant**, puis export final | ⏰ |
| 21/12 → **04/01/2027** | Période de grâce : base inaccessible, données encore présentes | ⚠️ |
| **~04/01/2027** | **Suppression définitive** si la base n'est pas payante | 💀 |
| après la démo | Amélioration de `GET /` (PR normale) | ⬜ reportée |

---

## 6. Risques ouverts

| # | Risque | Gravité | Atténuation |
|---|---|---|---|
| 1 | ~~Aucune sauvegarde fiable avant le 07/12~~ | ~~🔴~~ | ✅ **résolu le 07/12** — dump 20:10 validé (exit 0, SHA-256, 48 TOC) |
| 2 | Dumps **15:06** et **2010** non chiffrés | 🔴 | **Étape 4 prête** — en attente de la phrase secrète |
| 3 | ~~Plan de migration hors du dépôt~~ | ~~🟠~~ | ✅ **résolu** — les 4 guides sont versionnés (PR #29) |
| 4 | `db-credentials.json` + `jwt-keys\*.pem` **en clair** | 🟠 | à déplacer / supprimer **après validation** |
| 5 | Ancien `backup-db.ps1` **supprime des dumps** | 🔴 | **ne pas l'utiliser** — remplacé |
| 6 | Flux live : la base grossit en continu | 🟡 | dumps horodatés, pas de taille figée |
| 7 | `pg_dump` 16 local incompatible avec le serveur 18.7 | 🟡 | toujours via `postgres:18-alpine` |
| 8 | SNI exigé par Neon | 🟡 | à valider avec PHP/pdo_pgsql avant de trancher |
| 9 | Dump fantôme `…2001…dump.INCOMPLET` (0 o) | 🟡 | **laisser tel quel** recommandé — aucun impact, aucun dump détruit |
| 10 | PR #30 en attente d'**approbation** (1 minimum) | 🟡 | CI verte 4/4, revues demandées à `Anwerbr`, `youssefhml`, `troudi123` |

---

## 7. Guides associés

| Document | Contenu |
|---|---|
| [`POSTGRESQL_BACKUP_GUIDE.md`](POSTGRESQL_BACKUP_GUIDE.md) | Lancer, vérifier, archiver une sauvegarde |
| [`POSTGRESQL_RESTORE_GUIDE.md`](POSTGRESQL_RESTORE_GUIDE.md) | Restaurer en local, valider, réparer les séquences |
| [`POSTGRESQL_MIGRATION_GUIDE.md`](POSTGRESQL_MIGRATION_GUIDE.md) | Procédure de migration 15→18/12 + retour arrière |
