#!/bin/sh
# ---------------------------------------------------------------
# Démarrage de l'API Smart Greenhouse (Render / Docker)
#
# 1) Applique les migrations Doctrine EN PREMIER
#    → une nouvelle table créée par une PR ne casse plus la prod :
#      le schéma est à jour AVANT le premier trafic.
# 2) Execute le seed de demonstration (idempotent, best effort)
#    → l'API demarre avec des serres, capteurs et mesures reelles.
# 3) Genere les cles JWT au boot (Lexik) si l'environnement n'en
#    fournit pas : POST /api/login ne renvoie plus de 500.
# 4) Démarre le serveur PHP intégré.
#
# Règles :
#   - les migrations sont "best effort" : si la base est injoignable
#     ou si une migration échoue, on LOG l'erreur et on démarre
#     quand même (sinon Render redémarre en boucle et on perd les logs)
#   - le serveur est lancé avec exec : il devient PID 1 et reçoit
#     correctement les signaux d'arrêt de Render
# ---------------------------------------------------------------
set -u

PORT="${PORT:-10000}"

echo "[start-api] $(date -u +%FT%TZ) — environnement APP_ENV=${APP_ENV:-prod}"

echo "[start-api] doctrine:migrations:migrate ..."
if php bin/console doctrine:migrations:migrate -n --no-interaction 2>&1; then
    echo "[start-api] migrations OK"
else
    # Code retour non nul : on ne tue PAS le service.
    # L'erreur exacte reste visible dans Render → Logs.
    echo "[start-api] ECHEC des migrations — démarrage du serveur quand même" >&2
fi

# ---------------------------------------------------------------
# 2) Seed de demonstration (best effort)
#
# Peuple au premier demarrage : user de demo, 3 serres, 12 capteurs
# et ~120 mesures sur 24 h. Le script est IDEMPOTENT : il se rejoue
# a chaque boot sans creer de doublon et complete seulement ce qui
# manque (mesures si la table compte moins de 100 lignes).
#
# Meme regle que les migrations : si la base est injoignable ou si
# le seed echoue, on LOG l'erreur et on demarre quand meme — un
# echec de seed ne doit jamais empecher l'API de repondre (sinon
# Render redemarre en boucle et on perd les logs).
#
# Resultat attendu en prod : GET /api/devices passe de
# totalItems: 0 a totalItems: 3, donc le frontend affiche des
# serres reelles au lieu d'une liste vide.
# ---------------------------------------------------------------
echo "[start-api] seed de demonstration (best effort) ..."
if php bin/seed.php 2>&1; then
    echo "[start-api] seed OK"
else
    echo "[start-api] ECHEC du seed — démarrage du serveur quand même" >&2
fi

# ---------------------------------------------------------------
# 3) Cles JWT (Lexik) : generation automatique au demarrage
#
# Proleme corrige : sans JWT_SECRET_KEY / JWT_PUBLIC_KEY /
# JWT_PASSPHRASE, TOUTE requete qui doit SIGNER un token
# (POST /api/login) echoue en 500 — alors que /api/health repond 200.
# Render ne fournit pas ces variables : on les produit au boot.
#
# Regle : si l environnement fournit deja les cles, on ne touche a RIEN
# (permet de les definir plus tard depuis le dashboard Render).
# Les fichiers vivent dans config/jwt/ (ignore par .gitignore) :
# ils sont regeneres a chaque deploiement, donc les tokens emis avant
# un deploy deviennent invalides (accepte pour un projet de demo).
# ---------------------------------------------------------------
if [ -z "${JWT_SECRET_KEY:-}" ] || [ -z "${JWT_PUBLIC_KEY:-}" ]; then
    JWT_DIR="$(pwd)/config/jwt"
    mkdir -p "${JWT_DIR}"

    if [ ! -s "${JWT_DIR}/private.pem" ] || [ ! -s "${JWT_DIR}/public.pem" ]; then
        echo "[start-api] generation des cles RSA 2048 dans ${JWT_DIR}"
        # openssl CLI absent de l image php:8.4-cli : on utilise l extension PHP
        php -r '
            $res = openssl_pkey_new(["private_key_bits" => 2048, "private_key_type" => OPENSSL_KEYTYPE_RSA]);
            if (false === $res) { fwrite(STDERR, "openssl_pkey_new: ".openssl_error_string().PHP_EOL); exit(1); }
            $pass = getenv("JWT_PASSPHRASE") ?: "";
            if (!openssl_pkey_export($res, $priv, $pass)) { fwrite(STDERR, "openssl_pkey_export: ".openssl_error_string().PHP_EOL); exit(1); }
            $details = openssl_pkey_get_details($res);
            if (false === $details || false === file_put_contents($argv[1], $priv)) {
                fwrite(STDERR, "ecriture de la cle privee impossible".PHP_EOL); exit(1);
            }
            file_put_contents($argv[2], $details["key"].PHP_EOL);
        ' "${JWT_DIR}/private.pem" "${JWT_DIR}/public.pem" \
            || echo "[start-api] ECHEC de generation des cles JWT — /api/login restera en 500" >&2
    else
        echo "[start-api] cles JWT deja presentes, aucune regeneration"
    fi

    # Lexik accepte un chemin de fichier (AbstractKeyLoader::is_file)
    export JWT_SECRET_KEY="${JWT_DIR}/private.pem"
    export JWT_PUBLIC_KEY="${JWT_DIR}/public.pem"
fi

# Lexik lit %env(JWT_PASSPHRASE)% : doit TOUJOURS exister (vide si pas de phrase)
export JWT_PASSPHRASE="${JWT_PASSPHRASE:-}"
echo "[start-api] JWT_SECRET_KEY=${JWT_SECRET_KEY:-absent} JWT_PASSPHRASE=$([ -n "${JWT_PASSPHRASE}" ] && echo renseignee || echo vide)"

echo "[start-api] serveur PHP sur 0.0.0.0:${PORT}"
exec php -d memory_limit=256M -S 0.0.0.0:"${PORT}" -t public public/router.php
