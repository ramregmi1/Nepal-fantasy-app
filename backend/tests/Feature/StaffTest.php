<?php

use Illuminate\Support\Facades\DB;
use Laravel\Socialite\Facades\Socialite;
use Laravel\Socialite\Two\User;

beforeEach(function () {
    $this->withoutVite();
    $this->email = 'staff@example.com';
});

function googleResponse(string $email, bool $verified): void
{
    $profile = (new User)->setRaw(['email_verified' => $verified])->map(['email' => $email, 'name' => 'Staff', 'id' => '100']);
    Socialite::shouldReceive('driver')->with('google')->andReturnSelf();
    Socialite::shouldReceive('user')->once()->andReturn($profile);
}

it('checks staff grants on every request', function ($role, $allowed) {
    $this->artisan("staff:grant staff@example.com $role")
        ->expectsConfirmation("Grant $role access to staff@example.com?", 'yes')->assertSuccessful();
    googleResponse($this->email, true);
    $this->get('/auth/google/callback?code=test')->assertRedirect('/admin');
    $this->get('/admin')->assertOk();
    foreach (['manage-users', 'enter-events', 'verify-events'] as $ability) {
        expect(auth()->user()->can($ability))->toBe($allowed === $ability);
    }
    DB::table('staff_access')->delete();
    $this->get('/admin')->assertForbidden();
    $this->post('/logout')->assertRedirect('/');
    $this->assertGuest();
})->with([['admin', 'manage-users'], ['operator', 'enter-events'], ['verifier', 'verify-events']]);

it('denies unapproved or unverified staff', function ($listed, $verified) {
    if ($listed) {
        DB::table('staff_access')->insert(['email' => $this->email, 'role' => 'admin']);
    }
    googleResponse($this->email, $verified);
    $this->get('/auth/google/callback?code=test')->assertForbidden();
    $this->assertGuest();
    $this->assertDatabaseCount('users', 0);
})->with([[false, true], [true, false]]);

it('redirects guests and handles cancellation', function () {
    $this->get('/admin')->assertRedirect('/');
    $this->get('/auth/google/callback?error=access_denied')->assertSessionHas('oauth_error');
});
