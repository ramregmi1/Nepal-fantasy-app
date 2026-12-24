#requires -Version 5.1
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Push-Location (Join-Path $PSScriptRoot '..')
try {
    $endpoint = (& docker context inspect --format '{{.Endpoints.docker.Host}}')
    if ($LASTEXITCODE -ne 0 -or "$endpoint" -notmatch '^(npipe:|unix:)') {
        throw 'Use the local Docker Desktop or local Unix socket context, not a remote Docker endpoint.'
    }
    if ($env:DOCKER_HOST -and $env:DOCKER_HOST -notmatch '^(npipe:|unix:)') {
        throw 'Remote DOCKER_HOST is not permitted.'
    }
    $proof = [Guid]::NewGuid().ToString('N')
    $key = "synthetic-seed-proof:$proof"
    # Connect directly to the Compose db container, using its local Unix socket.
    $insert = "INSERT INTO cache (key, value, expiration) VALUES ('$key', '$proof', EXTRACT(EPOCH FROM now())::int + 300)"
    & docker compose exec -T db psql -h /var/run/postgresql -U postgres -d fantasy -v ON_ERROR_STOP=1 -c $insert
    if ($LASTEXITCODE -ne 0) { throw 'Could not establish the local database proof.' }
    try {
        & docker compose exec -T app php artisan football:seed-synthetic --confirm "--proof=$proof"
        if ($LASTEXITCODE -ne 0) { throw 'Synthetic setup refused or failed. Read the message above.' }
    } finally {
        & docker compose exec -T db psql -h /var/run/postgresql -U postgres -d fantasy -v ON_ERROR_STOP=1 -c "DELETE FROM cache WHERE key='$key'"
        if ($LASTEXITCODE -ne 0) { Write-Warning 'Database proof cleanup failed; the challenge expires after five minutes.' }
    }
} finally {
    Pop-Location
}
