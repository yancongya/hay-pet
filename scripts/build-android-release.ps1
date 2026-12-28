# Local-only signed Android candidate. This script has no publish/upload command.
[CmdletBinding()]
param(
    [string]$ApiBaseUrl = '',
    [string]$ManifestUrl = 'https://github.com/yancongya/hay-pet/releases/latest/download/android-direct-manifest.json',
    [string]$DownloadPageUrl = 'https://github.com/yancongya/hay-pet/releases/latest',
    [switch]$PlanOnly,
    [string]$Shorebird = 'F:\dev\shorebird-sdk\bin\shorebird.bat',
    [string]$SigningDirectory = 'F:\HeyPet-Signing',
    [string]$JavaHome = 'C:\Program Files\Android\Android Studio\jbr',
    [string]$AndroidSdk = "$env:LOCALAPPDATA\Android\sdk"
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$flutter = Join-Path $repo 'flutter'
$package = 'io.github.yancongya.heypet'
$appId = '2d74b198-4a87-4859-a701-2cc6b203b4c3'
$expectedCert = '87322b3f36c6a406616d6f2e2dfcc8f8ae0a21579068e9cbb3cc101a03eac844'
function Assert-ReleaseUrl([string]$value, [string]$label) {
    $url = $null
    if (![Uri]::TryCreate($value, [UriKind]::Absolute, [ref]$url) -or
        $url.Scheme -ne 'https' -or !$url.Host -or $url.IsLoopback -or
        $url.UserInfo -or $url.Query -or $url.Fragment -or
        $url.Host -match '(^|\.)(example\.(com|org|net)|your-domain\.com|invalid|localhost)$') {
        throw "$label must be a real HTTPS URL without embedded credentials, query or fragment."
    }
}
if ($ApiBaseUrl) { Assert-ReleaseUrl $ApiBaseUrl 'API base' }
Assert-ReleaseUrl $ManifestUrl 'Release manifest'
Assert-ReleaseUrl $DownloadPageUrl 'Download page'
if ($ApiBaseUrl -and ![Uri]::new($ApiBaseUrl).AbsolutePath.TrimEnd('/').EndsWith('/api/v1')) { throw 'API base must end in /api/v1.' }
$yaml = Get-Content -LiteralPath (Join-Path $flutter 'shorebird.yaml') -Raw
if ($yaml -notmatch "(?m)^app_id:\s*$appId\s*$" -or
    $yaml -notmatch '(?m)^patch_verification:\s*strict\s*$' -or
    $yaml -notmatch '(?m)^auto_update:\s*false\s*$') { throw 'Formal Shorebird app configuration mismatch.' }
$pubspec = Get-Content -LiteralPath (Join-Path $flutter 'pubspec.yaml') -Raw
$version = [regex]::Match($pubspec,'(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$')
if (!$version.Success) { throw 'pubspec must declare a stable version and build number.' }
$name=$version.Groups[1].Value; $number=$version.Groups[2].Value
if ([long]$number -lt 1 -or [long]$number -gt 2100000000) {throw 'Invalid Android build number.'}
$args = @('release','android','--no-upload','--flutter-version','3.44.4','--artifact','apk',
          '--build-name',$name,'--build-number',$number,
          '--dart-define=HAYPET_RELEASE_CHANNEL=android-direct',
          "--dart-define=HAYPET_ANDROID_RELEASE_MANIFEST_URL=$ManifestUrl",
          "--dart-define=HAYPET_ANDROID_RELEASE_PAGE_URL=$DownloadPageUrl",
          "--dart-define=HAYPET_ANDROID_RELEASE_CERT_SHA256=$expectedCert")
if ($ApiBaseUrl) { $args += "--dart-define=HAYPET_API_BASE_URL=$ApiBaseUrl" }
if ($PlanOnly) {
    [ordered]@{mode='local-only';upload=$false;appId=$appId;package=$package;version="$name+$number";arguments=$args} | ConvertTo-Json -Depth 5
    return
}
foreach ($file in @($Shorebird,(Join-Path $SigningDirectory 'heypet-android-release.p12'),(Join-Path $SigningDirectory 'release-password.dpapi'))) {
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw 'Required local Shorebird/signing material is unavailable.' }
}
$meta=Get-Content -LiteralPath (Join-Path $SigningDirectory 'signing-metadata.json') -Raw | ConvertFrom-Json
if ($meta.package -ne $package -or $meta.alias -ne 'heypet-android-release' -or $meta.certificateSha256 -ne $expectedCert) {throw 'Signing identity mismatch.'}
$tools=Get-ChildItem -LiteralPath (Join-Path $AndroidSdk 'build-tools') -Directory | Where-Object {
    (Test-Path (Join-Path $_.FullName 'aapt.exe')) -and (Test-Path (Join-Path $_.FullName 'apksigner.bat'))
} | Sort-Object Name -Descending | Select-Object -First 1
if (!$tools -or !(Test-Path -LiteralPath (Join-Path $JavaHome 'bin\java.exe'))) { throw 'Android verification tools or JDK unavailable.' }
$dest=Join-Path $repo ("output\release-candidates\android-$name-$number-"+(Get-Date -Format 'yyyyMMdd-HHmmss'))
if (Test-Path -LiteralPath $dest) { throw 'Candidate directory already exists.' }
New-Item -ItemType Directory -Path $dest | Out-Null
$env:JAVA_HOME=$JavaHome
$env:ANDROID_HOME=$AndroidSdk
$env:ANDROID_SDK_ROOT=$AndroidSdk
$secure=ConvertTo-SecureString (Get-Content -LiteralPath (Join-Path $SigningDirectory 'release-password.dpapi') -Raw).Trim()
$secretNames=@('HAYPET_ANDROID_KEYSTORE','HAYPET_ANDROID_KEY_ALIAS','HAYPET_ANDROID_STORE_PASSWORD','HAYPET_ANDROID_KEY_PASSWORD')
$old=@{}; foreach($n in $secretNames){$old[$n]=[Environment]::GetEnvironmentVariable($n,'Process')}
Push-Location $flutter
try {
    $env:HAYPET_ANDROID_KEYSTORE=(Resolve-Path (Join-Path $SigningDirectory 'heypet-android-release.p12')).Path
    $env:HAYPET_ANDROID_KEY_ALIAS=$meta.alias
    $env:HAYPET_ANDROID_STORE_PASSWORD=[Net.NetworkCredential]::new('', $secure).Password
    $env:HAYPET_ANDROID_KEY_PASSWORD=$env:HAYPET_ANDROID_STORE_PASSWORD
    & $Shorebird @args --export-dir (Join-Path $dest 'shorebird-local') 2>&1 | Tee-Object -FilePath (Join-Path $dest 'build.log')
    if ($LASTEXITCODE -ne 0) {throw 'Local Shorebird build failed; nothing uploaded.'}
} finally {
    Pop-Location
    foreach($n in $secretNames){[Environment]::SetEnvironmentVariable($n,$old[$n],'Process')}
    $secure.Dispose()
}
$built=Join-Path $flutter 'build\app\outputs\flutter-apk\app-release.apk'
$apk=Join-Path $dest "HeyPet-$name-$number.apk"
Copy-Item -LiteralPath $built -Destination $apk
$manifest = & python (Join-Path $PSScriptRoot 'plan-release.py') android-manifest --apk $apk --package-id $package --cert-sha256 $expectedCert --aapt (Join-Path $tools.FullName 'aapt.exe') --apksigner (Join-Path $tools.FullName 'apksigner.bat')
if ($LASTEXITCODE -ne 0) { throw 'Signed APK manifest verification failed.' }
$verified=($manifest -join "`n") | ConvertFrom-Json
if ($verified.version -ne $name -or $verified.build_number -ne [long]$number) {throw 'APK version differs from requested version.'}
[IO.File]::WriteAllText((Join-Path $dest 'android-direct-manifest.json'),($verified | ConvertTo-Json -Depth 5),[Text.UTF8Encoding]::new($false))
Write-Host "Verified local candidate: $dest (NOT published)"
