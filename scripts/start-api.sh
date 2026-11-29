#!/bin/sh
# ---------------------------------------------------------------
# Démarrage de l'API Smart Greenhouse (Render / Docker)
#
# 1) Applique les migrations Doctrine EN PREMIER
#    → une nouvelle table créée par une PR ne casse plus la prod :
#      le schéma est à jour AVANT le premier trafic.
# 2) Démarre le serveur PHP intégré.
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

echo "[start-api] serveur PHP sur 0.0.0.0:${PORT}"
exec php -d memory_limit=256M -S 0.0.0.0:"${PORT}" -t public public/router.php
