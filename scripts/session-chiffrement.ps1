<#
.SYNOPSIS
  Session unique de sauvegarde + ETAPE 4 : UNE SEULE saisie masquee.

.DESCRIPTION
  Ouvre une fenetre Windows (saisie masquee, la phrase n'est jamais
  affichee, jamais ecrite sur disque, jamais dans la ligne de commande,
  jamais dans un fichier journal), puis enchaîne dans l'ordre :

    1. VERIFICATION de la phrase contre le .gpg du dump 14:41 (05/12)
       qui existe deja -> si la phrase est fausse, ON ARRETE TOUT
       avant de chiffrer quoi que ce soit de nouveau ;
    2. SAUVEGARDE du jour via backup-db.ps1 (pg_dump 18 en Docker,
       SHA-256, chiffrement AES256, verification du dechiffrement) ;
    3. ETAPE 4 sur les dumps 15:06 (05/12) et 20:10 (07/12)
       -> chiffrement AES256 + verification immediate.

  Aucun dump n'est modifie ni supprime a aucune etape.

.PARAMETER Dossier
  Dossier des sauvegardes. Defaut : C:\Users\jasse\backups\smart-greenhouse

.PARAMETER SansSauvegarde
  Ne faire que l'etape 4 (sauter l'etape 2, la sauvegarde du jour).

.PARAMETER SansEtape4
  Ne faire que la sauvegarde du jour (sauter l'etape 4).

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\session-chiffrement.ps1
#>
[CmdletBinding()]
param(
    [string]$Dossier = 'C:\Users\jasse\backups\smart-greenhouse',
    [switch]$SansSauvegarde,
    [switch]$SansEtape4
)

$ErrorActionPreference = 'Stop'
$racine = $PSScriptRoot
if (-not $racine) { $racine = (Get-Location).Path }

$NOM_1441 = 'smart-greenhouse-db_20261205-1441_utc.dump'
$NOM_1506 = 'smart-greenhouse-db_20261205-1506_utc.dump'
$NOM_2010 = 'smart-greenhouse-db_20261207-2010_utc.dump'

# =====================================================================
# 1. Saisie unique masquee (fenetre Windows)
# =====================================================================
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Smart Greenhouse - phrase secrete GPG'
$form.Size = New-Object System.Drawing.Size(470, 240)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.MinimizeBox = $false
$form.TopMost = $true
$form.BackColor = [System.Drawing.Color]::FromArgb(15, 32, 64)

$titre = New-Object System.Windows.Forms.Label
$titre.Text = 'Saisie unique - session du ' + (Get-Date -Format 'dd/MM/yyyy HH:mm')
$titre.ForeColor = [System.Drawing.Color]::White
$titre.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
$titre.AutoSize = $true
$titre.Location = New-Object System.Drawing.Point(18, 16)
$form.Controls.Add($titre)

$etiq = New-Object System.Windows.Forms.Label
$etiq.Text = 'Phrase secrete GPG (8 caracteres minimum, masquee) :'
$etiq.ForeColor = [System.Drawing.Color]::FromArgb(200, 220, 255)
$etiq.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$etiq.AutoSize = $true
$etiq.Location = New-Object System.Drawing.Point(18, 56)
$form.Controls.Add($etiq)

$boite = New-Object System.Windows.Forms.TextBox
$boite.Location = New-Object System.Drawing.Point(20, 80)
$boite.Size = New-Object System.Drawing.Size(410, 24)
$boite.UseSystemPasswordChar = $true
$boite.Font = New-Object System.Drawing.Font('Consolas', 11)
$form.Controls.Add($boite)

$aide = New-Object System.Windows.Forms.Label
$aide.Text = "Utilisee pour : verification du dump 14:41, sauvegarde du`njour, chiffrement des dumps 15:06 et 20:10.`
`nLa phrase ne reste qu'en memoire, puis est effacee."
$aide.ForeColor = [System.Drawing.Color]::FromArgb(150, 175, 215)
$aide.Font = New-Object System.Drawing.Font('Segoe UI', 8)
$aide.Size = New-Object System.Drawing.Size(410, 58)
$aide.Location = New-Object System.Drawing.Point(20, 112)
$form.Controls.Add($aide)

$ok = New-Object System.Windows.Forms.Button
$ok.Text = 'Demarrer'
$ok.Size = New-Object System.Drawing.Size(130, 32)
$ok.Location = New-Object System.Drawing.Point(200, 176)
$ok.BackColor = [System.Drawing.Color]::FromArgb(0, 120, 215)
$ok.ForeColor = [System.Drawing.Color]::White
$ok.FlatStyle = 'Flat'
$ok.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$ok.DialogResult = [System.Windows.Forms.DialogResult]::OK
$form.AcceptButton = $ok
$form.Controls.Add($ok)

$annuler = New-Object System.Windows.Forms.Button
$annuler.Text = 'Annuler'
$annuler.Size = New-Object System.Drawing.Size(90, 32)
$annuler.Location = New-Object System.Drawing.Point(340, 176)
$annuler.FlatStyle = 'Flat'
$annuler.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
$form.CancelButton = $annuler
$form.Controls.Add($annuler)

Write-Host '=== SESSION SAUVEGARDE + ETAPE 4 ===' -ForegroundColor Cyan
Write-Host 'Fenetre de saisie ouverte (masquee)...' -ForegroundColor Cyan

$dialogue = $form.ShowDialog()

if ($dialogue -ne [System.Windows.Forms.DialogResult]::OK) {
    Write-Host 'Session annulee par l utilisateur. Aucune operation executee.' -ForegroundColor Yellow
    exit 2
}

# Conversion en SecureString EN MEMOIRE, puis effacement de la TextBox
$sec = New-Object System.Security.SecureString
foreach ($c in $boite.Text.ToCharArray()) { $sec.AppendChar($c) }
$boite.Clear()
$boite.Text = ''
$form.Dispose()

if ($sec.Length -lt 8) {
    Write-Host 'Phrase trop courte (8 caracteres minimum). Aucune operation executee.' -ForegroundColor Red
    exit 1
}
Write-Host 'Phrase reçue (masquee, en memoire uniquement).' -ForegroundColor Green

$echecGlobal = 0

# =====================================================================
# 2. VERIFICATION d abord : le .gpg 14:41 doit se dechiffrer avec cette
#     phrase. Si non, on arrete AVANT de chiffrer de nouveaux dumps.
# =====================================================================
if (-not $SansEtape4) {
    Write-Host ''
    Write-Host '[1/3] Verification de la phrase (dump 14:41 deja chiffre) ...' -ForegroundColor Cyan
    & (Join-Path $racine 'etape4-chiffrement.ps1') -Dossier $Dossier `
        -PhraseSecrete $sec -Noms @($NOM_1441)
    if ($LASTEXITCODE -ne 0) {
        Write-Host ''
        Write-Host 'ECHEC : la phrase ne correspond pas a celle du 05/12.' -ForegroundColor Red
        Write-Host 'RIEN n a ete chiffre ni modifie. Relancez la session.' -ForegroundColor Red
        $sec = $null
        exit 3
    }
    Write-Host 'Phrase validee.' -ForegroundColor Green
}

# =====================================================================
# 3. SAUVEGARDE DU JOUR (chiffree, verifiee)
# =====================================================================
if (-not $SansSauvegarde) {
    Write-Host ''
    Write-Host '[2/3] Sauvegarde du jour (pg_dump 18 + SHA-256 + AES256) ...' -ForegroundColor Cyan
    & (Join-Path $racine 'backup-db.ps1') -Dossier $Dossier -PhraseSecrete $sec
    if ($LASTEXITCODE -ne 0) {
        Write-Host ''
        Write-Host 'ECHEC de la sauvegarde (voir backup.log). L etape 4 se lance quand meme.' -ForegroundColor Red
        $echecGlobal = 1
    }
}

# =====================================================================
# 4. ETAPE 4 : chiffrement + verification des dumps 15:06 et 20:10
# =====================================================================
if (-not $SansEtape4) {
    Write-Host ''
    Write-Host '[3/3] ETAPE 4 : chiffrement AES256 des dumps 15:06 et 20:10 ...' -ForegroundColor Cyan
    & (Join-Path $racine 'etape4-chiffrement.ps1') -Dossier $Dossier `
        -PhraseSecrete $sec -Noms @($NOM_1506, $NOM_2010)
    if ($LASTEXITCODE -ne 0) { $echecGlobal = 1 }
}

# =====================================================================
# 5. Bilan
# =====================================================================
$sec = $null
Write-Host ''
Write-Host '=== FICHIERS DU DOSSIER (aucune suppression) ===' -ForegroundColor Cyan
Get-ChildItem $Dossier -File | Sort-Object Name |
    Select-Object Name, @{n = 'Octets'; e = { $_.Length } } | Format-Table -AutoSize

if ($echecGlobal -ne 0) {
    Write-Host 'SESSION TERMINEE AVEC ERREUR(S) - voir ci-dessus.' -ForegroundColor Red
    exit 1
}
Write-Host 'SESSION TERMINEE - sauvegarde et chiffrement verifies.' -ForegroundColor Green
exit 0
