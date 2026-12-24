#requires -Version 5.1
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot '../windows-host-api.ps1')
Assert-HostApiResponse -Status 401 -MediaType 'application/json' -Body '{"message":"Unauthenticated."}'
foreach ($case in @(
    @{ Status = 401; MediaType = 'application/json'; Body = '' },
    @{ Status = 401; MediaType = 'application/json'; Body = '{broken' },
    @{ Status = 401; MediaType = 'application/json'; Body = '{}' },
    @{ Status = 401; MediaType = 'application/json'; Body = '{"message":42}' },
    @{ Status = 401; MediaType = 'application/json'; Body = '{"message":""}' },
    @{ Status = 401; MediaType = 'application/json'; Body = 'null' },
    @{ Status = 401; MediaType = 'application/json'; Body = '[{"message":"Unauthenticated."}]' },
    @{ Status = 401; MediaType = 'text/html'; Body = '{"message":"Unauthenticated."}' },
    @{ Status = 404; MediaType = 'application/json'; Body = '{"message":"Not found."}' }
)) {
    $rejected = $false
    try { Assert-HostApiResponse @case } catch { $rejected = $true }
    if (!$rejected) { throw 'Invalid host response accepted.' }
}
Write-Host 'Host API validation: 10 cases passed.'
