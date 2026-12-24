<?php

use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;

beforeEach(function () {
    config([
        'app.env' => 'testing',
        'app.url' => 'http://localhost:8000',
        'app.debug' => false,
        'app.key' => 'base64:'.base64_encode(str_repeat('a', 32)),
        'services.google.client_id' => 'synthetic-staff.apps.googleusercontent.com',
        'services.google.client_secret' => 'synthetic-test-secret-do-not-print',
        'services.google.redirect' => 'http://localhost:8000/auth/google/callback',
        'services.google.mobile_audience' => 'synthetic-mobile.apps.googleusercontent.com',
        'services.google.mobile_authorized_parties' => 'synthetic-android.apps.googleusercontent.com',
    ]);
});

it('checks both local configurations without printing credential values or staff addresses', function () {
    DB::table('staff_access')->insert(['email' => 'synthetic-admin@example.invalid', 'role' => 'admin']);

    expect(Artisan::call('oauth:check'))->toBe(0);
    $output = Artisan::output();
    expect($output)
        ->toContain('Staff redirect: http://localhost:8000/auth/google/callback')
        ->toContain('Live Google sign-in is not verified.')
        ->not->toContain('synthetic-test-secret-do-not-print')
        ->not->toContain('synthetic-staff.apps.googleusercontent.com')
        ->not->toContain('synthetic-mobile.apps.googleusercontent.com')
        ->not->toContain('synthetic-android.apps.googleusercontent.com')
        ->not->toContain('synthetic-admin@example.invalid');
    $this->assertDatabaseCount('staff_access', 1);
    $this->assertDatabaseCount('users', 0);
});

it('reports missing configuration without making a grant', function () {
    config([
        'services.google.client_id' => null,
        'services.google.client_secret' => null,
        'services.google.mobile_audience' => null,
    ]);

    $this->artisan('oauth:check')
        ->expectsOutput('GOOGLE_CLIENT_ID is missing or not a Google OAuth client ID.')
        ->expectsOutput('GOOGLE_CLIENT_SECRET is missing.')
        ->expectsOutput('No admin grant exists; use staff:grant with an approved test account.')
        ->expectsOutput('GOOGLE_MOBILE_SERVER_CLIENT_ID is missing or not a Google OAuth client ID.')
        ->assertFailed();
    $this->assertDatabaseCount('staff_access', 0);
});

it('can independently check mobile OAuth and rejects invalid authorized parties', function () {
    config(['services.google.client_id' => null, 'services.google.client_secret' => null]);

    $this->artisan('oauth:check', ['--target' => 'mobile'])->assertSuccessful();

    config(['services.google.mobile_authorized_parties' => 'synthetic-android.apps.googleusercontent.com, invalid']);
    $this->artisan('oauth:check', ['--target' => 'mobile'])
        ->expectsOutput('GOOGLE_MOBILE_AUTHORIZED_PARTIES contains an invalid Google OAuth client ID.')
        ->assertFailed();
});

it('rejects unsafe local URLs and mismatched redirects', function () {
    config(['app.url' => 'http://192.0.2.1:8000']);
    $this->artisan('oauth:check', ['--target' => 'mobile'])
        ->expectsOutput('APP_URL must be a root HTTPS URL or a local loopback HTTP URL.')
        ->assertFailed();

    DB::table('staff_access')->insert(['email' => 'synthetic-admin@example.invalid', 'role' => 'admin']);
    config([
        'app.url' => 'http://localhost:8000',
        'services.google.redirect' => 'http://localhost:8001/auth/google/callback',
    ]);
    $this->artisan('oauth:check', ['--target' => 'staff'])
        ->expectsOutput('Staff redirect does not match APP_URL and /auth/google/callback; refresh configuration.')
        ->assertFailed();
});

it('requires safe configuration for staging and does not claim live verification', function () {
    DB::table('staff_access')->insert(['email' => 'synthetic-admin@example.invalid', 'role' => 'admin']);
    config([
        'app.env' => 'staging',
        'app.url' => 'https://fantasy.example.invalid',
        'app.debug' => true,
        'session.secure' => false,
        'services.google.redirect' => 'https://fantasy.example.invalid/auth/google/callback',
    ]);
    $this->artisan('oauth:check', ['--staging' => true])
        ->expectsOutput('Staging requires a non-loopback URL, non-local APP_ENV, and APP_DEBUG=false.')
        ->expectsOutput('Staging staff sessions require SESSION_SECURE_COOKIE=true.')
        ->assertFailed();

    config(['app.debug' => false, 'session.secure' => true]);
    $this->artisan('oauth:check', ['--staging' => true])
        ->expectsOutput('OAuth configuration check passed. Live Google sign-in is not verified.')
        ->assertSuccessful();
});

it('rejects an unknown target', function () {
    $this->artisan('oauth:check', ['--target' => 'unknown'])
        ->expectsOutput('Target must be staff, mobile, or both.')
        ->assertFailed();
});
