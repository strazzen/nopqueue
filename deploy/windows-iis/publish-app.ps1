# Publishes the NopQueue players app (Android) on the beta download page https://app.nopqueue.tech/download/
# (C:\nopqueue\downloads, an IIS virtual directory). The APK is always nopqueue.apk: a stable link to hand
# out; the page shows its version.
#   .\publish-app.ps1 -FromGitHub             production server: the latest app release on GitHub
#   .\publish-app.ps1 -FromGitHub -Tag <tag>  a given release (e.g. app-v0.9.1-b2)
#   .\publish-app.ps1                         build here and publish (needs what app-build.ps1 lists)
#   .\publish-app.ps1 -SkipBuild              publish the APK already built here
# Releases are made on the development PC with release-app.ps1. -FromGitHub needs GitHub CLI signed in
# with access to the repository (gh auth login, once).
#Requires -RunAsAdministrator
param(
    [string]$Repo = (Resolve-Path "$PSScriptRoot\..\..").Path,
    [string]$ApiBaseUrl = "https://api.nopqueue.tech",
    [switch]$FromGitHub,
    [string]$Tag,
    [switch]$SkipBuild
)
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\common.ps1"
. "$PSScriptRoot\app-build.ps1"

$download = Join-Path $NopQueueRoot "downloads"

if ($FromGitHub) {
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { throw "GitHub CLI missing: winget install GitHub.cli, then gh auth login" }
    if (-not $Tag) {
        $Tag = (& gh release list --repo $NopQueueGitHubRepo --limit 50 --json tagName,createdAt | ConvertFrom-Json |
            Where-Object { $_.tagName -like "app-v*" } | Sort-Object createdAt -Descending | Select-Object -First 1).tagName
        if (-not $Tag) { throw "No app release on GitHub (tags app-v*)." }
    }
    $staging = Join-Path $NopQueueRoot "staging\app"
    New-Item -ItemType Directory -Force $staging | Out-Null
    & gh release download $Tag --repo $NopQueueGitHubRepo --pattern $NopQueueAppAsset --pattern $NopQueueAppInfoAsset --dir $staging --clobber
    if ($LASTEXITCODE -ne 0) { throw "Download of release $Tag failed ($LASTEXITCODE)" }
    $apk = Join-Path $staging $NopQueueAppAsset
    $info = Get-Content (Join-Path $staging $NopQueueAppInfoAsset) -Raw | ConvertFrom-Json
    $hash = (Get-FileHash $apk -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($hash -ne $info.sha256) { throw "The downloaded APK does not match its release (SHA-256 $hash)." }
    Write-Host "Release $Tag downloaded and checked."
}
else {
    $apk = if ($SkipBuild) { Join-Path $Repo "clients\players\build\app\outputs\flutter-apk\app-release.apk" } else { Build-NopQueueApk $Repo $ApiBaseUrl }
    $info = [pscustomobject](Get-NopQueueApkInfo $Repo $apk $ApiBaseUrl)
}

New-Item -ItemType Directory -Force $download | Out-Null
Copy-Item $apk (Join-Path $download $NopQueueAppAsset) -Force
Copy-Item (Join-Path $Repo "brand\nopqueue_mark.png") (Join-Path $download "nopqueue-mark.png") -Force
Copy-Item "$PSScriptRoot\app-download.web.config" (Join-Path $download "web.config") -Force

$sizeMb = [math]::Round((Get-Item $apk).Length / 1MB, 1).ToString([Globalization.CultureInfo]::GetCultureInfo("it-IT"))
$page = Get-Content "$PSScriptRoot\app-download.html" -Raw -Encoding UTF8
$page = $page.Replace("{{VERSION}}", "$($info.versionName) ($($info.versionCode))").Replace("{{DATE}}", (Get-Date -Format "d MMMM yyyy")).
    Replace("{{SIZE}}", $sizeMb).Replace("{{APK}}", $NopQueueAppAsset).Replace("{{CERT}}", $info.certificate)
Set-Content (Join-Path $download "index.html") $page -Encoding UTF8

Write-Host "Published $($info.versionName) ($($info.versionCode)), $sizeMb MB, on https://app.nopqueue.tech/download/"
