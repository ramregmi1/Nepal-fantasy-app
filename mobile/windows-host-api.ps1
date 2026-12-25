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

function Enable-EmulatorReverse {
    param([string]$adb, [string]$EmulatorId)
    $routes = & $adb -s $EmulatorId reverse --list
    if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect adb reverse routes.' }
    if ($routes -match '\s+tcp:8000\s+(?!tcp:8000\s*$)\S+') {
        throw 'Emulator port 8000 is already mapped to a different target.'
    }
    if (!($routes -match '\s+tcp:8000\s+tcp:8000\s*$')) {
        & $adb -s $EmulatorId reverse --no-rebind tcp:8000 tcp:8000
        if ($LASTEXITCODE -ne 0) { throw 'Could not map emulator port 8000. Check adb reverse --list for conflicts.' }
    }
}
