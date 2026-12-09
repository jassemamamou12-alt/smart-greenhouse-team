<#
.SYNOPSIS
  Sauvegarde reproductible et verrouillee de la base Render Smart Greenhouse.

.DESCRIPTION
  Realise les 10 points exigees par la mission PostgreSQL, SANS JAMAIS
  afficher ni enregistrer le moindre secret.

    1. Lit la connexion dans  <dossier>\.source_url   (jamais affiche)
    2. pg_dump en version 18 via l'image docker postgres:18-alpine
       (le pg_dump 16 local REFUSE de se connecter a un serveur 18.7)
    3. SSL impose : sslmode=require, ajoute si absent
    4. Nom de fichier horodate EN UTC :  smart-greenhouse-db_AAAAMMJJ-HHMM_utc.dump
    5. Controle de l'archive avec pg_restore --list (meme image docker)
    6. Calcul du SHA-256  ->  fichier .sha256 (format "<hash>  <nom>")
    7. Chiffrement GPG symetrique AES256  ->  fichier .gpg
    8. Verification : dechiffrement vers un temporaire, SHA-256 compare,
       puis effacement du temporaire
    9. Journalisation dans backup.log
   10. Aucun secret dans la sortie, le journal ou les variables d'environnement
       du processus fils.

  NE SUPPRIME JAMAIS d ancienne sauvegarde (regle absolue de la mission).
  La rotation se fait a la main, apres validation.

.PARAMETER Dossier
  Dossier de sauvegarde. Defaut : C:\Users\jasse\backups\smart-greenhouse

.PARAMETER SansChiffrement
  Sauter l'etape GPG (utile uniquement pour un test de la chaine).

.PARAMETER SansSourceUrl
  Utiliser $SourceUrl fourni a l'appel au lieu de lire .source_url
  (usage interne / test. La valeur n'est jamais affichee).

.PARAMETER PhraseSecrete
  Phrase secrete GPG fournie sous forme de SecureString en MEMOIRE, pour
  permettre une saisie unique partagee avec un autre script (voir
  session-chiffrement.ps1). Si absent, comportement d'origine :
  Read-Host -AsSecureString (saisie masquee, jamais stockee).

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File backup-db.ps1

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File backup-db.ps1 -SansChiffrement
#>
[CmdletBinding()]
param(
    [string]$Dossier = 'C:\Users\jasse\backups\smart-greenhouse',
    [switch]$SansChiffrement,
    [SecureString]$SourceUrl,
    # Saisie unique partagee avec session-chiffrement.ps1 (jamais affichee,
    # jamais ecrite sur disque, jamais dans la ligne de commande)
    [SecureString]$PhraseSecrete
)

$ErrorActionPreference = 'Stop'

# --- Outils -------------------------------------------------------------
$GPG     = 'C:\Program Files\Git\usr\bin\gpg.exe'
$IMAGE   = 'postgres:18-alpine'
$LOG     = Join-Path $Dossier 'backup.log'
$Fichier = Join-Path $Dossier '.source_url'

# --- Journal ------------------------------------------------------------
function Write-Log([string]$Message, [string]$Level = 'INFO') {
    $line = '{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    Add-Content -Path $LOG -Value $line -Encoding UTF8
    if ($Level -eq 'ERROR') { Write-Host $line -ForegroundColor Red }
}

# --- Lecture discrete de l'URL (point 1 + 10) --------------------------
function Get-SourceUrl {
    if ($PSBoundParameters.ContainsKey('SourceUrl')) {
        $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($SourceUrl)
        try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b) }
        finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b) }
    }
    if (-not (Test-Path $Fichier)) {
        throw "Fichier de connexion introuvable : .source_url (jamais affiche ni copie)"
    }
    $url = (Get-Content $Fichier -Raw).Trim()
    if ([string]::IsNullOrWhiteSpace($url)) { throw '.source_url vide' }
    return $url
}

# --- GPG via un processus fils : la phrase secrete est ecrite octet par
#     octet dans stdin, jamais dans la ligne de commande ni dans un fichier.
#     (Windows PowerShell 5.1 = .NET Framework : ProcessStartInfo.ArgumentList
#      N'EXISTE PAS -> on construit la chaine d'arguments a la main.)
function ConvertTo-Arg([string]$Value) {
    if ($Value -match '[\s"]') { return '"' + ($Value -replace '"', '\"') + '"' }
    return $Value
}

function Invoke-Gpg([string[]]$Arguments, [SecureString]$Passphrase, [string]$Stdin) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $GPG
    $psi.Arguments = (($Arguments | ForEach-Object { ConvertTo-Arg $_ }) -join ' ')
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true

    $p = [System.Diagnostics.Process]::Start($psi)

    if ($Passphrase) {
        $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Passphrase)
        try {
            $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b)
            $bytes = [Text.Encoding]::UTF8.GetBytes($plain + "`n")
            $p.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
            $p.StandardInput.BaseStream.Flush()
        } finally {
            $plain = $null
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b)
        }
    }
    if ($Stdin) {
        $sb = [Text.Encoding]::UTF8.GetBytes($Stdin)
        $p.StandardInput.BaseStream.Write($sb, 0, $sb.Length)
    }
    $p.StandardInput.Close()

    $out = $p.StandardOutput.ReadToEnd()
    $err = $p.StandardError.ReadToEnd()
    $p.WaitForExit()

    return [pscustomobject]@{ ExitCode = $p.ExitCode; StdOut = $out; StdErr = $err }
}

# --- Debut -------------------------------------------------------------
Write-Host '=== SAUVEGARDE Smart Greenhouse ===' -ForegroundColor Cyan
Write-Log 'Debut de sauvegarde'

# Verifications d outil (point 2)
$docker = Get-Command docker -ErrorAction SilentlyContinue
if (-not $docker) { Write-Log 'docker absent du PATH' 'ERROR'; exit 1 }
docker info 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) { Write-Log 'daemon Docker non disponible' 'ERROR'; exit 1 }
if (-not $SansChiffrement -and -not (Test-Path $GPG)) { Write-Log "gpg introuvable : $GPG" 'ERROR'; exit 1 }

# L'URL ne sort jamais de cette fonction
$url = Get-SourceUrl
# Point 3 : SSL
if ($url -match 'sslmode=') { $url = $url -replace 'sslmode=[^&]*', 'sslmode=require' }
elseif ($url -match '\?')   { $url = $url + '&sslmode=require' }
else                        { $url = $url + '?sslmode=require' }

# Point 4 : horodatage UTC
$ts  = (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmm')
$name = "smart-greenhouse-db_${ts}_utc.dump"
$path = Join-Path $Dossier $name

if (Test-Path $path) { Write-Log "fichier deja present : $name" 'ERROR'; $url = $null; exit 1 }

# --- Point 2 : pg_dump 18 dans Docker --------------------------------
# L'URL est transmise par STDIN du conteneur : elle n'apparait ni dans la
# sortie, ni dans la ligne de commande (donc ni dans la liste des processus).
#
# PIEGE CORRIGE (constate le 07/12/2026, premiere execution reelle) :
# PowerShell 5.1 ajoute un CR (0x0D) en fin de ligne lorsqu'on pipe une
# chaine vers un programme natif  ($url | docker run -i ... ).
# Sous Alpine, "read -r SRC" conserve ce CR, si bien que pg_dump recevait
#     sslmode=require<CR>
# et refusait avec :
#     pg_dump: error: invalid sslmode value: "require"
# Les neutralisations "tr -d \r", "tr -d \015" ou "sed s/\r$//" NE
# fonctionnent PAS sous busybox (verifie experimentalement).
# On ecrit donc les octets soi-meme, avec pour seule fin de ligne un LF
# (0x0A) : ni CR parasite, ni URL dans la ligne de commande.
Write-Host "[1/6] pg_dump (image $IMAGE) ..."
$mount    = $Dossier -replace '\\', '/'
$dockerExe = (Get-Command docker).Source
$shScript  = 'read -r SRC; exec pg_dump --format=custom --no-owner --no-privileges "$SRC" -f "/backup/$NAME"'

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $dockerExe
$psi.Arguments = (@('run', '--rm', '-i',
                    '-v', "${mount}:/backup",
                    '-e', "NAME=$name",
                    $IMAGE, 'sh', '-c', $shScript) |
                  ForEach-Object { ConvertTo-Arg $_ }) -join ' '
$psi.UseShellExecute = $false
$psi.RedirectStandardInput = $true
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$psi.CreateNoWindow = $true

$proc = [System.Diagnostics.Process]::Start($psi)
# Fin de ligne LF SEULEMENT : c'est tout le point du correctif.
$bytes = [Text.Encoding]::UTF8.GetBytes($url + "`n")
$proc.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
$proc.StandardInput.BaseStream.Flush()
$proc.StandardInput.Close()
$sortie = $proc.StandardOutput.ReadToEnd()
$erreur = $proc.StandardError.ReadToEnd()
$proc.WaitForExit()
$dumpExit = $proc.ExitCode

# Masquage de secours : l'URL ne doit jamais apparaitre dans la console.
if ($url) {
    $sortie = $sortie -replace [regex]::Escape($url), '***URL-MASQUEE***'
    $erreur = $erreur -replace [regex]::Escape($url), '***URL-MASQUEE***'
}
if ($sortie.Trim()) { Write-Host ($sortie.Trim() -split "`n" | ForEach-Object { "    $_" }) }
if ($erreur.Trim()) { Write-Host ($erreur.Trim() -split "`n" | ForEach-Object { "    $_" }) -ForegroundColor Yellow }

$url = $null

if ($dumpExit -ne 0) {
    Write-Log "pg_dump en echec (exit=$dumpExit)" 'ERROR'
    # Jamais de suppression de dump : on marque le fichier incomplet.
    if (Test-Path $path) { Rename-Item $path "$name.INCOMPLET" -Force }
    exit 1
}
if (-not (Test-Path $path)) { Write-Log 'pg_dump n a produit aucun fichier' 'ERROR'; exit 1 }

$t = Get-Item $path
if ($t.Length -lt 1024) {
    Write-Log "dump anormalement petit ($($t.Length) octets)" 'ERROR'
    Rename-Item $path "$name.INCOMPLET" -Force
    exit 1
}
Write-Log "pg_dump OK : $name ($($t.Length) octets)"

# --- Point 5 : pg_restore --list --------------------------------------
Write-Host '[2/6] pg_restore --list ...'
$lst = docker run --rm -v "${mount}:/backup:ro" $IMAGE pg_restore --list "/backup/$name" 2>&1
$listExit = $LASTEXITCODE

if ($listExit -ne 0) {
    Write-Log "pg_restore --list en echec (exit=$listExit)" 'ERROR'
    exit 1
}
$toc = ($lst | Where-Object { $_ -match '^\d+;' }).Count
$attendues = @('TABLE public measurements', 'TABLE public devices',
               'TABLE public sensors', 'TABLE public users', 'SEQUENCE SET public measurements_id_seq')
$manquantes = $attendues | Where-Object { $l = $_; -not ($lst | Where-Object { $_ -match [regex]::Escape($l) }) }
if ($manquantes) {
    Write-Log ("archive incomplete, elements manquants : " + ($manquantes -join ', ')) 'ERROR'
    exit 1
}
Write-Log "pg_restore --list OK : $toc entrees TOC"

# --- Point 6 : SHA-256 -------------------------------------------------
Write-Host '[3/6] SHA-256 ...'
$hash = (Get-FileHash $path -Algorithm SHA256).Hash.ToLower()
$shaFile = "$path.sha256"
Set-Content -Path $shaFile -Value ("{0}  {1}" -f $hash, $name) -Encoding ascii -NoNewline
Write-Log "SHA-256 : $hash"

# --- Points 7 + 8 : GPG et verification -------------------------------
if (-not $SansChiffrement) {
    Write-Host '[4/6] Chiffrement GPG (AES256) ...'
    if ($PhraseSecrete) {
        # Saisie unique : la phrase vient du lanceur, en memoire uniquement
        $sec = $PhraseSecrete
    } else {
        $sec = Read-Host -Prompt '  Phrase secrete GPG (ne sera ni affichee ni enregistree)' -AsSecureString
    }
    if ($sec.Length -lt 8) { Write-Log 'phrase secrete trop courte (8 caracteres min)' 'ERROR'; $url = $null; exit 1 }

    $gpgFile = "$path.gpg"
    if (Test-Path $gpgFile) { Write-Log "fichier .gpg deja present : $name.gpg" 'ERROR'; exit 1 }

    $r = Invoke-Gpg @('--batch', '--yes', '--pinentry-mode', 'loopback',
                      '--passphrase-fd', '0', '--symmetric', '--cipher-algo', 'AES256',
                      '--output', $gpgFile, $path) $sec $null
    if ($r.ExitCode -ne 0) {
        Write-Log "chiffrement GPG en echec (exit=$($r.ExitCode))" 'ERROR'
        $sec = $null
        exit 1
    }
    Write-Log "GPG OK : $name.gpg ($((Get-Item $gpgFile).Length) octets)"

    Write-Host '[5/6] Verification du dechiffrement ...'
    $tmp = Join-Path $env:TEMP ("sg-verify-" + [guid]::NewGuid().ToString('N') + '.dump')
    $r2 = Invoke-Gpg @('--batch', '--yes', '--pinentry-mode', 'loopback',
                       '--passphrase-fd', '0', '--decrypt', '--output', $tmp, $gpgFile) $sec $null
    $sec = $null

    if ($r2.ExitCode -ne 0) {
        Write-Log "dechiffrement en echec (exit=$($r2.ExitCode))" 'ERROR'
        if (Test-Path $tmp) { Remove-Item $tmp -Force }
        exit 1
    }
    $hash2 = (Get-FileHash $tmp -Algorithm SHA256).Hash.ToLower()
    Remove-Item $tmp -Force -ErrorAction SilentlyContinue

    if ($hash2 -ne $hash) {
        Write-Log "VERIFICATION KO : SHA-256 du dechiffrement different ($hash2)" 'ERROR'
        exit 1
    }
    Write-Log "verification GPG OK : le dechiffrement restitue le meme SHA-256"
} else {
    Write-Host '[4-5/6] Chiffrement GPG SENTE (option -SansChiffrement)' -ForegroundColor Yellow
    Write-Log 'chiffrement GPG saute (option -SansChiffrement)' 'WARN'
}

# --- Point 9 : bilan ---------------------------------------------------
Write-Host '[6/6] Bilan ...' -ForegroundColor Cyan
$finals = Get-ChildItem $Dossier -File | Where-Object { $_.Name -like "*${ts}_utc*" }
Write-Log 'Fin de sauvegarde - OK'
Write-Host ''
Write-Host '=== Fichiers produits ===' -ForegroundColor Green
$finals | Select-Object Name, @{n = 'Octets'; e = { $_.Length } }, LastWriteTime |
    Format-Table -AutoSize
Write-Host '=== Dossier complet (aucune suppression effectuee) ===' -ForegroundColor Green
Get-ChildItem $Dossier -File | Sort-Object Name |
    Select-Object Name, @{n = 'Octets'; e = { $_.Length } } | Format-Table -AutoSize
Write-Host "SHA-256 : $hash" -ForegroundColor Green
Write-Host ''
Write-Log "Bilan : $($finals.Count) fichier(s) produit(s)"
exit 0
