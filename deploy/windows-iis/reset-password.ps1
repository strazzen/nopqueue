# Production server: sets a new password for a staff or administrator account straight in the database, for when
# nobody can sign in any more (e.g. admin@root.com, whose password in nopqueue.env is only the one used at first seed).
# Also unlocks the account (failed attempts, lockout) and signs out its sessions. The new password is asked for,
# never written on the command line or in a log.
#   .\reset-password.ps1                                  admin@root.com in the root tenant
#   .\reset-password.ps1 -Email admin@club.it -Tenant padelcassino
#Requires -RunAsAdministrator
param(
    [string]$Email = "admin@root.com",
    [string]$Tenant = "root",
    # Only for trying the script elsewhere: otherwise the connection string comes from nopqueue.env.
    [string]$ConnectionString
)
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\common.ps1"

# Same hash ASP.NET Core Identity writes (format V3: PBKDF2 HMAC-SHA512, 100000 iterations, 16-byte salt, 32-byte key).
function New-IdentityPasswordHash([string]$Password) {
    $iterations = 100000
    $salt = New-Object byte[] 16
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($salt)
    $kdf = New-Object Security.Cryptography.Rfc2898DeriveBytes(
        [Text.Encoding]::UTF8.GetBytes($Password), $salt, $iterations, [Security.Cryptography.HashAlgorithmName]::SHA512)
    $key = $kdf.GetBytes(32)
    $kdf.Dispose()
    $header = [byte[]](0x01, 0, 0, 0, 2) + [byte[]](0, 1, 0x86, 0xA0) + [byte[]](0, 0, 0, 16)   # V3, SHA512, 100000, salt length
    return [Convert]::ToBase64String($header + $salt + $key)
}

function Read-Plain([string]$Prompt) {
    $secure = Read-Host $Prompt -AsSecureString
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

$password = Read-Plain "New password for $Email ($Tenant)"
if ((Read-Plain "Repeat it") -cne $password) { throw "The two passwords differ." }
if ($password.Length -lt 8 -or $password -cnotmatch '[A-Z]' -or $password -cnotmatch '[a-z]' -or $password -notmatch '\d' -or $password -notmatch '[^A-Za-z0-9]') {
    throw "Use at least 8 characters with upper and lower case letters, a digit and a symbol."
}

if (-not $ConnectionString) { $ConnectionString = (Get-NopQueueSettings)["DatabaseOptions__ConnectionString"] }
$parts = @{}
foreach ($kv in $ConnectionString -split ';') { if ($kv -match '=') { $k, $v = $kv -split '=', 2; $parts[$k.Trim().ToLowerInvariant()] = $v.Trim() } }

$hash = New-IdentityPasswordHash $password
$stamp = [Guid]::NewGuid().ToString("N").ToUpperInvariant()
$quotedEmail = $Email.ToUpperInvariant().Replace("'", "''")
$quotedTenant = $Tenant.Replace("'", "''")
# Passed through stdin: Windows PowerShell 5.1 drops the double quotes of arguments to external programs.
$sql = @"
UPDATE identity."Users" SET "PasswordHash" = '$hash', "SecurityStamp" = '$stamp', "AccessFailedCount" = 0, "LockoutEnd" = NULL,
       "LastPasswordChangeDate" = now() at time zone 'utc', "RefreshToken" = NULL
WHERE "NormalizedEmail" = '$quotedEmail' AND "TenantId" = '$quotedTenant';
"@

$psql = "C:\Program Files\PostgreSQL\17\bin\psql.exe"
$env:PGPASSWORD = $parts["password"]
try {
    $result = $sql | & $psql -h $parts["server"] -p $parts["port"] -U $parts["user id"] -d $parts["database"] -At -v ON_ERROR_STOP=1
    if ($LASTEXITCODE -ne 0) { throw "psql failed ($LASTEXITCODE)" }
}
finally { Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue }

if ("$result" -notmatch 'UPDATE 1') { throw "No account $Email in tenant $Tenant ($result)." }
Write-Host "Password of $Email ($Tenant) changed; the account is unlocked and its sessions are signed out."
