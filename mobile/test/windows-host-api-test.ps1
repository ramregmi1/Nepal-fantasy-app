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

# Parse the local-only Compose wrapper without running Docker or writing data.
$tokens = $null
$parseErrors = $null
$null = [System.Management.Automation.Language.Parser]::ParseFile(
    (Join-Path $PSScriptRoot '../../scripts/seed-synthetic-local.ps1'),
    [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count -ne 0) { throw 'Synthetic seed wrapper has PowerShell syntax errors.' }
Write-Host 'Synthetic seed wrapper syntax checked.'

# Exercise adb argument handling without changing any attached device.
function Invoke-FakeAdb {
    $global:LASTEXITCODE = 0
    if (($args -join ' ') -eq '-s emulator-5556 reverse --list') {
        return $script:route
    }
    if (($args -join ' ') -ne '-s emulator-5556 reverse --no-rebind tcp:8000 tcp:8000') {
        throw 'Unexpected adb invocation'
    }
    $script:attempts++
    if ($script:route) { $global:LASTEXITCODE = 1 }
}
$script:attempts = 0
$script:route = 'emulator-5556 tcp:8000 tcp:8000'
Enable-EmulatorReverse Invoke-FakeAdb emulator-5556
if ($script:attempts -ne 0) { throw 'Existing mapping should be reused' }
$script:route = ''
Enable-EmulatorReverse Invoke-FakeAdb emulator-5556
if ($script:attempts -ne 1) { throw 'Expected one reverse command' }
$script:route = 'emulator-5556 tcp:8000 tcp:8080'
$rejected = $false
try { Enable-EmulatorReverse Invoke-FakeAdb emulator-5556 } catch {
    if ($_.Exception.Message -ne 'Emulator port 8000 is already mapped to a different target.') { throw }
    $rejected = $true
}
if ($script:attempts -ne 1) { throw 'Unexpected forwarding attempt on conflict' }
if (!$rejected) { throw 'Conflicting route accepted' }
$global:LASTEXITCODE = 0
Write-Host 'Mock emulator forwarding checks passed.'
