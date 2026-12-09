# Building and describing the NopQueue players app (Android). Dot-sourced by release-app.ps1 (development PC)
# and by publish-app.ps1 when it builds locally. Needs Flutter (C:\flutter), JDK 17 (C:\tools\jdk17), the
# Android SDK (C:\tools\android-sdk), clients/players/firebase.json and the release key
# (clients/players/android/key.properties).

$NopQueueGitHubRepo = "strazzen/nopqueue"
$NopQueueAppAsset = "nopqueue.apk"
$NopQueueAppInfoAsset = "app-info.json"

# Builds the signed release APK for $ApiBaseUrl and returns its path.
function Build-NopQueueApk([string]$Repo, [string]$ApiBaseUrl) {
    $app = Join-Path $Repo "clients\players"
    if (-not (Test-Path (Join-Path $app "android\key.properties"))) { throw "Release key missing: clients\players\android\key.properties" }
    if (-not (Test-Path (Join-Path $app "firebase.json"))) { throw "Firebase settings missing: clients\players\firebase.json" }
    $env:TEMP = "C:\tools\tmp"; $env:TMP = "C:\tools\tmp"   # Gradle fails with long temp paths
    Push-Location $app
    try {
        & C:\flutter\bin\flutter.bat build apk --release --dart-define-from-file=firebase.json "--dart-define=API_BASE_URL=$ApiBaseUrl" | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "flutter build failed ($LASTEXITCODE)" }
    }
    finally { Pop-Location }
    return Join-Path $app "build\app\outputs\flutter-apk\app-release.apk"
}

# Builds the signed App Bundle for Google Play and returns its path. Same key, Firebase settings and API as the APK.
function Build-NopQueueAab([string]$Repo, [string]$ApiBaseUrl) {
    $app = Join-Path $Repo "clients\players"
    if (-not (Test-Path (Join-Path $app "android\key.properties"))) { throw "Release key missing: clients\players\android\key.properties" }
    if (-not (Test-Path (Join-Path $app "firebase.json"))) { throw "Firebase settings missing: clients\players\firebase.json" }
    $env:TEMP = "C:\tools\tmp"; $env:TMP = "C:\tools\tmp"   # Gradle fails with long temp paths
    Push-Location $app
    try {
        & C:\flutter\bin\flutter.bat build appbundle --release --dart-define-from-file=firebase.json "--dart-define=API_BASE_URL=$ApiBaseUrl" | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "flutter build failed ($LASTEXITCODE)" }
    }
    finally { Pop-Location }
    return Join-Path $app "build\app\outputs\bundle\release\app-release.aab"
}

# Version (from pubspec.yaml), signing certificate and SHA-256 of a built APK: what the download page
# shows and what the server checks after downloading it from GitHub.
function Get-NopQueueApkInfo([string]$Repo, [string]$Apk, [string]$ApiBaseUrl) {
    $line = (Select-String -Path (Join-Path $Repo "clients\players\pubspec.yaml") -Pattern '^version:\s*(.+)$').Matches[0].Groups[1].Value.Trim()
    $name, $code = $line -split '\+'
    $buildTools = Get-ChildItem "C:\tools\android-sdk\build-tools" | Sort-Object Name | Select-Object -Last 1
    $env:JAVA_HOME = "C:\tools\jdk17"
    $cert = (& "$($buildTools.FullName)\apksigner.bat" verify --print-certs $Apk 2>$null | Select-String "certificate SHA-256 digest").Line -replace '^.*digest:\s*', ''
    if (-not $cert) { throw "The APK is not signed" }
    if ($cert -notmatch '^49ee3a0e') { Write-Warning "The APK is not signed with the NopQueue release key ($cert)." }
    return [ordered]@{
        versionName = $name
        versionCode = [int]$code
        apiBaseUrl  = $ApiBaseUrl
        certificate = $cert
        sha256      = (Get-FileHash $Apk -Algorithm SHA256).Hash.ToLowerInvariant()
        sizeBytes   = (Get-Item $Apk).Length
        builtAtUtc  = (Get-Date).ToUniversalTime().ToString("s") + "Z"
    }
}
