# NopQueue production helpers, dot-sourced by the other scripts.
$NopQueueRoot = "C:\nopqueue"
$NopQueueEnvFile = Join-Path $NopQueueRoot "config\nopqueue.env"

# The settings of C:\nopqueue\config\nopqueue.env as an ordered hashtable (comments and empty values skipped).
function Get-NopQueueSettings {
    $settings = [ordered]@{}
    foreach ($line in Get-Content $NopQueueEnvFile -Encoding UTF8) {
        if ($line -match '^\s*#' -or $line -notmatch '=') { continue }
        $name, $value = $line -split '=', 2
        if ($value.Trim() -ne '') { $settings[$name.Trim()] = $value.Trim() }
    }
    return $settings
}

# Runs the DbMigrator with the production settings: apply migrations, then seed (root and players tenants).
function Invoke-NopQueueMigrator([string[]]$Arguments = @("apply", "--seed")) {
    $settings = Get-NopQueueSettings
    $saved = @{}
    foreach ($key in $settings.Keys) { $saved[$key] = [Environment]::GetEnvironmentVariable($key); [Environment]::SetEnvironmentVariable($key, $settings[$key]) }
    [Environment]::SetEnvironmentVariable("DOTNET_ENVIRONMENT", "Production")
    try {
        & dotnet (Join-Path $NopQueueRoot "migrator\NopQueue.DbMigrator.dll") @Arguments
        if ($LASTEXITCODE -ne 0) { throw "DbMigrator failed with exit code $LASTEXITCODE" }
    }
    finally {
        foreach ($key in $settings.Keys) { [Environment]::SetEnvironmentVariable($key, $saved[$key]) }
        [Environment]::SetEnvironmentVariable("DOTNET_ENVIRONMENT", $null)
    }
}
