# HTTPS for NopQueue: one Let's Encrypt certificate for api/club/admin.nopqueue.tech, installed on the three
# IIS sites (https binding on 443) with automatic renewal (scheduled task created by win-acme).
# Before running: the DNS records point to the office public IP and the router forwards 80 and 443 here.
# Running it accepts the Let's Encrypt terms of service for the given email address.
#   .\certificate.ps1 -Email tu@azienda.it
#Requires -RunAsAdministrator
param([Parameter(Mandatory)][string]$Email)
$ErrorActionPreference = "Stop"
$hosts = "api.nopqueue.tech", "app.nopqueue.tech", "admin.nopqueue.tech"

foreach ($h in $hosts) {
    $a = Resolve-DnsName $h -Type A -DnsOnly -Server 1.1.1.1 -ErrorAction SilentlyContinue | Where-Object Type -eq "A"
    if (-not $a) { throw "$h has no DNS record yet." }
    Write-Host "$h -> $($a.IPAddress -join ', ')"
}

# Self-hosting validation: win-acme answers the challenge on port 80 itself (http.sys), so it also works
# for the API site, where ASP.NET Core handles every path.
& "C:\nopqueue\tools\win-acme\wacs.exe" `
    --source iis --host ($hosts -join ",") `
    --validation selfhosting `
    --installation iis `
    --emailaddress $Email --accepttos
if ($LASTEXITCODE -ne 0) { throw "win-acme failed (exit code $LASTEXITCODE)" }
Write-Host "Done: https://api.nopqueue.tech/health/ready should answer Healthy."
