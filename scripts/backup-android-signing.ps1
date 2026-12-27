# Run on the original Windows user. No passphrase in arguments.
# -Automatic stores a random portable passphrase separately under user-scoped DPAPI.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$DestinationDirectory,
    [string]$SigningDirectory = 'F:\HeyPet-Signing',
    [string]$Keytool = 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe',
    [switch]$Automatic,
    [string]$RecoverySecretDirectory
)
$ErrorActionPreference = 'Stop'
$source = (Resolve-Path -LiteralPath $SigningDirectory).Path
$dest = (Resolve-Path -LiteralPath $DestinationDirectory).Path
$repo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
foreach ($forbidden in @($source, $repo)) {
    if ($dest.Equals($forbidden,[StringComparison]::OrdinalIgnoreCase) -or
        $dest.StartsWith(($forbidden.TrimEnd('\')+'\'),[StringComparison]::OrdinalIgnoreCase)) {
        throw 'Choose an existing independent backup directory outside the signing directory and repository.'
    }
}
if (!(Test-Path -LiteralPath $dest -PathType Container)) { throw 'Backup destination must be a directory.' }
$metadata = Get-Content -LiteralPath (Join-Path $source 'signing-metadata.json') -Raw | ConvertFrom-Json
if ($metadata.package -ne 'io.github.yancongya.heypet' -or $metadata.alias -ne 'heypet-android-release' -or $metadata.certificateSha256 -notmatch '^[0-9a-f]{64}$') { throw 'Signing identity does not match HeyPet.' }
$target = Join-Path $dest 'heypet-android-release-recovery.p12'
if (Test-Path -LiteralPath $target) { throw 'Backup already exists. Refusing to overwrite it.' }
$staging = Join-Path $dest ('.heypet-backup-'+[guid]::NewGuid().ToString('N')+'.p12')
$from = ConvertTo-SecureString (Get-Content -LiteralPath (Join-Path $source 'release-password.dpapi') -Raw).Trim()
$secretTarget = $null
$secretStaging = $null
$secretCommitted = $false
$backupCommitted = $false
function Assert-ProtectedDirectory([string]$path) {
    $item = Get-Item -LiteralPath $path
    if (!$item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Expected a real protected directory.' }
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $acl = Get-Acl -LiteralPath $path
    if (!$acl.AreAccessRulesProtected -or $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $sid) { throw 'Directory must be owned by the current Windows user, without inherited ACLs.' }
    foreach ($ace in $acl.Access) {
        if ($ace.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value -notin @($sid,'S-1-5-18') -or $ace.AccessControlType -ne 'Allow') { throw 'Unexpected directory ACL.' }
    }
}
if ($Automatic) {
    if ([string]::IsNullOrWhiteSpace($RecoverySecretDirectory)) { throw 'Provide an independent protected recovery-secret directory.' }
    $secretDir=(Resolve-Path -LiteralPath $RecoverySecretDirectory).Path
    foreach ($forbidden in @($source,$repo,$dest)) {
        if ($secretDir.Equals($forbidden,[StringComparison]::OrdinalIgnoreCase) -or
            $secretDir.StartsWith(($forbidden.TrimEnd('\')+'\'),[StringComparison]::OrdinalIgnoreCase) -or
            $dest.StartsWith(($secretDir.TrimEnd('\')+'\'),[StringComparison]::OrdinalIgnoreCase)) {
            throw 'Recovery secret must be kept outside the repository, source and backup directories.'
        }
    }
    Assert-ProtectedDirectory $dest
    Assert-ProtectedDirectory $secretDir
    $secretTarget=Join-Path $secretDir 'heypet-android-recovery-password.dpapi'
    if (Test-Path -LiteralPath $secretTarget) { throw 'Recovery secret already exists. Refusing to overwrite it.' }
    $secretStaging=Join-Path $secretDir ('.heypet-secret-'+[guid]::NewGuid().ToString('N')+'.dpapi')
    $random=[byte[]]::new(32)
    $rng=[Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($random); $to=ConvertTo-SecureString ([Convert]::ToBase64String($random)) -AsPlainText -Force }
    finally { [Array]::Clear($random,0,$random.Length); $rng.Dispose() }
    $again=$to
} else {
    if ($RecoverySecretDirectory) { throw 'RecoverySecretDirectory requires -Automatic.' }
    $to = Read-Host 'Enter a strong portable backup passphrase (keep it in your password manager)' -AsSecureString
    $again = Read-Host 'Repeat the backup passphrase' -AsSecureString
}
try {
    $env:HEYPET_LOCAL_SIGNING_PASS = [Net.NetworkCredential]::new('', $from).Password
    $env:HEYPET_PORTABLE_SIGNING_PASS = [Net.NetworkCredential]::new('', $to).Password
    if ($to.Length -lt 16 -or $env:HEYPET_PORTABLE_SIGNING_PASS -cne [Net.NetworkCredential]::new('', $again).Password) { throw 'Passphrases differ or are shorter than 16 characters.' }
    & $Keytool -importkeystore -noprompt -srckeystore (Join-Path $source 'heypet-android-release.p12') -srcstoretype PKCS12 -srcstorepass:env HEYPET_LOCAL_SIGNING_PASS -srcalias $metadata.alias -destkeystore $staging -deststoretype PKCS12 -deststorepass:env HEYPET_PORTABLE_SIGNING_PASS -destkeypass:env HEYPET_PORTABLE_SIGNING_PASS -destalias $metadata.alias
    if ($LASTEXITCODE -ne 0) { throw 'Backup creation failed.' }
    $readback = (& $Keytool '-J-Duser.language=en' '-J-Duser.country=US' -list -v -keystore $staging -storetype PKCS12 -storepass:env HEYPET_PORTABLE_SIGNING_PASS -alias $metadata.alias 2>&1 | Out-String)
    if ($LASTEXITCODE -ne 0 -or $readback -notmatch 'PrivateKeyEntry' -or ($readback -replace ':','').ToLowerInvariant() -notmatch $metadata.certificateSha256) { throw 'Backup restore identity check failed.' }
    if ($Automatic) {
        [IO.File]::WriteAllText($secretStaging,(ConvertFrom-SecureString $to),[Text.UTF8Encoding]::new($false))
        $recovered=ConvertTo-SecureString ([IO.File]::ReadAllText($secretStaging))
        try {
            if ([Net.NetworkCredential]::new('', $recovered).Password -cne $env:HEYPET_PORTABLE_SIGNING_PASS) { throw 'Recovery secret readback failed.' }
        } finally {$recovered.Dispose()}
        Move-Item -LiteralPath $secretStaging -Destination $secretTarget -ErrorAction Stop
        $secretCommitted=$true
    }
    Move-Item -LiteralPath $staging -Destination $target -ErrorAction Stop
    $backupCommitted=$true
    Write-Host ('Portable encrypted PKCS12 backup verified. Certificate SHA256: '+$metadata.certificateSha256)
    if ($Automatic) { Write-Host 'Recovery passphrase saved separately under current-user Windows DPAPI. Export it to your independent password manager before Windows reinstallation.' }
    Write-Host 'Keep the backup and passphrase separately. Do not upload or commit either.'
} finally {
    Remove-Item Env:HEYPET_LOCAL_SIGNING_PASS -ErrorAction SilentlyContinue
    Remove-Item Env:HEYPET_PORTABLE_SIGNING_PASS -ErrorAction SilentlyContinue
    $from = $null; $to = $null; $again = $null
    if (Test-Path -LiteralPath $staging -PathType Leaf) { Remove-Item -LiteralPath $staging -ErrorAction SilentlyContinue }
    if ($secretStaging -and (Test-Path -LiteralPath $secretStaging -PathType Leaf)) { Remove-Item -LiteralPath $secretStaging -ErrorAction SilentlyContinue }
    if ($secretCommitted -and !$backupCommitted -and (Test-Path -LiteralPath $secretTarget -PathType Leaf)) { Remove-Item -LiteralPath $secretTarget -ErrorAction SilentlyContinue }
}
