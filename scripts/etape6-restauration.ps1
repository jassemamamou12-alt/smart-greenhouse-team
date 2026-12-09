<#
.SYNOPSIS
  ETAPE 6 — Test de restauration COMPLET dans une base locale independante.

.DESCRIPTION
  NE TOUCHE JAMAIS A LA BASE DE PRODUCTION.
  Restaure un dump dans un conteneur PostgreSQL 18 dedie, separe de la
  restauration du 05/12 (greenhouse-restore-test), puis produit un rapport
  de validation : tables, donnees, migrations, contraintes, index,
  sequences, relations, comptes et appareils.

  Conteneur cible : greenhouse-restore-1412  (port 5434)
  Base cible      : greenhouse_restore_1412
  Utilisateur     : restore_test_1412

  Le conteneur existant greenhouse-restore-test n'est PAS modifie.

.PARAMETER Dump
  Nom du dump a restaurer. Defaut : le plus recent du dossier.

.PARAMETER Dossier
  Dossier des sauvegardes.

.PARAMETER Rapport
  Fichier Markdown du rapport de validation.
#>
[CmdletBinding()]
param(
    [string]$Dossier = 'C:\Users\jasse\backups\smart-greenhouse',
    [string]$Dump,
    [string]$Rapport = 'C:\Users\jasse\Desktop\bdd-expiry-mission\RAPPORT_RESTORE_1412.md'
)

$ErrorActionPreference = 'Stop'

$CONTENEUR = 'greenhouse-restore-1412'
$BASE      = 'greenhouse_restore_1412'
$USER      = 'restore_test_1412'
$PORT      = '5434'
$IMAGE     = 'postgres:18-alpine'

if (-not $Dump) {
    $Dump = (Get-ChildItem $Dossier -File -Filter '*.dump' |
             Sort-Object LastWriteTime -Descending | Select-Object -First 1).Name
}
if (-not $Dump) { throw 'Aucun dump trouve.' }
$DumpPath = Join-Path $Dossier $Dump
if (-not (Test-Path $DumpPath)) { throw "Dump introuvable : $Dump" }

Write-Host '=== ETAPE 6 — Test de restauration complet ===' -ForegroundColor Cyan
Write-Host "Dump source : $Dump ($((Get-Item $DumpPath).Length) octets)"
Write-Host "Conteneur   : $CONTENEUR (port $PORT) — SEPARÉ de greenhouse-restore-test"
Write-Host ''

# --- 0. SHA-256 du dump avant restauration -----------------------------
$hashAvant = (Get-FileHash $DumpPath -Algorithm SHA256).Hash.ToLower()
Write-Host "[0] SHA-256 du dump : $hashAvant"

# --- 1. Conteneur vierge ----------------------------------------------
Write-Host '[1] Creation du conteneur de test...'
docker rm -f $CONTENEUR 2>$null | Out-Null
docker run --rm -d --name $CONTENEUR `
    -e POSTGRES_DB=$BASE -e POSTGRES_USER=$USER -e POSTGRES_PASSWORD='restore-test-only' `
    -p "${PORT}:5432" $IMAGE | Out-Null

$pret = $false
for ($i = 1; $i -le 30; $i++) {
    docker exec $CONTENEUR pg_isready -U $USER -d $BASE 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { $pret = $true; break }
    Start-Sleep -Seconds 2
}
if (-not $pret) { throw 'Le conteneur de restauration ne demarre pas.' }
Write-Host '    conteneur pret'

# --- 2. Restauration ---------------------------------------------------
Write-Host '[2] pg_restore ...'
$mount = $Dossier -replace '\\', '/'
# PGPASSWORD : la restauration se fait en TCP depuis un conteneur jetable
# vers le conteneur cible. Sans lui, pg_restore ouvre un prompt "Password:"
# sur stderr et, sous EAP=Stop, PowerShell 5.1 transforme ce stderr en
# erreur fatale (constate le 07/12/2026). EAP=Continue le temps de
# l'appel natif : seules les codes de sortie ci-dessous decident de la suite.
$eapPrec = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
docker run --rm -e PGPASSWORD='restore-test-only' -v "${mount}:/backup:ro" $IMAGE `
    pg_restore --no-owner --no-privileges --dbname=$BASE `
    --username=$USER --host=host.docker.internal --port=$PORT "/backup/$Dump" 2>&1 |
    ForEach-Object { "    $_" }
$restoreExit = $LASTEXITCODE
$ErrorActionPreference = $eapPrec
if ($restoreExit -ne 0) { throw "pg_restore en echec (exit=$restoreExit)" }
Write-Host '    restauration OK'

# --- 3. Requetes de validation (lecture seule) -------------------------
Write-Host '[3] Validation ...'
$sql = @'
SET default_transaction_read_only = on;
SELECT 'VERSION', version();
SELECT 'TABLE', table_name FROM information_schema.tables
 WHERE table_schema='public' AND table_type='BASE TABLE' ORDER BY 1,2;
SELECT 'MIGRATION', version||' | '||executed_at FROM doctrine_migration_versions ORDER BY version;
SELECT 'CONTRAINTE', contype::text||' = '||count(*) FROM pg_constraint
 WHERE connamespace='public'::regnamespace GROUP BY contype ORDER BY contype;
SELECT 'INDEX', count(*)::text FROM pg_indexes WHERE schemaname='public';
SELECT 'LIGNES', 'users='||count(*) FROM users
UNION ALL SELECT 'LIGNES','devices='||count(*) FROM devices
UNION ALL SELECT 'LIGNES','sensors='||count(*) FROM sensors
UNION ALL SELECT 'LIGNES','measurements='||count(*) FROM measurements
UNION ALL SELECT 'LIGNES','commands='||count(*) FROM commands;
SELECT 'ID', 'users '||coalesce(min(id)::text,'-')||'..'||coalesce(max(id)::text,'-') FROM users
UNION ALL SELECT 'ID','devices '||min(id)||'..'||max(id) FROM devices
UNION ALL SELECT 'ID','sensors '||min(id)||'..'||max(id) FROM sensors
UNION ALL SELECT 'ID','measurements '||min(id)||'..'||max(id) FROM measurements;
SELECT 'DATES', 'measured_at '||min(measured_at)||' -> '||max(measured_at) FROM measurements;
SELECT 'SEQ', 'users '||(SELECT last_value FROM users_id_seq)||' is_called='||(SELECT is_called FROM users_id_seq)
UNION ALL SELECT 'SEQ','devices '||(SELECT last_value FROM devices_id_seq)||' is_called='||(SELECT is_called FROM devices_id_seq)
UNION ALL SELECT 'SEQ','sensors '||(SELECT last_value FROM sensors_id_seq)||' is_called='||(SELECT is_called FROM sensors_id_seq)
UNION ALL SELECT 'SEQ','measurements '||(SELECT last_value FROM measurements_id_seq)||' is_called='||(SELECT is_called FROM measurements_id_seq)
UNION ALL SELECT 'SEQ','commands '||(SELECT last_value FROM commands_id_seq)||' is_called='||(SELECT is_called FROM commands_id_seq);
SELECT 'ORPHELIN','measurements->sensors='||count(*) FROM measurements m
 LEFT JOIN sensors s ON s.id=m.sensor_id WHERE s.id IS NULL;
SELECT 'ORPHELIN','sensors->devices='||count(*) FROM sensors s
 LEFT JOIN devices d ON d.id=s.device_id WHERE d.id IS NULL;
SELECT 'ORPHELIN','devices->users='||count(*) FROM devices d
 LEFT JOIN users u ON u.id=d.user_id WHERE u.id IS NULL;
SELECT 'COMPTE', email||' | '||full_name FROM users ORDER BY id;
SELECT 'APPAREIL', name||' | '||location||' | actif='||is_active FROM devices ORDER BY id;
'@

$sqlFile = Join-Path $env:TEMP 'sg-restore-check.sql'
# ASCII explicite : un BOM UTF-8 en tete ferait echouer psql.
Set-Content -Path $sqlFile -Value $sql -Encoding ASCII -NoNewline
# PowerShell n'a pas d'operateur de redirection fichier : on passe le SQL par stdin.
$res = Get-Content $sqlFile -Raw |
    docker exec -i $CONTENEUR psql -U $USER -d $BASE -v ON_ERROR_STOP=1 -tA -f - 2>&1
$checkExit = $LASTEXITCODE
Remove-Item $sqlFile -Force

# --- 4. SHA-256 apres restauration (le dump ne doit pas avoir bouge) ---
$hashApres = (Get-FileHash $DumpPath -Algorithm SHA256).Hash.ToLower()
$memeHash = ($hashAvant -eq $hashApres)

# --- 5. Rapport --------------------------------------------------------
$lignes = @()
$lignes += '# Rapport de validation de restauration — 14/12/2026'
$lignes += ''
$lignes += "- **Dump** : ``$Dump``"
$lignes += "- **Taille** : $((Get-Item $DumpPath).Length) octets"
$lignes += "- **SHA-256 avant** : ``$hashAvant``"
$lignes += "- **SHA-256 apres**  : ``$hashApres``"
$lignes += "- **Integrite du dump** : $(if ($memeHash) { 'OK — identique' } else { '**KO — le dump a change**' })"
$lignes += "- **Conteneur** : ``$CONTENEUR`` (PostgreSQL 18, port $PORT) — isole de ``greenhouse-restore-test``"
$lignes += "- **Requetes de validation** : exit $checkExit"
$lignes += ''
$lignes += '## Sortie de validation'
$lignes += ''
$lignes += '```'
$lignes += ($res | ForEach-Object { "$_" })
$lignes += '```'
$lignes += ''
if ($checkExit -eq 0 -and $memeHash) {
    $lignes += '**STATUT : VALIDATION REUSSIE**'
} else {
    $lignes += '**STATUT : A REVOIR**'
}
Set-Content -Path $Rapport -Value $lignes -Encoding UTF8

Write-Host ''
Write-Host '=== Sortie de validation ===' -ForegroundColor Cyan
$res | ForEach-Object { Write-Host "  $_" }
Write-Host ''
Write-Host "Rapport ecrit : $Rapport" -ForegroundColor Green
Write-Host ''
Write-Host '--- Le conteneur reste disponible pour inspection ---' -ForegroundColor Yellow
Write-Host "  docker exec -it $CONTENEUR psql -U $USER -d $BASE"
Write-Host "  Arreter : docker rm -f $CONTENEUR"
exit $(if ($checkExit -eq 0 -and $memeHash) { 0 } else { 1 })
