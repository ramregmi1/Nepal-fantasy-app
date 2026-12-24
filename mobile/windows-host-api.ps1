#requires -Version 5.1
function Assert-HostApiResponse {
    param([int]$Status, [string]$MediaType, [string]$Body)
    if ($Status -ne 401 -or $MediaType -ne 'application/json') {
        throw 'Unexpected response'
    }
    # Require the same JSON error object used by the protected API.
    if (!$Body -or !$Body.TrimStart().StartsWith('{')) { throw 'Unexpected JSON response' }
    $payload = ConvertFrom-Json -InputObject $Body -ErrorAction Stop
    if ($payload -isnot [PSCustomObject] -or
        !$payload.PSObject.Properties['message'] -or
        $payload.message -isnot [string] -or
        [string]::IsNullOrWhiteSpace($payload.message)) {
        throw 'Unexpected JSON response'
    }
}
