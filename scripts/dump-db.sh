#!/bin/sh
# ============================================================================
# dump-db.sh - sauvegarde PostgreSQL du projet Smart Greenhouse (POSIX sh)
# ----------------------------------------------------------------------------
# Equivalent POSIX de scripts/backup-db.ps1, executable depuis :
#   - le Shell du service Render (Linux),
#   - un hote Linux ou macOS,
#   - Git Bash sous Windows.
#
# REGLES ABSOLUES DE LA MISSION (respectees par ce script) :
#   1. Il n'affiche JAMAIS le mot de passe ni le DSN complet : tout ce qui
#      ressemble a un identifiant de connexion est remplace par *** .
#   2. Il ne supprime JAMAIS un dump par defaut. La rotation est un rapport
#      tant que ROTATE=1 n'est pas donne explicitement.
#   3. Il sort avec un code != 0 en cas d'echec.
#
# UTILISATION
#   DATABASE_URL="postgresql://..." ./scripts/dump-db.sh
#   DATABASE_URL="postgresql://..." ./scripts/dump-db.sh --dry-run
#   DATABASE_URL="postgresql://..." ./scripts/dump-db.sh --help
#
# VARIABLES D'ENVIRONNEMENT
#   DUMP_DIR    dossier de destination          (defaut ./dumps)
#   KEEP        nombre de dumps a conserver      (defaut 8)
#   ROTATE=1    autorise reellement la rotation  (defaut 0 = rapport seul)
#   IMAGE       image Docker utilisee            (defaut postgres:18-alpine)
#   NO_DOCKER=1 force le pg_dump local, docker n'est pas utilise
#   DOCKER_HOST_FOR_DUMP   hote vu depuis le conteneur
#                          (defaut host.docker.internal ; mettre 127.0.0.1
#                           avec DOCKER_NETWORK=host sous Linux)
#   DOCKER_NETWORK         reseau du conteneur   (defaut : celui du client)
# ============================================================================

set -u

DUMP_DIR="${DUMP_DIR:-./dumps}"
KEEP="${KEEP:-8}"
ROTATE="${ROTATE:-0}"
IMAGE="${IMAGE:-postgres:18-alpine}"
NO_DOCKER="${NO_DOCKER:-0}"
DOCKER_HOST_FOR_DUMP="${DOCKER_HOST_FOR_DUMP:-host.docker.internal}"
DOCKER_NETWORK="${DOCKER_NETWORK:-}"

# --- petits utilitaires ----------------------------------------------------

ts() {
    date -u '+%Y-%m-%dT%H:%M:%SZ'
}

log() {
    printf '[dump] %s %s\n' "$(ts)" "$*"
}

warn() {
    printf '[dump] %s ATTENTION: %s\n' "$(ts)" "$*" >&2
}

die() {
    printf '[dump] %s ERREUR: %s\n' "$(ts)" "$*" >&2
    exit 1
}

# Sous Git Bash / MSYS, chaque argument commençant par "/" est réécrit en chemin
# Windows C:/Program Files/Git/... : "-f /out/x.dump" deviendrait alors un chemin
# hôte invalide pour pg_dump dans le conteneur. On désactive cette conversion et
# on traduit nous-mêmes le chemin d'hôte du montage.
case "$(uname -s 2>/dev/null)" in
    MINGW*|MSYS*|CYGWIN*)
        MSYS_NO_PATHCONV=1
        MSYS2_ARG_CONV_EXCL='*'
        export MSYS_NO_PATHCONV MSYS2_ARG_CONV_EXCL
        IS_MSYS=1
        ;;
    *)
        IS_MSYS=0
        ;;
esac

# Chemin hôte du montage : Windows pour Docker Desktop, POSIX sinon.
host_mount_path() {
    if [ "$IS_MSYS" = "1" ] && command -v cygpath >/dev/null 2>&1; then
        cygpath -w "$1" | tr '\\' '/'
    elif [ "$IS_MSYS" = "1" ]; then
        (cd "$1" && pwd -W 2>/dev/null) | tr '\\' '/'
    else
        printf '%s\n' "$1"
    fi
}

usage() {
    cat <<'EOF'
Usage : DATABASE_URL="postgresql://..." ./scripts/dump-db.sh [--dry-run]

Options :
  --dry-run   affiche la commande MASQUEE sans rien executer
  --help      affiche cette aide

Variables : DUMP_DIR (./dumps), KEEP (8), ROTATE (0), IMAGE
            (postgres:18-alpine), NO_DOCKER (0), DOCKER_HOST_FOR_DUMP,
            DOCKER_NETWORK

Le mot de passe et les identifiants ne sont jamais affiches.
Aucun dump n'est supprime sans ROTATE=1.
EOF
}

# --- analyse des arguments -------------------------------------------------

DRY_RUN=0
for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=1 ;;
        -h|--help) usage; exit 0 ;;
        *) die "argument inconnu : $arg (essayez --help)" ;;
    esac
done

# Garde-fous : KEEP et ROTATE sont injectes dans une arithmetique shell
case "$KEEP" in
    ''|*[!0-9]*) die "KEEP doit etre un entier positif (recu : $KEEP)" ;;
esac
case "$ROTATE" in
    0|1) ;;
    *) die "ROTATE doit valoir 0 ou 1 (recu : $ROTATE)" ;;
esac

# --- lecture et MASQUAGE de DATABASE_URL -----------------------------------

[ -n "${DATABASE_URL:-}" ] || die "DATABASE_URL n'est pas definie"

case "$DATABASE_URL" in
    postgres://*|postgresql://*) ;;
    *) die "DATABASE_URL doit commencer par postgres:// ou postgresql://" ;;
esac

url_scheme="${DATABASE_URL%%://*}"
url_rest="${DATABASE_URL#*://}"

case "$url_rest" in
    *@*) ;;
    *) die "DATABASE_URL ne contient pas d identifiant de connexion" ;;
esac

# Dernier @ : un mot de passe peut lui-meme contenir un @
url_creds="${url_rest%@*}"
url_after="${url_rest##*@}"

case "$url_after" in
    */*) ;;
    *) die "DATABASE_URL ne contient pas de nom de base" ;;
esac

url_hostport="${url_after%%/*}"
url_dbname="${url_after#*/}"
url_dbname="${url_dbname%%\?*}"          # on retire la query string eventuelle

case "$url_creds" in
    *:*) url_user="${url_creds%%:*}"; url_pass="${url_creds#*:}" ;;
    *)   url_user="$url_creds";       url_pass="" ;;
esac

case "$url_hostport" in
    *:*) url_host="${url_hostport%%:*}"; url_port="${url_hostport#*:}" ;;
    *)   url_host="$url_hostport";       url_port="5432" ;;
esac

[ -n "$url_user" ] || die "utilisateur vide dans DATABASE_URL"
[ -n "$url_dbname" ] || die "nom de base vide dans DATABASE_URL"

# Masque complet : ni utilisateur, ni mot de passe, ni DSN
masked_url="$url_scheme://***:***@$url_hostport/$url_dbname"

# --- decision : docker ou pg_dump local ------------------------------------

USE_DOCKER=1
if [ "$NO_DOCKER" = "1" ]; then
    USE_DOCKER=0
elif ! command -v docker >/dev/null 2>&1; then
    USE_DOCKER=0
elif command -v pg_dump >/dev/null 2>&1; then
    # Un pg_dump local de la meme generation que le serveur suffit
    local_major=$(pg_dump --version 2>/dev/null | sed -n 's/.* \([0-9][0-9]*\)\..*/\1/p')
    [ "${local_major:-0}" -ge 18 ] 2>/dev/null && USE_DOCKER=0
fi

if [ "$USE_DOCKER" = 1 ] && ! command -v docker >/dev/null 2>&1; then
    die "docker introuvable et pg_dump local incompatible : installer Docker ou pg_dump >= 18"
fi
if [ "$USE_DOCKER" = 0 ] && ! command -v pg_dump >/dev/null 2>&1; then
    die "pg_dump introuvable (installer PostgreSQL client >= 18 ou Docker)"
fi

# --- nom de fichier daté (UTC) ---------------------------------------------

stamp=$(date -u '+%Y%m%d-%H%M')
name="smart-greenhouse-db_${stamp}_utc.dump"

if [ "$DRY_RUN" = "1" ]; then
    if abs_dir=$(cd "$DUMP_DIR" 2>/dev/null && pwd); then
        mount_src=$(host_mount_path "$abs_dir")
        [ -n "$mount_src" ] || mount_src=$abs_dir
    else
        # Dossier inexistant : on affiche le chemin tel qu'il sera cree
        abs_dir="$DUMP_DIR"
        mount_src="$DUMP_DIR"
    fi
    out_path="$abs_dir/$name"
    if [ "$USE_DOCKER" = 1 ]; then
        net=""
        [ -n "$DOCKER_NETWORK" ] && net="--network $DOCKER_NETWORK "
        display="PGPASSWORD=*** ${net}docker run --rm -e PGPASSWORD $net-v $mount_src:/out $IMAGE pg_dump --format=custom --no-owner --no-privileges -h $DOCKER_HOST_FOR_DUMP -p $url_port -U *** -d *** -f /out/$name"
    else
        display="PGPASSWORD=*** pg_dump --format=custom --no-owner --no-privileges -h $url_host -p $url_port -U *** -d *** -f $out_path"
    fi
    count=$(ls -1 "$DUMP_DIR"/smart-greenhouse-db_*.dump 2>/dev/null | wc -l | tr -d ' ')
    count=${count:-0}
    excess=$((count - KEEP))
    log "--dry-run : aucune execution"
    log "cible      : $masked_url"
    log "fichier    : $out_path"
    log "commande   : $display"
    log "dumps      : $count fichier(s) deja presents"
    if [ "$ROTATE" = "1" ]; then
        if [ "$excess" -gt 0 ]; then
            log "rotation   : ROTATE=1, $excess fichier(s) serai(en)t supprime(s) (KEEP=$KEEP)"
        else
            log "rotation   : ROTATE=1, rien a supprimer (KEEP=$KEEP)"
        fi
    else
        if [ "$excess" -gt 0 ]; then
            log "rotation   : $excess fichier(s) au-dela de KEEP=$KEEP - NON SUPPRIME (ROTATE=0)"
        else
            log "rotation   : rien a faire (KEEP=$KEEP)"
        fi
    fi
    exit 0
fi

# --- preparation du dossier ------------------------------------------------

mkdir -p "$DUMP_DIR" || die "impossible de creer $DUMP_DIR"
abs_dir=$(cd "$DUMP_DIR" && pwd) || die "impossible de resoudre $DUMP_DIR"
mount_src=$(host_mount_path "$abs_dir")
[ -n "$mount_src" ] || mount_src=$abs_dir
out_path="$abs_dir/$name"

log "debut de sauvegarde"
log "cible      : $masked_url"
log "fichier    : $out_path"

# --- execution -------------------------------------------------------------

if [ "$USE_DOCKER" = 1 ]; then
    log "moteur     : docker $IMAGE (pg_dump embarque)"
    if [ -n "$DOCKER_NETWORK" ]; then
        PGPASSWORD="$url_pass" docker run --rm -e PGPASSWORD \
            --network "$DOCKER_NETWORK" \
            -v "$mount_src:/out" "$IMAGE" \
            pg_dump --format=custom --no-owner --no-privileges \
            -h "$DOCKER_HOST_FOR_DUMP" -p "$url_port" \
            -U "$url_user" -d "$url_dbname" \
            -f "/out/$name" || die "pg_dump (docker) en echec"
    else
        # -e PGPASSWORD sans "=" : la valeur part de l'environnement du client
        # et n'apparait donc JAMAIS dans la liste des processus.
        PGPASSWORD="$url_pass" docker run --rm -e PGPASSWORD \
            -v "$mount_src:/out" "$IMAGE" \
            pg_dump --format=custom --no-owner --no-privileges \
            -h "$DOCKER_HOST_FOR_DUMP" -p "$url_port" \
            -U "$url_user" -d "$url_dbname" \
            -f "/out/$name" || die "pg_dump (docker) en echec"
    fi
else
    log "moteur     : pg_dump local $(pg_dump --version 2>/dev/null | head -n 1)"
    # Prefixe d'affectation : la variable n'existe que pour ce processus
    # enfant et n'apparait pas dans les arguments de la ligne de commande.
    PGPASSWORD="$url_pass" pg_dump --format=custom --no-owner --no-privileges \
        -h "$url_host" -p "$url_port" \
        -U "$url_user" -d "$url_dbname" \
        -f "$out_path" || die "pg_dump en echec"
fi

[ -s "$out_path" ] || die "le dump est vide ou absent : $name"
size=$(wc -c < "$out_path" | tr -d ' ')
log "taille     : $size octets"

# --- verification pg_restore --list ----------------------------------------

# On verifie toujours avec la meme generation que celle qui a produit le dump :
# un pg_restore 16 ne sait pas lire une archive pg_dump 18.
if [ "$USE_DOCKER" = 1 ]; then
    if docker run --rm -v "$mount_src:/out:ro" "$IMAGE" \
        pg_restore --list "/out/$name" >/dev/null 2>&1; then
        toc=$(docker run --rm -v "$mount_src:/out:ro" "$IMAGE" \
              pg_restore --list "/out/$name" 2>/dev/null | grep -c '^[0-9]')
        log "lecture    : pg_restore --list OK ($toc entrees TOC, via docker)"
    else
        die "pg_restore --list refuse ce dump : fichier illegisible"
    fi
elif command -v pg_restore >/dev/null 2>&1; then
    if pg_restore --list "$out_path" >/dev/null 2>&1; then
        toc=$(pg_restore --list "$out_path" 2>/dev/null | grep -c '^[0-9]')
        log "lecture    : pg_restore --list OK ($toc entrees TOC)"
    else
        die "pg_restore --list refuse ce dump : fichier illegisible"
    fi
else
    warn "pg_restore absent : le dump n a pas pu etre relu"
fi

# --- empreinte SHA-256 -----------------------------------------------------

if command -v sha256sum >/dev/null 2>&1; then
    sha=$(sha256sum "$out_path" | cut -d ' ' -f 1)
elif command -v shasum >/dev/null 2>&1; then
    sha=$(shasum -a 256 "$out_path" | cut -d ' ' -f 1)
else
    sha=""
fi

if [ -n "$sha" ]; then
    printf '%s  %s\n' "$sha" "$name" > "$out_path.sha256"
    log "SHA-256    : $sha"
else
    warn "aucun outil SHA-256 : empreinte non produite"
fi

# --- rotation (RAPPORT PAR DEFAUT, suppression sur ROTATE=1 uniquement) ------

# ls plutot que glob nu : sans nullglob, un glob sans correspondance laisserait
# une chaine literale et ferait croire a 1 dump present.
count=$(ls -1 "$DUMP_DIR"/smart-greenhouse-db_*.dump 2>/dev/null | wc -l | tr -d ' ')
count=${count:-0}
log "dumps      : $count fichier(s) dans $DUMP_DIR"

if [ "$ROTATE" = "1" ]; then
    if [ "$count" -le "$KEEP" ]; then
        log "rotation   : rien a faire (KEEP=$KEEP)"
    else
        # Tri croissant par nom = ordre chronologique pour un horodatage UTC
        victims=$(ls -1 "$DUMP_DIR"/smart-greenhouse-db_*.dump 2>/dev/null |
                  sort | head -n "$((count - KEEP))")
        for v in $victims; do
            log "rotation   : suppression de $(basename "$v") (ROTATE=1, KEEP=$KEEP)"
            rm -f "$v" "$v.sha256" "$v.gpg" || die "echec de suppression de $v"
        done
    fi
else
    excess=$((count - KEEP))
    if [ "$excess" -gt 0 ]; then
        log "rotation   : $excess fichier(s) au-dela de KEEP=$KEEP"
        log "rotation   : NON SUPPRIME - definir ROTATE=1 pour activer"
    else
        log "rotation   : rien a faire (KEEP=$KEEP)"
    fi
fi

log "fin de sauvegarde - OK"
exit 0
