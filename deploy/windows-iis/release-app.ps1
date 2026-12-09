# Development PC: builds the NopQueue players app (Android, signed, for the production API) and publishes it
# as a pre-release of the GitHub repository (tag app-v<version>-b<build>, assets nopqueue.apk and
# app-info.json). The production server then takes it with `publish-app.ps1 -FromGitHub`.
#   .\release-app.ps1               build and release
#   .\release-app.ps1 -SkipBuild    release the APK already built
# Bump `version:` in clients/players/pubspec.yaml first: each build number is released once.
# Needs GitHub CLI signed in (gh auth status) and what app-build.ps1 lists.
param(
    [string]$Repo = (Resolve-Path "$PSScriptRoot\..\..").Path,
    [string]$ApiBaseUrl = "https://api.nopqueue.tech",
    [switch]$SkipBuild
)
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\app-build.ps1"

$apk = if ($SkipBuild) { Join-Path $Repo "clients\players\build\app\outputs\flutter-apk\app-release.apk" } else { Build-NopQueueApk $Repo $ApiBaseUrl }
if (-not (Test-Path $apk)) { throw "No APK at $apk" }
$info = Get-NopQueueApkInfo $Repo $apk $ApiBaseUrl
$tag = "app-v$($info.versionName)-b$($info.versionCode)"

& gh release view $tag --repo $NopQueueGitHubRepo *> $null
if ($LASTEXITCODE -eq 0) { throw "Release $tag already exists: bump version in clients/players/pubspec.yaml." }

$staging = Join-Path ([IO.Path]::GetTempPath()) "nopqueue-app-release"
New-Item -ItemType Directory -Force $staging | Out-Null
Copy-Item $apk (Join-Path $staging $NopQueueAppAsset) -Force
$info | ConvertTo-Json | Set-Content (Join-Path $staging $NopQueueAppInfoAsset) -Encoding UTF8

$sizeMb = [math]::Round($info.sizeBytes / 1MB, 1)
$notes = @"
NopQueue players app, beta $($info.versionName) (build $($info.versionCode)) for Android.

- API: $($info.apiBaseUrl)
- Size: $sizeMb MB
- SHA-256 of nopqueue.apk: $($info.sha256)
- Signing certificate SHA-256: $($info.certificate)

On the production server: ``C:\nopqueue\scripts\publish-app.ps1 -FromGitHub`` puts it on https://app.nopqueue.tech/download/.
"@
& gh release create $tag (Join-Path $staging $NopQueueAppAsset) (Join-Path $staging $NopQueueAppInfoAsset) `
    --repo $NopQueueGitHubRepo --prerelease --title "NopQueue app $($info.versionName) ($($info.versionCode))" --notes $notes
if ($LASTEXITCODE -ne 0) { throw "gh release create failed ($LASTEXITCODE)" }
Write-Host "Released $tag ($sizeMb MB)."
