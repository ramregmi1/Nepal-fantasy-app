#requires -Version 5.1
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$SourceEnv,
      [Parameter(Mandatory=$true)][switch]$ConfirmSynthetic)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (!$ConfirmSynthetic) { throw 'Explicit synthetic setup confirmation is required.' }
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$target = Join-Path $env:USERPROFILE 'NepalFantasyAuthBackend'
$pin = '3746ff6eb088e3837ee645d8492f87c599af5695'
$project = 'nf-auth-acceptance'
if (Test-Path -LiteralPath $target) { throw 'Backend acceptance folder exists; refusing to overwrite.' }
function Read-PublicIds {
    param([string[]]$Lines,[string]$Name,[switch]$Optional,[switch]$Multiple)
    $rows = @($Lines | Where-Object { $_ -match ('^'+[regex]::Escape($Name)+'=') })
    if ($rows.Count -gt 1) { throw "Duplicate $Name." }
    $value = if ($rows.Count -eq 1) { $rows[0].Substring($Name.Length+1).Trim().Trim('"').Trim("'") } else { '' }
    if (!$value -and $Optional) { return '' }
    $ids = if ($Multiple) { @($value.Split(',') | ForEach-Object { $_.Trim() }) } else { @($value) }
    foreach ($id in $ids) {
        if ($id -cnotmatch '^[0-9]+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$') { throw "Invalid $Name." }
    }
    return ($ids -join ',')
}
$source = @(Get-Content -LiteralPath $SourceEnv)
$audience = Read-PublicIds $source 'GOOGLE_MOBILE_SERVER_CLIENT_ID'
$parties = Read-PublicIds $source 'GOOGLE_MOBILE_AUTHORIZED_PARTIES' -Optional -Multiple
$source = $null
$endpoint = & docker context inspect --format '{{.Endpoints.docker.Host}}'
if ($LASTEXITCODE -ne 0 -or "$endpoint" -notmatch '^(npipe:|unix:)' -or
    ($env:DOCKER_HOST -and $env:DOCKER_HOST -notmatch '^(npipe:|unix:)')) { throw 'Local Docker only.' }
function Assert-NewDockerResources {
    param([string]$Project)
    # Use direct native arguments: Windows PowerShell 5.1 can treat a
    # single conditionally assigned flag as a scalar when splatted.
    $label = "label=com.docker.compose.project=$project"
    $existing = @(& docker container ls --all --quiet --filter $label)
    if ($LASTEXITCODE -ne 0 -or $existing.Count -gt 0) { throw 'Existing or inaccessible acceptance container resources.' }
    $existing = @(& docker network ls --quiet --filter $label)
    if ($LASTEXITCODE -ne 0 -or $existing.Count -gt 0) { throw 'Existing or inaccessible acceptance network resources.' }
    $existing = @(& docker volume ls --quiet --filter $label)
    if ($LASTEXITCODE -ne 0 -or $existing.Count -gt 0) { throw 'Existing or inaccessible acceptance volume resources.' }
    $existing = @(& docker volume ls -q --filter 'name=^nf-auth-acceptance_pg$')
    if ($LASTEXITCODE -ne 0 -or $existing.Count -gt 0) { throw 'Acceptance volume exists.' }
}
Assert-NewDockerResources $project
if (Get-NetTCPConnection -LocalPort 8002 -State Listen -ErrorAction SilentlyContinue) { throw 'Port 8002 in use.' }
Push-Location $root
try {
    & git cat-file -e "$pin^{commit}"
    if ($LASTEXITCODE -ne 0) { throw 'Pinned backend not fetched.' }
    & git worktree add --detach $target $pin
    if ($LASTEXITCODE -ne 0) { throw 'Worktree creation failed.' }
    foreach ($file in @('app/Http/Controllers/MobileEmailAuthController.php','app/Notifications/MobileEmailCode.php','database/migrations/2027_01_20_000001_mobile_email_challenges.php','routes/mobile-email.php')) {
        $dest = Join-Path $target "backend/$file"
        if (Test-Path -LiteralPath $dest) { throw "Unexpected existing $file." }
        New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
        Copy-Item -LiteralPath (Join-Path $root "backend/$file") -Destination $dest
    }
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $nl = [Environment]::NewLine
    [IO.File]::AppendAllText((Join-Path $target 'backend/routes/api.php'),($nl+"require __DIR__.'/mobile-email.php';"+$nl),$utf8)
    Copy-Item -LiteralPath (Join-Path $root 'scripts/compose.auth-acceptance.yaml') -Destination (Join-Path $target 'compose.auth-acceptance.yaml')
    $envFile = Join-Path $target 'backend/.env'
    if (Test-Path -LiteralPath $envFile) { throw 'Unexpected existing .env.' }
    $lines = @(Get-Content -LiteralPath (Join-Path $target 'backend/.env.example') | Where-Object {
        $_ -notmatch '^(APP_URL|GOOGLE_MOBILE_SERVER_CLIENT_ID|GOOGLE_MOBILE_AUTHORIZED_PARTIES|NF_LOCAL_SQUAD_SEASON_ID|MAIL_FROM_ADDRESS)='
    })
    $lines += @('APP_URL=http://localhost:8002',"GOOGLE_MOBILE_SERVER_CLIENT_ID=$audience","GOOGLE_MOBILE_AUTHORIZED_PARTIES=$parties",'MAIL_FROM_ADDRESS=nepal-fantasy@example.invalid','NF_LOCAL_SQUAD_SEASON_ID=')
    [IO.File]::WriteAllLines($envFile,[string[]]$lines,$utf8)
} finally { Pop-Location }
Write-Host 'Isolated backend checkout prepared. Follow docs/AUTH-LOCAL-ACCEPTANCE.md to start services. No database or emulator was changed.'
