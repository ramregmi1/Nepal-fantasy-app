<?php

use App\Models\User;
use App\Notifications\MobileEmailCode;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Str;

function mailCode(): string {
    $code = '';
    Notification::assertSentOnDemand(MobileEmailCode::class, function ($notification) use (&$code) {
        $code = $notification->code;
        return true;
    });
    return $code;
}
function emailLogin(string $email, string $password, int $attempt = 1, ?string $installation = null): array {
    return ['email' => $email, 'password' => $password, 'installation_id' => $installation ?? (string) Str::uuid(),
        'login_attempt' => $attempt, 'login_nonce' => (string) Str::uuid()];
}

it('registers only after proof, issues a mobile token, restores profile, rotates and logs out', function () {
    Notification::fake();
    $email = 'synthetic@example.invalid';
    $password = 'long-test-password';
    $registration = $this->postJson('/api/v1/auth/register', ['email' => strtoupper($email), 'name' => 'Synthetic Fan',
        'password' => $password, 'password_confirmation' => $password])->assertStatus(202)->json('challenge_id');
    $code = mailCode();
    $this->assertDatabaseMissing('users', ['email' => $email]);
    $this->postJson('/api/v1/auth/login', emailLogin($email, $password))->assertUnauthorized();
    $this->postJson('/api/v1/auth/verify-email', ['challenge_id' => $registration, 'code' => $code])->assertOk();
    $this->postJson('/api/v1/auth/verify-email', ['challenge_id' => $registration, 'code' => $code])->assertUnprocessable();
    $user = User::where('email', $email)->firstOrFail();
    expect(Hash::check($password, $user->password))->toBeTrue();
    expect($user->staffRole())->toBeNull();
    $id = (string) Str::uuid();
    $this->getJson('/api/v1/auth/me')->assertUnauthorized();
    $token = $this->postJson('/api/v1/auth/login', emailLogin($email, $password, 1, $id))->assertOk()->json('access_token');
    $this->withToken($token)->getJson('/api/v1/auth/me')->assertOk()->assertJsonPath('user.provider', 'email');
    \Illuminate\Support\Facades\Auth::forgetGuards();
    $this->postJson('/api/v1/auth/login', emailLogin($email, $password, 1, $id))->assertConflict();
    $next = $this->postJson('/api/v1/auth/login', emailLogin($email, $password, 2, $id))->assertOk()->json('access_token');
    \Illuminate\Support\Facades\Auth::forgetGuards();
    $this->withToken($token)->getJson('/api/v1/auth/me')->assertUnauthorized();
    \Illuminate\Support\Facades\Auth::forgetGuards();
    $this->withToken($next)->postJson('/api/v1/auth/logout')->assertNoContent();
    \Illuminate\Support\Facades\Auth::forgetGuards();
    $this->withToken($next)->getJson('/api/v1/auth/me')->assertUnauthorized();
});

it('resets a verified password account, revokes tokens and rejects old credentials and replay', function () {
    Notification::fake();
    $user = User::factory()->create(['google_id' => null, 'password' => Hash::make('old-long-password')]);
    $token = $user->createToken('mobile:test', ['mobile'], now()->addDay())->plainTextToken;
    $challenge = $this->postJson('/api/v1/auth/forgot-password', ['email' => $user->email])->assertStatus(202)->json('challenge_id');
    $body = ['challenge_id' => $challenge, 'code' => mailCode(), 'password' => 'new-long-password', 'password_confirmation' => 'new-long-password'];
    $this->postJson('/api/v1/auth/reset-password', $body)->assertOk();
    $this->postJson('/api/v1/auth/reset-password', $body)->assertUnprocessable();
    $this->postJson('/api/v1/auth/login', emailLogin($user->email, 'old-long-password'))->assertUnauthorized();
    $this->withToken($token)->getJson('/api/v1/auth/me')->assertUnauthorized();
    \Illuminate\Support\Facades\Auth::forgetGuards();
    $this->postJson('/api/v1/auth/login', emailLogin($user->email, 'new-long-password'))->assertOk();
});

it('does not register or reset staff and Google identities and rejects expired codes', function () {
    Notification::fake();
    $google = User::factory()->create(['google_id' => 'synthetic-google-subject']);
    DB::table('staff_access')->insert(['email' => 'staff@example.invalid', 'role' => 'admin']);
    foreach ([$google->email, 'staff@example.invalid'] as $email) {
        $this->postJson('/api/v1/auth/register', ['email' => $email, 'name' => 'Test Fan',
            'password' => 'long-test-password', 'password_confirmation' => 'long-test-password'])->assertStatus(202);
        $this->postJson('/api/v1/auth/forgot-password', ['email' => $email])->assertStatus(202);
    }
    Notification::assertNothingSent();
    $id = $this->postJson('/api/v1/auth/register', ['email' => 'new@example.invalid', 'name' => 'Test Fan',
        'password' => 'long-test-password', 'password_confirmation' => 'long-test-password'])->assertStatus(202)->json('challenge_id');
    $code = mailCode();
    $this->travel(11)->minutes();
    $this->postJson('/api/v1/auth/verify-email', ['challenge_id' => $id, 'code' => $code])->assertUnprocessable();
});

it('limits verification guesses and never stores a plaintext code', function () {
    Notification::fake();
    $id = $this->postJson('/api/v1/auth/register', ['email' => 'guesses@example.invalid', 'name' => 'Test Fan',
        'password' => 'long-test-password', 'password_confirmation' => 'long-test-password'])->assertStatus(202)->json('challenge_id');
    $code = mailCode();
    $row = DB::table('mobile_email_challenges')->where('id', $id)->first();
    expect($row->code_hash)->not->toBe($code);
    expect($row->password_hash)->not->toBe('long-test-password');
    $incorrect = $code === '11111111' ? '22222222' : '11111111';
    for ($i = 0; $i < 5; $i++) {
        $this->postJson('/api/v1/auth/verify-email', ['challenge_id' => $id, 'code' => $incorrect])->assertUnprocessable();
    }
    $this->postJson('/api/v1/auth/verify-email', ['challenge_id' => $id, 'code' => $code])->assertUnprocessable();
    $this->assertDatabaseMissing('users', ['email' => 'guesses@example.invalid']);
});
