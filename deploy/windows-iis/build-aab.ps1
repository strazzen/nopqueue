# Development PC: builds the NopQueue players app as an Android App Bundle for Google Play, signed with the
# release key (on Play it is the upload key), and checks the signature. The .aab is uploaded by hand in the
# Play Console: it goes neither on GitHub nor on the download page, which keep using the APK.
#   .\build-aab.ps1
# Bump `version:` in clients/players/pubspec.yaml first: Play accepts each version code once.
# Needs what app-build.ps1 lists.
param(
    [string]$Repo = (Resolve-Path "$PSScriptRoot\..\..").Path,
    [string]$ApiBaseUrl = "https://api.nopqueue.tech"
)
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\app-build.ps1"

$aab = Build-NopQueueAab $Repo $ApiBaseUrl
if (-not (Test-Path $aab)) { throw "No App Bundle at $aab" }

$cert = & "C:\tools\jdk17\bin\keytool.exe" -printcert -jarfile $aab 2>$null | Select-String "SHA256:"
if (-not $cert) { throw "The App Bundle is not signed" }
$digest = ($cert[0].Line -replace '^.*SHA256:\s*', '' -replace ':', '').ToLowerInvariant()
if ($digest -notmatch '^49ee3a0e') { Write-Warning "The App Bundle is not signed with the NopQueue release key ($digest)." }

$line = (Select-String -Path (Join-Path $Repo "clients\players\pubspec.yaml") -Pattern '^version:\s*(.+)$').Matches[0].Groups[1].Value.Trim()
$sizeMb = [math]::Round((Get-Item $aab).Length / 1MB, 1)
Write-Host "App Bundle $line ($sizeMb MB), certificate $digest"
Write-Host $aab
