# Guide de restauration — Smart Greenhouse (PostgreSQL 18.7)

> ⛔ **Règle absolue : ne JAMAIS restaurer dans la base Render.**
> Toute restauration se fait dans un conteneur local isolé.

---

## 1. Principes

1. **Jamais** de restauration en production sans autorisation écrite.
2. Le conteneur de restauration est **séparé** de toute autre base.
3. Le dump d'origine est monté en **lecture seule** (`:ro`) : il ne peut pas
   être modifié par la restauration.
4. Le SHA-256 du dump est relevé **avant et après** : la restauration ne doit
   pas l'avoir modifié.
5. Les requêtes de validation tournent en **lecture seule**.

---

## 2. Restauration complète et validée (script)

```powershell
powershell -ExecutionPolicy Bypass -File ".\scripts\etape6-restauration.ps1"
```

> Exécuté depuis la racine du dépôt `smart-greenhouse-team`.

| Paramètre | Défaut | Rôle |
|---|---|---|
| `-Dump` | le plus récent du dossier | dump à restaurer |
| `-Dossier` | `C:\Users\jasse\backups\smart-greenhouse` | source |
| `-Rapport` | `C:\Users\jasse\Desktop\bdd-expiry-mission\RAPPORT_RESTORE_1412.md` | rapport généré |

### Ce que crée le script

| Élément | Valeur |
|---|---|
| Conteneur | **`greenhouse-restore-1412`** (port **5434**) |
| Base | `greenhouse_restore_1412` |
| Utilisateur | `restore_test_1412` |
| Image | `postgres:18-alpine` |

> Ce conteneur est **distinct** de `greenhouse-restore-test` (port 5433),
> qui conserve la restauration du 05/12. Aucun des deux n'est modifié par
> l'autre.

---

## 3. Restauration manuelle (si nécessaire)

```powershell
$d = 'C:\Users\jasse\backups\smart-greenhouse'
$nom = 'smart-greenhouse-db_AAAAMMJJ-HHMM_utc.dump'

# 0. Intégrité du dump
Get-FileHash "$d\$nom" -Algorithm SHA256

# 1. Conteneur vierge
docker rm -f greenhouse-restore-manuel
docker run --rm -d --name greenhouse-restore-manuel `
  -e POSTGRES_DB=restore_db -e POSTGRES_USER=restore_user `
  -e POSTGRES_PASSWORD='restore-test-only' -p 5435:5432 postgres:18-alpine

# attendre pg_isready
docker exec greenhouse-restore-manuel pg_isready -U restore_user -d restore_db

# 2. Restauration (dump monté en lecture seule)
docker run --rm -v "${d}:/backup:ro" postgres:18-alpine `
  pg_restore --no-owner --no-privileges `
  --dbname=restore_db --username=restore_user `
  --host=host.docker.internal --port=5435 "/backup/$nom"

# 3. Vérifications
docker exec -it greenhouse-restore-manuel psql -U restore_user -d restore_db
```

### Flags utilisés et pourquoi

| Flag | Rôle |
|---|---|
| `--no-owner` | le dump porte le rôle `smart_greenhouse_db_…` de Render, qui **n'existe pas** en local |
| `--no-privileges` | évite les erreurs de GRANT sur un rôle inconnu |
| dump en `:ro` | la restauration ne peut pas altérer le fichier source |

---

## 4. Checklist de validation

Tout doit être **à zéro** / **conforme** :

| # | Contrôle | Requête | Attendu |
|---|---|---|---|
| 1 | Intégrité du dump | `Get-FileHash` avant/après | **identique** |
| 2 | Tables | `information_schema.tables` | 6 : `commands`, `devices`, `doctrine_migration_versions`, `measurements`, `sensors`, `users` |
| 3 | Données | `count(*)` par table | conforme au dump |
| 4 | Migrations | `doctrine_migration_versions` | 3 lignes |
| 5 | Contraintes | `pg_constraint` groupé | 6 PK · 5 FK · 3 CHECK · 28 NOT NULL = **42** |
| 6 | Index | `pg_indexes` | **15** |
| 7 | **Séquences** | `last_value` / `is_called` vs `MAX(id)` | prochain INSERT = `MAX(id)+1` |
| 8 | Relations orphelines | 5 `LEFT JOIN … IS NULL` | **0** partout |
| 9 | Comptes | `SELECT email, full_name FROM users` | compte de démonstration présent |
| 10 | Appareils | `SELECT name, location, is_active FROM devices` | 3 serres actives |

Le script `etape6-restauration.ps1` exécute **les 10** et écrit le résultat
dans `RAPPORT_RESTORE_1412.md`.

---

## 5. Vérification des séquences après restauration

Les dumps au format CUSTOM embarquent des entrées **`SEQUENCE SET`** : la
restauration rejoue automatiquement `setval()`. **En théorie, rien à corriger.**

### Vérifier (SELECT uniquement)

```sql
-- Dernière valeur + état
SELECT 'users_id_seq', last_value, is_called FROM users_id_seq
UNION ALL SELECT 'devices_id_seq',      last_value, is_called FROM devices_id_seq
UNION ALL SELECT 'sensors_id_seq',      last_value, is_called FROM sensors_id_seq
UNION ALL SELECT 'measurements_id_seq', last_value, is_called FROM measurements_id_seq
UNION ALL SELECT 'commands_id_seq',     last_value, is_called FROM commands_id_seq;

-- Confrontation
SELECT 'measurements', (SELECT last_value FROM measurements_id_seq) AS last_value,
       (SELECT is_called FROM measurements_id_seq) AS is_called,
       max(id) AS id_max FROM measurements;
```

### État sain

| `is_called` | `last_value` | Prochain `id` |
|---|---|---|
| `true` | `MAX(id)` | `MAX(id)+1` ✅ |
| `false` | `MAX(id)+1` | `MAX(id)+1` ✅ |

**Les deux états sont corrects.** Ce qui est grave :

- `last_value < MAX(id)` → **collision d'identifiant** au prochain INSERT.
- `last_value > MAX(id)+1` avec `is_called = true` → **trou** dans la série.

### ⚠️ Piège de lecture

**`pg_sequences.last_value` renvoie `NULL` quand `is_called = false`.**
Ne pas confondre avec une séquence vide : interroger directement la séquence.

### Réparation — UNIQUEMENT si un écart est constaté

**Jamais sur la production. Jamais sans afficher les résultats et obtenir
une autorisation explicite.**

```sql
-- Sur une base LOCALE uniquement
SELECT setval(pg_get_serial_sequence('mesures_ou_table', 'id'),
              COALESCE((SELECT MAX(id) FROM table), 0) + 1, false);
```

> Sur la restauration du 05/12, l'étape 3 a montré **5 séquences saines sur 5**
> → **aucune réparation n'a été nécessaire.**

---

## 6. Nettoyage

```powershell
docker rm -f greenhouse-restore-1412      # conteneur de test du 14/12
docker rm -f greenhouse-restore-manuel    # restauration manuelle
```

> Les **dumps ne sont jamais supprimés**, quel que soit le résultat du test.

---

## 7. Dépannage

| Symptôme | Cause | Solution |
|---|---|---|
| `role "smart_greenhouse_db_…" does not exist` | `--no-owner` manquant | relancer avec `--no-owner --no-privileges` |
| `connection to server on port 5434 failed` | conteneur pas prêt | réessayer, vérifier `docker ps` |
| `BOM` / erreur en tête de fichier | SQL écrit en UTF-8 avec BOM | écrire en `ASCII` |
| `last_value` à NULL dans `pg_sequences` | `is_called = false` | interroger la séquence directement |
| `pg_restore: error: unsupported version` | `pg_restore` 16 sur dump 18 | utiliser `postgres:18-alpine` |
