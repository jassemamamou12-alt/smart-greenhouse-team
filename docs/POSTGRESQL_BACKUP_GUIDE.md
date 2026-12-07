# Guide de sauvegarde — Smart Greenhouse (PostgreSQL 18.7 / Render)

> **Fréquence :** 1ʳᵉ sauvegarde le **07/12/2026**, puis **quotidienne**.
> **Rétention :** **aucune suppression automatique.** Le nettoyage se fait à la
> main, uniquement après validation d'une restauration.

---

## 1. Prérequis

| Élément | Vérification |
|---|---|
| Docker Desktop démarré | `docker info` |
| Image PostgreSQL 18 | `docker images postgres` → `postgres:18-alpine` |
| Fichier de connexion | `C:\Users\jasse\backups\smart-greenhouse\.source_url` |
| GPG | `C:\Program Files\Git\usr\bin\gpg.exe` |
| Espace disque | ~50 Mo libres suffisent largement |

> ⚠️ **Pourquoi Docker ?** Le `pg_dump` installé sur la machine est en
> **version 16** et **refuse de se connecter** à un serveur 18.7
> (`server version mismatch`). Seule l'image `postgres:18-alpine` convient.

---

## 2. Lancer une sauvegarde

```powershell
powershell -ExecutionPolicy Bypass -File ".\scripts\backup-db.ps1"
```

> Exécuté depuis la racine du dépôt `smart-greenhouse-team`.

Le script vous demande **une phrase secrète GPG** (saisie masquée, jamais
stockée, jamais affichée).

### Options

| Option | Effet |
|---|---|
| `-SansChiffrement` | saute l'étape GPG — **uniquement pour tester la chaîne** |
| `-Dossier <chemin>` | autre dossier de destination |

---

## 3. Ce que fait le script (les 10 points exigés)

| # | Exigence | Mise en œuvre |
|---|---|---|
| 1 | Lire la connexion depuis `.source_url` | chargé en `SecureString`, **jamais affiché** |
| 2 | `pg_dump` avec PostgreSQL 18 | image `postgres:18-alpine` |
| 3 | SSL | `sslmode=require` forcé (ajouté si absent) |
| 4 | Nom horodaté en **UTC** | `smart-greenhouse-db_AAAAMMJJ-HHMM_utc.dump` |
| 5 | Vérification `pg_restore --list` | même image + contrôle des 5 objets obligatoires |
| 6 | SHA-256 | fichier `.sha256`, format `<hash>  <nom>` |
| 7 | Chiffrement GPG | **AES256**, phrase par **stdin du processus** |
| 8 | Vérification du déchiffrement | déchiffrement vers un temporaire, SHA-256 comparé, temporaire effacé |
| 9 | Journal | `backup.log` |
| 10 | Aucun secret | URL transmise **par stdin du conteneur** — ni dans la sortie, ni dans la ligne de commande |

### Sécurités intégrées

- **Aucune suppression de dump**, jamais. Un dump incomplet est **renommé**
  `…​.dump.INCOMPLET`, pas effacé.
- Refuse d'écraser un fichier existant.
- Refuse un dump de moins de 1 Ko.
- Quitte en erreur si les objets attendus sont absents de l'archive.

---

## 4. Sortie attendue

```
=== SAUVEGARDE Smart Greenhouse ===
[1/6] pg_dump (image postgres:18-alpine) ...
[2/6] pg_restore --list ...
[3/6] SHA-256 ...
[4/6] Chiffrement GPG (AES256) ...
[5/6] Verification du dechiffrement ...
[6/6] Bilan ...
=== Fichiers produits ===
Name                                  Octets  LastWriteTime
----                                  ------  -------------
smart-greenhouse-db_20261207-0900_utc.dump      19xxx   ...
smart-greenhouse-db_20261207-0900_utc.dump.gpg   4xxx   ...
smart-greenhouse-db_20261207-0900_utc.dump.sha256  110   ...
SHA-256 : <hash>
```

---

## 5. Vérification manuelle (à faire après chaque sauvegarde)

```powershell
$d = 'C:\Users\jasse\backups\smart-greenhouse'

# 1. Le .sha256 correspond-il au dump ?
Get-FileHash "$d\smart-greenhouse-db_<DATE>_utc.dump" -Algorithm SHA256

# 2. L'archive est-elle lisible ?
docker run --rm -v "${d}:/backup:ro" postgres:18-alpine `
  pg_restore --list /backup/smart-greenhouse-db_<DATE>_utc.dump

# 3. Le .gpg est-il présent ?
Get-ChildItem $d -Filter '*.gpg'
```

**Un dump est valide si :** le SHA-256 du fichier `.dump` est identique à la
première ligne du `.sha256`, **et** `pg_restore --list` sort sans erreur,
**et** l'entrée `SEQUENCE SET public measurements_id_seq` y figure.

---

## 6. Fréquence et rétention

| Quand | Action |
|---|---|
| **07/12** | 1ʳᵉ sauvegarde reproductible — **obligatoire** |
| **08 → 14/12** | 1 sauvegarde par jour, avant les tests |
| **14/12** | sauvegarde **immédiatement avant** le test de restauration |
| **15 → 18/12** | 1 sauvegarde **avant et après** chaque étape de migration |
| **21/12** | sauvegarde **avant l'expiration**, puis export final |

> **Ne jamais supprimer un dump.** La rétention est illimitée : le volume
> projeté (~60 Mo le 21/12) est dérisoire. Un nettoyage n'est envisageable
> qu'après qu'une restauration complète a été prouvée, et seulement manuellement.

---

## 7. Dépannage

| Symptôme | Cause | Solution |
|---|---|---|
| `docker: command not found` | Docker Desktop arrêté | lancer Docker Desktop, attendre `docker info` |
| `server version mismatch` | `pg_dump` 16 local | **toujours** passer par `postgres:18-alpine` |
| `pg_dump: error: connection` | SSL refusé | le script force déjà `sslmode=require` |
| `fichier deja present` | 2 exécutions à la même minute | attendre la minute suivante |
| `pg_restore --list en echec` | archive corrompue | ne pas la conserver comme valide, relancer |
| `chiffrement GPG en echec` | gpg hors PATH | vérifier `C:\Program Files\Git\usr\bin\gpg.exe` |
| `phrase secrete erronee` | mauvaise saisie | relancer ; **la phrase n'est stockée nulle part** |

---

## 8. ⛔ Ce qu'il ne faut PAS faire

- ❌ **Utiliser `Desktop\smart-greenhouse-backups\backup-db.ps1`** : il
  **supprime automatiquement les anciens dumps** (rotation à 8) — cela viole la
  règle « ne jamais supprimer de dump », et produit du `.sql` incompatible avec
  `pg_restore --list`.
- ❌ Exécuter `pg_dump` 16 en local contre le serveur 18.7.
- ❌ Écrire l'URL de connexion, un mot de passe ou une phrase secrète dans un
  fichier, un log ou une ligne de commande.
- ❌ Restaurer quoi que ce soit **dans** la base Render sans autorisation.
