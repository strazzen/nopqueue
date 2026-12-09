# Builds NopQueue from the repository and publishes it on this server's IIS sites.
#   .\deploy.ps1                 API (with database migrations) and both web apps
#   .\deploy.ps1 -Only api       just the API
#   .\deploy.ps1 -Only web       just the web apps (dashboard and admin)
# Run as administrator. The API is offline for the few seconds of the copy (app_offline.htm).
#Requires -RunAsAdministrator
param(
    [string]$Repo = "C:\Users\vstrazzen\source\repos\NopQueue",
    [ValidateSet("all", "api", "web")][string]$Only = "all"
)
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\common.ps1"

function Assert-Exit([string]$what) { if ($LASTEXITCODE -ne 0) { throw "$what failed (exit code $LASTEXITCODE)" } }

function Copy-Tree([string]$from, [string]$to, [string[]]$keep = @()) {
    $args = @($from, $to, "/MIR", "/NFL", "/NDL", "/NJH", "/NJS", "/NP")
    if ($keep.Count -gt 0) { $args += "/XD"; $args += $keep }
    $args += @("/XF", "app_offline.htm")
    & robocopy @args | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Copy to $to failed (robocopy $LASTEXITCODE)" }
}

if ($Only -in "all", "api") {
    Write-Host "== API: publish"
    dotnet publish "$Repo\src\Host\NopQueue.Api" -c Release -o "$NopQueueRoot\staging\api" -v q; Assert-Exit "API publish"
    dotnet publish "$Repo\src\Host\NopQueue.DbMigrator" -c Release -o "$NopQueueRoot\staging\migrator" -v q; Assert-Exit "Migrator publish"
    # Development settings never go to production.
    Remove-Item "$NopQueueRoot\staging\api\appsettings.Development.json", "$NopQueueRoot\staging\migrator\appsettings.Development.json" -ErrorAction SilentlyContinue

    Write-Host "== API: offline, copy, migrate"
    $offline = "$NopQueueRoot\api\app_offline.htm"
    Set-Content $offline "<html><body style='font-family:sans-serif'><h2>NopQueue is being updated</h2><p>Back in a minute.</p></body></html>"
    Start-Sleep -Seconds 3
    try {
        Copy-Tree "$NopQueueRoot\staging\api" "$NopQueueRoot\api" @("logs")
        Copy-Tree "$NopQueueRoot\staging\migrator" "$NopQueueRoot\migrator"
        Invoke-NopQueueMigrator
    }
    finally {
        Remove-Item $offline -ErrorAction SilentlyContinue
    }
}

if ($Only -in "all", "web") {
    $apps = @(
        @{ Name = "dashboard"; Target = "$NopQueueRoot\web\club";
           Config = [ordered]@{ apiBase = "https://api.nopqueue.tech"; defaultTenant = ""; demoMode = $false; inactivityIdleMs = 1200000; inactivityWarningMs = 60000 } },
        @{ Name = "admin"; Target = "$NopQueueRoot\web\admin";
           Config = [ordered]@{ apiBase = "https://api.nopqueue.tech"; defaultTenant = "root"; dashboardUrl = "https://app.nopqueue.tech"; inactivityIdleMs = 600000; inactivityWarningMs = 60000 } }
    )
    foreach ($app in $apps) {
        Write-Host "== Web: $($app.Name)"
        Push-Location "$Repo\clients\$($app.Name)"
        try {
            # Install exactly what package-lock.json says (new libraries included) before building.
            npm ci --no-audit --no-fund; Assert-Exit "$($app.Name) npm ci"
            npm run build --silent; Assert-Exit "$($app.Name) build"
        } finally { Pop-Location }
        Copy-Tree "$Repo\clients\$($app.Name)\dist" $app.Target
        # Runtime configuration (the apps read /config.json at startup) and the IIS rules of a single-page app.
        $app.Config | ConvertTo-Json | Set-Content "$($app.Target)\config.json" -Encoding UTF8
        Copy-Item "$PSScriptRoot\spa.web.config" "$($app.Target)\web.config" -Force
    }
}

Write-Host "Deploy finished."
