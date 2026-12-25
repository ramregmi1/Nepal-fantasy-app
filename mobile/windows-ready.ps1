#requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Setup','Check','Build','Run')]
    [string]$Mode = 'Check',
    [ValidatePattern('^emulator-[0-9]+$')]
    [string]$EmulatorId,
    [switch]$ReversePort,
    [string]$SdkRoot = $env:ANDROID_HOME
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$api = 'http://10.0.2.2:8000/api/v1'

function Invoke-FlutterStep {
    param([string[]]$Arguments)
    & flutter @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Flutter $($Arguments[0]) failed. See output above." }
}

. (Join-Path $PSScriptRoot 'windows-host-api.ps1')

function Test-HostApi {
    Add-Type -AssemblyName System.Net.Http
    $handler = New-Object System.Net.Http.HttpClientHandler
    $handler.AllowAutoRedirect = $false
    $handler.UseProxy = $false
    $client = New-Object System.Net.Http.HttpClient($handler)
    try {
        $client.Timeout = [TimeSpan]::FromSeconds(5)
        $client.DefaultRequestHeaders.Accept.ParseAdd('application/json')
        $response = $client.GetAsync('http://127.0.0.1:8000/api/v1/competitions').GetAwaiter().GetResult()
        try {
            $mediaType = if ($response.Content.Headers.ContentType) { $response.Content.Headers.ContentType.MediaType } else { '' }
            $body = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
            Assert-HostApiResponse -Status ([int]$response.StatusCode) -MediaType $mediaType -Body $body
        } finally {
            $response.Dispose()
        }
    } catch {
        throw 'Expected JSON 401 from the protected competitions route on 127.0.0.1:8000. Check the local Laravel backend.'
    } finally {
        $client.Dispose()
    }
}

$oldHome = $env:ANDROID_HOME
$oldRoot = $env:ANDROID_SDK_ROOT
Push-Location $PSScriptRoot
try {
    if (!(Get-Command flutter -ErrorAction SilentlyContinue)) { throw 'Add Flutter 3.29.3 bin to PATH and reopen PowerShell.' }
    $version = & flutter --version --machine
    if ($LASTEXITCODE -ne 0 -or ($version -join "`n" | ConvertFrom-Json).frameworkVersion -ne '3.29.3') {
        throw 'Use Flutter 3.29.3 on PATH.'
    }
    if (!$SdkRoot) { $SdkRoot = $env:ANDROID_SDK_ROOT }
    if (!$SdkRoot) { $SdkRoot = Join-Path $env:LOCALAPPDATA 'Android/Sdk' }
    $env:ANDROID_HOME = $SdkRoot
    $env:ANDROID_SDK_ROOT = $SdkRoot
    foreach ($part in @('platform-tools/adb.exe','platforms/android-35/android.jar',
        'build-tools/35.0.0/aapt2.exe','cmdline-tools/latest/bin/sdkmanager.bat',
        'ndk/27.0.12077973/source.properties','emulator/emulator.exe')) {
        if (!(Test-Path -LiteralPath (Join-Path $SdkRoot $part))) {
            throw "Missing $part. Check SDK Manager or pass -SdkRoot."
        }
    }
    if (!(Select-String -Quiet -LiteralPath android/app/build.gradle.kts -SimpleMatch 'applicationId = "com.nepalfantasy.nepal_fantasy"')) {
        throw 'Check the approved Android application ID.'
    }
    Write-Host 'Flutter version, SDK files and application ID checked.'
    if ($Mode -eq 'Setup') {
        Invoke-FlutterStep @('doctor','-v')
        Invoke-FlutterStep @('pub','get','--enforce-lockfile')
        Invoke-FlutterStep @('analyze','--no-pub','--no-fatal-infos')
        Invoke-FlutterStep @('test','--no-pub')
        & (Join-Path $PSScriptRoot 'test/windows-host-api-test.ps1')
        Write-Host 'Local checks complete. Review the Android toolchain section of doctor before building.'
        return
    }
    $id = ([string]$env:GOOGLE_SERVER_CLIENT_ID).Trim()
    if ($id -cnotmatch '^[0-9]+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$') {
        throw 'Set GOOGLE_SERVER_CLIENT_ID to the Mobile Server Web client ID in this terminal.'
    }
    if ($ReversePort) {
        if ($Mode -eq 'Build') { throw 'Use -ReversePort with Run or Check on a connected emulator.' }
        $api = 'http://127.0.0.1:8000/api/v1'
    }
    $defines = @("--dart-define=API_BASE_URL=$api","--dart-define=GOOGLE_SERVER_CLIENT_ID=$id")
    if ($Mode -eq 'Build') {
        Invoke-FlutterStep (@('build','apk','--debug','--no-pub') + $defines)
        return
    }
    $adb = Join-Path $SdkRoot 'platform-tools/adb.exe'
    $devices = & $adb devices
    if ($LASTEXITCODE -ne 0) { throw 'Cannot list Android devices.' }
    $online = @($devices | ForEach-Object {
        if ($_ -match '^(emulator-[0-9]+)\s+device\s*$') { $Matches[1] }
    })
    if (!$EmulatorId -and $online.Count -eq 1) { $EmulatorId = $online[0] }
    if (!$EmulatorId -or $EmulatorId -notin $online) {
        throw 'Start a Google Play AVD. For multiple emulators pass -EmulatorId emulator-5554 using the ID from flutter devices.'
    }
    $boot = & $adb -s $EmulatorId shell getprop sys.boot_completed
    if ($LASTEXITCODE -ne 0 -or "$boot".Trim() -ne '1') { throw 'Wait for Android to finish starting.' }
    $play = & $adb -s $EmulatorId shell pm path com.google.android.gms
    if ($LASTEXITCODE -ne 0 -or "$play" -notmatch 'package:') { throw 'Use an AVD with Google Play services.' }
    Test-HostApi
    if ($ReversePort) {
        Enable-EmulatorReverse -adb $adb -EmulatorId $EmulatorId
    }
    Write-Host "Emulator online. Host returned JSON 401 as expected. App target $api. Live OAuth is unverified."
    if ($Mode -eq 'Run') {
        Invoke-FlutterStep (@('run','--debug','--no-pub','-d',$EmulatorId) + $defines)
    }
} finally {
    $env:ANDROID_HOME = $oldHome
    $env:ANDROID_SDK_ROOT = $oldRoot
    Pop-Location
}
