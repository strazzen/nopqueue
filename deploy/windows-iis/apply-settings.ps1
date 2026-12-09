# Creates or updates the NopQueue sites in IIS and applies C:\nopqueue\config\nopqueue.env to the API.
# Safe to run again after changing nopqueue.env (it replaces the API environment variables and recycles).
#Requires -RunAsAdministrator
. "$PSScriptRoot\common.ps1"
Add-Type -Path "$env:windir\System32\inetsrv\Microsoft.Web.Administration.dll"

$ApiPool = "NopQueueApi"
$WebPool = "NopQueueWeb"
$Sites = @(
    @{ Name = "NopQueue-API";   Host = "api.nopqueue.tech";   Path = "$NopQueueRoot\api";       Pool = $ApiPool },
    @{ Name = "NopQueue-Club";  Host = "app.nopqueue.tech"; Path = "$NopQueueRoot\web\club";  Pool = $WebPool },
    @{ Name = "NopQueue-Admin"; Host = "admin.nopqueue.tech"; Path = "$NopQueueRoot\web\admin"; Pool = $WebPool }
)

$sm = New-Object Microsoft.Web.Administration.ServerManager

function Get-Pool([string]$name) {
    $pool = $sm.ApplicationPools[$name]
    if ($null -eq $pool) { $pool = $sm.ApplicationPools.Add($name) }
    $pool.ManagedRuntimeVersion = ""          # ASP.NET Core / static files: no .NET CLR in the pool
    $pool.ManagedPipelineMode = "Integrated"
    return $pool
}

$api = Get-Pool $ApiPool
$api.StartMode = "AlwaysRunning"              # Hangfire jobs (reminders, cancellations) keep running
$api.ProcessModel.IdleTimeout = [TimeSpan]::Zero
$api.ProcessModel.LoadUserProfile = $true     # persistent Data Protection keys (email links stay valid)
$api.ProcessModel["setProfileEnvironment"] = $true  # LOCALAPPDATA set: keys kept in the pool profile, DPAPI-encrypted
$api.Recycling.PeriodicRestart.Time = [TimeSpan]::Zero
$api.Recycling.PeriodicRestart.Schedule.Clear()
[void]$api.Recycling.PeriodicRestart.Schedule.Add([TimeSpan]::FromHours(4.5))  # quiet nightly recycle
[void](Get-Pool $WebPool)

foreach ($s in $Sites) {
    New-Item -ItemType Directory -Force $s.Path | Out-Null
    $site = $sm.Sites[$s.Name]
    if ($null -eq $site) {
        $site = $sm.Sites.Add($s.Name, "http", "*:80:$($s.Host)", $s.Path)
    }
    $site.Applications["/"].ApplicationPoolName = $s.Pool
    $site.Applications["/"].VirtualDirectories["/"].PhysicalPath = $s.Path
    $site.ServerAutoStart = $true
}
$sm.Sites["NopQueue-API"].Applications["/"]["preloadEnabled"] = $true

# Beta download page of the players app: https://app.nopqueue.tech/download/ (see publish-app.ps1).
$download = "$NopQueueRoot\downloads"
New-Item -ItemType Directory -Force $download | Out-Null
$clubRoot = $sm.Sites["NopQueue-Club"].Applications["/"]
$appDir = $clubRoot.VirtualDirectories["/download"]
if ($null -eq $appDir) { $appDir = $clubRoot.VirtualDirectories.Add("/download", $download) }
$appDir.PhysicalPath = $download

# The IIS welcome site answers any host name: stop it so only NopQueue is served.
$default = $sm.Sites["Default Web Site"]
if ($null -ne $default) { $default.ServerAutoStart = $false }

# API settings as environment variables of the site (kept in applicationHost.config, not in the deployed files).
$config = $sm.GetApplicationHostConfiguration()
$section = $config.GetSection("system.webServer/aspNetCore", "NopQueue-API")
$vars = $section.GetCollection("environmentVariables")
$vars.Clear()
$settings = Get-NopQueueSettings
foreach ($key in $settings.Keys) {
    $element = $vars.CreateElement("environmentVariable")
    $element["name"] = $key
    $element["value"] = $settings[$key]
    [void]$vars.Add($element)
}
$sm.CommitChanges()
if ($null -ne $default -and $default.State -eq "Started") { $default.Stop() | Out-Null }

# Folder permissions for the pool identities.
$apiId = "IIS AppPool\$ApiPool"
$webId = "IIS AppPool\$WebPool"
icacls "$NopQueueRoot\api" /grant "${apiId}:(OI)(CI)RX" | Out-Null
New-Item -ItemType Directory -Force "$NopQueueRoot\api\logs" | Out-Null
icacls "$NopQueueRoot\api\logs" /grant "${apiId}:(OI)(CI)M" | Out-Null
icacls "$NopQueueRoot\data" /grant "${apiId}:(OI)(CI)M" | Out-Null
icacls "$NopQueueRoot\config" /grant "${apiId}:(RX)" | Out-Null
icacls "$NopQueueRoot\config\nopqueue-firebase-adminsdk.json" /grant "${apiId}:(R)" | Out-Null
icacls "$NopQueueRoot\web" /grant "${webId}:(OI)(CI)RX" | Out-Null
icacls "$NopQueueRoot\downloads" /grant "${webId}:(OI)(CI)RX" | Out-Null

$pool = $sm.ApplicationPools[$ApiPool]
if ($pool.State -eq "Started") { $pool.Recycle() | Out-Null } else { $pool.Start() | Out-Null }
Write-Host "IIS: sites $(($Sites | % Name) -join ', ') ready; API settings applied ($($settings.Count) values)."
