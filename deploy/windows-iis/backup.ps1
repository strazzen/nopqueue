# Nightly backup of the NopQueue production database (pg_dump, custom format) and of the uploaded files.
# Keeps the last $Keep copies of each. Run by the scheduled task "NopQueue backup" as SYSTEM.
param([int]$Keep = 14)
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\common.ps1"

$backupDir = Join-Path $NopQueueRoot "backup"
$logFile = Join-Path $NopQueueRoot "logs\backup.log"
$stamp = Get-Date -Format "yyyyMMdd-HHmm"
function Log([string]$text) { Add-Content $logFile "$(Get-Date -Format 's') $text" }

try {
    # Credentials of the nopqueue_app role, taken from the connection string (never written to the log).
    $cs = (Get-NopQueueSettings)["DatabaseOptions__ConnectionString"]
    $parts = @{}
    foreach ($kv in $cs -split ';') { if ($kv -match '=') { $k, $v = $kv -split '=', 2; $parts[$k.Trim().ToLowerInvariant()] = $v.Trim() } }

    $pgDump = "C:\Program Files\PostgreSQL\17\bin\pg_dump.exe"
    $dumpFile = Join-Path $backupDir "nopqueue_prod-$stamp.dump"
    $env:PGPASSWORD = $parts["password"]
    try {
        & $pgDump -h $parts["server"] -p $parts["port"] -U $parts["user id"] -d $parts["database"] -F c -f $dumpFile
        if ($LASTEXITCODE -ne 0) { throw "pg_dump exit code $LASTEXITCODE" }
    }
    finally { Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue }

    # Uploaded photos and videos.
    $filesZip = Join-Path $backupDir "files-$stamp.zip"
    $files = Join-Path $NopQueueRoot "data\wwwroot"
    if (Get-ChildItem $files -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1) {
        Compress-Archive -Path "$files\*" -DestinationPath $filesZip -Force
    }

    # Players' documents (private folder, health data among them): only on this server, like the rest.
    $documentsZip = Join-Path $backupDir "documents-$stamp.zip"
    $documents = Join-Path $NopQueueRoot "data\documents"
    if (Get-ChildItem $documents -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1) {
        Compress-Archive -Path "$documents\*" -DestinationPath $documentsZip -Force
    }

    foreach ($pattern in "nopqueue_prod-*.dump", "files-*.zip", "documents-*.zip") {
        Get-ChildItem $backupDir -Filter $pattern | Sort-Object LastWriteTime -Descending | Select-Object -Skip $Keep | Remove-Item -Force
    }
    Log "OK $([math]::Round((Get-Item $dumpFile).Length / 1KB)) KB $dumpFile"
}
catch {
    Log "ERROR $($_.Exception.Message)"
    throw
}
