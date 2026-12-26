#requires -Version 5.1
[CmdletBinding()]
param([ValidateRange(1,65535)][int]$Port = 8002)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Net.Http
$handler = New-Object System.Net.Http.HttpClientHandler
$handler.AllowAutoRedirect = $false
$handler.UseProxy = $false
$client = New-Object System.Net.Http.HttpClient($handler)
$client.Timeout = [TimeSpan]::FromSeconds(8)
$client.DefaultRequestHeaders.Accept.ParseAdd('application/json')
$base = "http://127.0.0.1:$Port/api/v1"

try {
    $competitions = $client.GetAsync("$base/competitions").GetAwaiter().GetResult()
    try {
        $contentType = if ($competitions.Content.Headers.ContentType) { $competitions.Content.Headers.ContentType.MediaType } else { '' }
        if ([int]$competitions.StatusCode -ne 401 -or $contentType -ne 'application/json') {
            throw "Competitions returned $([int]$competitions.StatusCode) ($contentType); expected JSON 401 before sign-in."
        }
        Write-Host "Football API reachable on port $Port (protected JSON 401)." -ForegroundColor Green
    } finally { $competitions.Dispose() }

    # An empty JSON request must fail validation if this route exists. No
    # password, token, email or existing account is sent or created.
    $payload = New-Object System.Net.Http.StringContent -ArgumentList '{}',([System.Text.Encoding]::UTF8),'application/json'
    try {
        $login = $client.PostAsync("$base/auth/login", $payload).GetAwaiter().GetResult()
        try {
            $status = [int]$login.StatusCode
            $contentType = if ($login.Content.Headers.ContentType) { $login.Content.Headers.ContentType.MediaType } else { '' }
            if ($status -eq 404) { throw "Email sign-in route is missing on port $Port. Use the isolated auth backend on 8002; the older stack on 8000 does not provide email login." }
            if ($status -ne 422 -or $contentType -ne 'application/json') {
                throw "Email sign-in returned $status ($contentType); expected JSON 422 for an empty request. Check the auth backend and migrations."
            }
            Write-Host "Email sign-in route is ready on port $Port (validation JSON 422)." -ForegroundColor Green
            Write-Host "Build with --dart-define=API_BASE_URL=http://10.0.2.2:$Port/api/v1" -ForegroundColor Cyan
        } finally { $login.Dispose() }
    } finally { $payload.Dispose() }
} catch {
    Write-Error "Local API check failed: $($_.Exception.Message)"
    exit 1
} finally { $client.Dispose() }
