<#
.SYNOPSIS
  ETAPE 4 — Chiffrement GPG AES256 des dumps Smart Greenhouse + verification.

.DESCRIPTION
  Deux operations possibles, la phrase secrete est demandee UNE SEULE fois,
  en saisie masquee (Read-Host -AsSecureString) :
    * si le .gpg existe deja  -> VERIFICATION :
        dechiffrement vers un fichier temporaire, comparaison du SHA-256
        avec le .dump d'origine, puis effacement du temporaire.
    * s'il n'existe pas       -> CHIFFREMENT :
        AES256, puis la meme verification.

  Aucun secret n'est affiche ni ecrit sur disque. Le fichier .dump d'origine
  n'est JAMAIS modifie ni supprime.

.PARAMETER Dossier
  Dossier des sauvegardes. Defaut : C:\Users\jasse\backups\smart-greenhouse

.PARAMETER Noms
  Noms de dumps a traiter. Defaut : les deux dumps du 05/12.

.PARAMETER PhraseSecrete
  Phrase secrete GPG fournie sous forme de SecureString en MEMOIRE, pour
  permettre une saisie unique partagee avec backup-db.ps1 (voir
  session-chiffrement.ps1). Si absent, comportement d'origine :
  Read-Host -AsSecureString (saisie masquee, jamais stockee).

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File etape4-chiffrement.ps1
#>
[CmdletBinding()]
param(
    [string]$Dossier = 'C:\Users\jasse\backups\smart-greenhouse',
    [string[]]$Noms = @(
        'smart-greenhouse-db_20261205-1441_utc.dump',
        'smart-greenhouse-db_20261205-1506_utc.dump'
    ),
    # Saisie unique partagee avec backup-db.ps1 (jamais affichee, jamais
    # ecrite sur disque, jamais dans la ligne de commande)
    [SecureString]$PhraseSecrete
)

$ErrorActionPreference = 'Stop'
$GPG = 'C:\Program Files\Git\usr\bin\gpg.exe'

if (-not (Test-Path $GPG)) { Write-Host "gpg introuvable : $GPG" -ForegroundColor Red; exit 1 }

function ConvertTo-Arg([string]$Value) {
    if ($Value -match '[\s"]') { return '"' + ($Value -replace '"', '\"') + '"' }
    return $Value
}

# gpg lance en processus fils : la phrase part par stdin, jamais en argument
function Invoke-Gpg([string[]]$Arguments, [SecureString]$Passphrase) {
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
    $p.StandardInput.Close()
    $out = $p.StandardOutput.ReadToEnd()
    $err = $p.StandardError.ReadToEnd()
    $p.WaitForExit()
    return [pscustomobject]@{ ExitCode = $p.ExitCode; StdOut = $out; StdErr = $err }
}

Write-Host '=== ETAPE 4 — Chiffrement / verification GPG ===' -ForegroundColor Cyan
Write-Host "Dossier : $Dossier"
Write-Host ''

if ($PhraseSecrete) {
    # Saisie unique : la phrase vient du lanceur, en memoire uniquement
    $sec = $PhraseSecrete
} else {
    $sec = Read-Host -Prompt 'Phrase secrete GPG (masquee, jamais stockee)' -AsSecureString
}
if ($sec.Length -lt 8) { Write-Host 'Trop court (8 caracteres minimum).' -ForegroundColor Red; exit 1 }

$echec = 0
foreach ($nom in $Noms) {
    $dump = Join-Path $Dossier $nom
    $gpgF = "$dump.gpg"

    if (-not (Test-Path $dump)) { Write-Host "[ABSENT] $nom" -ForegroundColor Yellow; continue }

    $hashRef = (Get-FileHash $dump -Algorithm SHA256).Hash.ToLower()
    Write-Host ''
    Write-Host "--- $nom ---"
    Write-Host "    SHA-256 de reference : $hashRef"

    if (Test-Path $gpgF) {
        # -------- VERIFICATION --------
        Write-Host '    Le .gpg existe -> VERIFICATION du dechiffrement'
        $tmp = Join-Path $env:TEMP ("sg4-" + [guid]::NewGuid().ToString('N') + '.dump')
        $r = Invoke-Gpg @('--batch', '--yes', '--pinentry-mode', 'loopback',
                          '--passphrase-fd', '0', '--decrypt', '--output', $tmp, $gpgF) $sec
        if ($r.ExitCode -ne 0) {
            Write-Host "    ECHEC dechiffrement (exit=$($r.ExitCode)) : phrase secrete erronee ?" -ForegroundColor Red
            $echec++
        } else {
            $h2 = (Get-FileHash $tmp -Algorithm SHA256).Hash.ToLower()
            Remove-Item $tmp -Force -ErrorAction SilentlyContinue
            if ($h2 -eq $hashRef) {
                Write-Host "    OK  le dechiffrement restitue le meme SHA-256" -ForegroundColor Green
            } else {
                Write-Host "    KO  SHA-256 different : $h2" -ForegroundColor Red
                $echec++
            }
        }
    } else {
        # -------- CHIFFREMENT --------
        Write-Host '    Pas de .gpg -> CHIFFREMENT AES256'
        $r = Invoke-Gpg @('--batch', '--yes', '--pinentry-mode', 'loopback',
                          '--passphrase-fd', '0', '--symmetric', '--cipher-algo', 'AES256',
                          '--output', $gpgF, $dump) $sec
        if ($r.ExitCode -ne 0) {
            Write-Host "    ECHEC chiffrement (exit=$($r.ExitCode))" -ForegroundColor Red
            $echec++
            continue
        }
        Write-Host "    OK  $nom.gpg  ($((Get-Item $gpgF).Length) octets)"

        # verification immediate
        $tmp = Join-Path $env:TEMP ("sg4-" + [guid]::NewGuid().ToString('N') + '.dump')
        $r2 = Invoke-Gpg @('--batch', '--yes', '--pinentry-mode', 'loopback',
                           '--passphrase-fd', '0', '--decrypt', '--output', $tmp, $gpgF) $sec
        if ($r2.ExitCode -ne 0) {
            Write-Host "    ECHEC verification (exit=$($r2.ExitCode))" -ForegroundColor Red
            $echec++
        } else {
            $h2 = (Get-FileHash $tmp -Algorithm SHA256).Hash.ToLower()
            Remove-Item $tmp -Force -ErrorAction SilentlyContinue
            if ($h2 -eq $hashRef) {
                Write-Host '    OK  verification : meme SHA-256 apres dechiffrement' -ForegroundColor Green
            } else {
                Write-Host "    KO  SHA-256 different : $h2" -ForegroundColor Red
                $echec++
            }
        }
    }
}

$sec = $null
Write-Host ''
Write-Host '--- Fichiers du dossier (aucune suppression) ---' -ForegroundColor Cyan
Get-ChildItem $Dossier -File | Sort-Object Name |
    Select-Object Name, @{n = 'Octets'; e = { $_.Length } } | Format-Table -AutoSize

if ($echec -gt 0) { Write-Host "$echec operation(s) en echec." -ForegroundColor Red; exit 1 }
Write-Host 'ETAPE 4 TERMINEE — tout est verifie.' -ForegroundColor Green
exit 0
