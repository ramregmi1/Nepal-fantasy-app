<?php

use App\Models\User;
use App\Modules\Auth\GoogleIdTokenVerifier;
use Firebase\JWT\JWT;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;

function mobileClaims(array $overrides = []): array
{
    return array_replace([
        'iss' => 'https://accounts.google.com',
        'aud' => 'mobile-server-client.apps.googleusercontent.com',
        'sub' => 'google-subject-1',
        'email' => 'player@example.com',
        'email_verified' => true,
        'name' => 'Test Player',
        'iat' => time() - 10,
        'exp' => time() + 600,
    ], $overrides);
}

function mobileKeyPair(): array
{
    $key = openssl_pkey_new(['private_key_bits' => 2048, 'private_key_type' => OPENSSL_KEYTYPE_RSA]);
    expect($key)->not->toBeFalse();
    openssl_pkey_export($key, $pem);
    $details = openssl_pkey_get_details($key);
    $b64 = fn ($value) => rtrim(strtr(base64_encode($value), '+/', '-_'), '=');
    return [$pem, ['keys' => [[
        'kty' => 'RSA', 'alg' => 'RS256', 'kid' => 'test-key', 'n' => $b64($details['rsa']['n']), 'e' => $b64($details['rsa']['e']),
    ]]]];
}

function mobileKey(): string
{
    [$pem, $jwks] = mobileKeyPair();
    Http::fake([GoogleIdTokenVerifier::CERTS_URL => Http::response($jwks, 200)]);
    config(['services.google.mobile_audience' => 'mobile-server-client.apps.googleusercontent.com']);

    return $pem;
}

function mobileLoginBody(string $pem, array $overrides = [], string $installation = 'bfc0c0d0-5001-4eea-af26-2a700453f901'): array
{
    return ['id_token' => JWT::encode(mobileClaims($overrides), $pem, 'RS256', 'test-key'), 'installation_id' => $installation];
}

it('verifies signed Google claims, reuses the subject, rotates only one device and logs out independently', function () {
    $pem = mobileKey();
    $first = $this->postJson('/api/v1/auth/google', mobileLoginBody($pem))->assertOk()->json('access_token');
    $otherDevice = 'bfc0c0d0-5001-4eea-af26-2a700453f902';
    $second = $this->postJson('/api/v1/auth/google', mobileLoginBody($pem, [], $otherDevice))->assertOk()->json('access_token');
    $rotated = $this->postJson('/api/v1/auth/google', mobileLoginBody($pem))->assertOk()->json('access_token');
    expect($rotated)->not->toBe($first);
    $this->assertDatabaseCount('users', 1);
    $this->assertDatabaseCount('devices', 2);
    $this->assertDatabaseCount('personal_access_tokens', 2);

    Auth::forgetGuards();
    $this->withToken($first)->getJson('/api/v1/competitions')->assertUnauthorized();
    Auth::forgetGuards();
    $this->withToken($rotated)->postJson('/api/v1/auth/logout')->assertNoContent();
    Auth::forgetGuards();
    $this->withToken($rotated)->getJson('/api/v1/competitions')->assertUnauthorized();
    Auth::forgetGuards();
    $this->withToken($second)->getJson('/api/v1/competitions')->assertOk();
    $this->assertDatabaseCount('personal_access_tokens', 1);
});

it('replays the same ordered sign-in without rotating and rejects stale or revoked attempts', function () {
    $pem = mobileKey();
    $firstBody = mobileLoginBody($pem) + [
        'login_attempt' => 1, 'login_nonce' => '11111111-1111-4111-8111-111111111111',
    ];
    $first = $this->postJson('/api/v1/auth/google', $firstBody)->assertOk()->json('access_token');
    $replay = $this->postJson('/api/v1/auth/google', $firstBody)->assertOk()->json('access_token');
    expect($replay)->toBe($first);
    $this->assertDatabaseCount('personal_access_tokens', 1);
    $this->postJson('/api/v1/auth/google', array_replace($firstBody, [
        'login_nonce' => '22222222-2222-4222-8222-222222222222',
    ]))->assertConflict();

    $newBody = array_replace($firstBody, [
        'login_attempt' => 2, 'login_nonce' => '22222222-2222-4222-8222-222222222222',
    ]);
    $new = $this->postJson('/api/v1/auth/google', $newBody)->assertOk()->json('access_token');
    expect($new)->not->toBe($first);
    $this->postJson('/api/v1/auth/google', $firstBody)->assertConflict();
    $this->postJson('/api/v1/auth/google', mobileLoginBody($pem))->assertConflict();
    Auth::forgetGuards();
    $this->withToken($first)->getJson('/api/v1/competitions')->assertUnauthorized();
    Auth::forgetGuards();
    $this->withToken($new)->getJson('/api/v1/competitions')->assertOk();
    Auth::forgetGuards();
    $this->withToken($new)->postJson('/api/v1/auth/logout')->assertNoContent();
    Auth::forgetGuards();
    $this->postJson('/api/v1/auth/google', $newBody)->assertConflict();
    $this->assertDatabaseCount('personal_access_tokens', 0);
});

it('requires the attempt and nonce together and rejects invalid bounds', function () {
    $pem = mobileKey();
    foreach ([
        ['login_attempt' => 1],
        ['login_nonce' => '11111111-1111-4111-8111-111111111111'],
        ['login_attempt' => 0, 'login_nonce' => '11111111-1111-4111-8111-111111111111'],
    ] as $bad) {
        $this->postJson('/api/v1/auth/google', mobileLoginBody($pem) + $bad)->assertUnprocessable();
    }
    $this->assertDatabaseCount('personal_access_tokens', 0);
});

it('rejects signed tokens with unacceptable claims', function (array $claims) {
    $pem = mobileKey();
    $this->postJson('/api/v1/auth/google', mobileLoginBody($pem, $claims))->assertUnauthorized();
    $this->assertDatabaseCount('users', 0);
})->with([
    'wrong audience' => [['aud' => 'other-client']],
    'array audience' => [['aud' => ['mobile-server-client.apps.googleusercontent.com']]],
    'noninteger expiration' => [['exp' => '4102444800']],
    'invalid email' => [['email' => 'not-an-email']],
    'wrong issuer' => [['iss' => 'https://invalid.example']],
    'expired' => [['exp' => 1]],
    'missing subject' => [['sub' => '']],
    'unverified email' => [['email_verified' => false]],
    'wrong authorized party' => [['azp' => 'untrusted-client']],
    'future issued-at' => [['iat' => 4102444800]],
]);

it('rejects invalid signatures and malformed tokens', function () {
    $pem = mobileKey();
    $otherKey = openssl_pkey_new(['private_key_bits' => 2048, 'private_key_type' => OPENSSL_KEYTYPE_RSA]);
    openssl_pkey_export($otherKey, $otherPem);
    $this->postJson('/api/v1/auth/google', mobileLoginBody($otherPem))->assertUnauthorized();
    $this->postJson('/api/v1/auth/google', ['id_token' => 'not-a-jwt', 'installation_id' => 'bfc0c0d0-5001-4eea-af26-2a700453f901'])->assertUnauthorized();
    $this->assertDatabaseCount('users', 0);
});

it('does not merge users on email match or create accounts when Google is unavailable', function () {
    $pem = mobileKey();
    User::factory()->create(['google_id' => 'different-subject', 'email' => 'player@example.com']);
    $this->postJson('/api/v1/auth/google', mobileLoginBody($pem))->assertConflict();
    $this->assertDatabaseCount('users', 1);
    config(['services.google.mobile_audience' => null]);
    $this->postJson('/api/v1/auth/google', mobileLoginBody($pem))->assertServiceUnavailable();
    $this->assertDatabaseCount('personal_access_tokens', 0);
});

it('rejects personal access tokens without the mobile ability and unauthenticated requests', function () {
    $this->getJson('/api/v1/competitions')->assertUnauthorized();
    $this->get('/api/v1/competitions')->assertUnauthorized()->assertJsonStructure(['message']);
    $user = User::factory()->create();

    foreach ([
        $user->createToken('other', ['other'])->plainTextToken,
        $user->createToken('other-wildcard', ['*'])->plainTextToken,
        $user->createToken('mobile:wildcard', ['*'])->plainTextToken,
        $user->createToken('other-explicit', ['mobile'])->plainTextToken,
        $user->createToken('mobile:expired', ['mobile'], now()->subMinute())->plainTextToken,
    ] as $token) {
        Auth::forgetGuards();
        $this->withToken($token)->getJson('/api/v1/competitions')->assertUnauthorized();
    }
});

it('does not allow a staff web session to act as a mobile bearer token', function () {
    $user = User::factory()->create(['google_id' => 'test-staff-subject', 'email' => 'staff@example.com']);
    DB::table('staff_access')->insert(['email' => $user->email, 'role' => 'admin']);

    $this->actingAs($user, 'web')->getJson('/api/v1/competitions')->assertUnauthorized();
    $this->postJson('/api/v1/auth/logout')->assertUnauthorized();
    $this->assertDatabaseCount('personal_access_tokens', 0);
});

it('recovers after unavailable or malformed Google JWKS without caching invalid provider keys', function () {
    [$pem, $jwks] = mobileKeyPair();
    config(['services.google.mobile_audience' => 'mobile-server-client.apps.googleusercontent.com']);
    Http::fake([
        GoogleIdTokenVerifier::CERTS_URL => Http::sequence()
            ->pushStatus(503)
            ->push(['keys' => [['kty' => 'RSA', 'alg' => 'RS256', 'kid' => 'test-key', 'n' => 'malformed']]], 200)
            ->push($jwks, 200),
    ]);

    $this->postJson('/api/v1/auth/google', mobileLoginBody($pem))->assertServiceUnavailable();
    $this->postJson('/api/v1/auth/google', mobileLoginBody($pem))->assertServiceUnavailable();
    $this->assertDatabaseCount('users', 0);
    $this->assertDatabaseCount('personal_access_tokens', 0);
    $this->postJson('/api/v1/auth/google', mobileLoginBody($pem))
        ->assertOk()->assertJsonStructure(['token_type', 'access_token', 'expires_at', 'user']);
    // A validated key set is cached and reused; a fourth Google fetch would exhaust the fake sequence.
    $this->postJson('/api/v1/auth/google', mobileLoginBody($pem, [], 'bfc0c0d0-5001-4eea-af26-2a700453f902'))->assertOk();
    Http::assertSentCount(3);
});

it('keeps installations scoped to the Google subject even if their UUID is shared', function () {
    $pem = mobileKey();
    $first = $this->postJson('/api/v1/auth/google', mobileLoginBody($pem))->assertOk()->json('access_token');
    $otherClaims = ['sub' => 'google-subject-2', 'email' => 'second-player@example.com'];
    $second = $this->postJson('/api/v1/auth/google', mobileLoginBody($pem, $otherClaims))->assertOk()->json('access_token');

    $this->assertDatabaseCount('users', 2);
    $this->assertDatabaseCount('devices', 2);
    $this->assertDatabaseCount('personal_access_tokens', 2);
    Auth::forgetGuards();
    $this->withToken($second)->postJson('/api/v1/auth/logout')->assertNoContent();
    Auth::forgetGuards();
    $this->withToken($first)->getJson('/api/v1/competitions')->assertOk();
    $this->assertDatabaseCount('personal_access_tokens', 1);
});

it('returns only the selected season, filters and paginates players, shows UTC and Nepal deadlines, and fails closed for squads', function () {
    $user = User::factory()->create();
    $this->withToken($user->createToken('mobile:test', ['mobile'])->plainTextToken);
    $competition = DB::table('competitions')->insertGetId(['name' => 'Test League']);
    $season = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Test 2027']);
    $other = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Test 2028']);
    $home = DB::table('clubs')->insertGetId(['season_id' => $season, 'name' => 'Test Home', 'source_id' => 'H']);
    $away = DB::table('clubs')->insertGetId(['season_id' => $season, 'name' => 'Test Away', 'source_id' => 'A']);
    $otherClub = DB::table('clubs')->insertGetId(['season_id' => $other, 'name' => 'Other', 'source_id' => 'O']);
    $player = DB::table('players')->insertGetId(['season_id' => $season, 'club_id' => $home, 'name' => 'Anil', 'source_id' => 'P1', 'position' => 'MID', 'price' => '4.50', 'status' => 'active']);
    DB::table('players')->insert(['season_id' => $season, 'club_id' => $away, 'name' => 'Bikash', 'source_id' => 'P2', 'position' => 'GK', 'price' => '5.00', 'status' => 'injured']);
    $otherPlayer = DB::table('players')->insertGetId(['season_id' => $other, 'club_id' => $otherClub, 'name' => 'Anil Other', 'source_id' => 'P1', 'position' => 'MID', 'price' => '4.00', 'status' => 'active']);
    $this->travelTo(now()->setDate(2027, 1, 1)->setTime(10, 0));
    DB::table('gameweeks')->insert(['season_id' => $season, 'name' => 'Past', 'deadline' => '2027-01-01 09:00:00']);
    $week = DB::table('gameweeks')->insertGetId(['season_id' => $season, 'name' => 'Upcoming', 'deadline' => '2027-01-01 12:15:00']);
    DB::table('fixtures')->insert(['season_id' => $season, 'gameweek_id' => $week, 'home_id' => $home, 'away_id' => $away, 'kickoff' => '2027-01-01 13:15:00']);

    $this->getJson('/api/v1/competitions')->assertOk()->assertJsonCount(2, 'data.0.seasons');
    $this->getJson("/api/v1/gameweeks/current?season_id=$season")->assertOk()
        ->assertJsonPath('data.id', $week)->assertJsonPath('data.deadline', '2027-01-01T12:15:00+00:00')
        ->assertJsonPath('data.deadline_nepal', '2027-01-01T18:00:00+05:45')
        ->assertJsonPath('data.fixtures.0.home.name', 'Test Home');
    $this->getJson("/api/v1/gameweeks/current?season_id=$other")->assertOk()->assertJsonPath('data', null);
    $this->getJson("/api/v1/players?season_id=$season&per_page=1")->assertOk()
        ->assertJsonCount(1, 'data')->assertJsonPath('meta.total', 2)->assertJsonPath('data.0.price', '4.50');
    $this->getJson("/api/v1/players?season_id=$season&search=ANIL&position=MID")->assertOk()
        ->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $player)->assertJsonPath('data.0.form', null);
    $this->putJson('/api/v1/squad', ['season_id' => $season, 'gameweek_id' => $week, 'player_ids' => [$player, $player]])->assertUnprocessable();
    $this->putJson('/api/v1/squad', ['season_id' => $season, 'gameweek_id' => $week, 'player_ids' => [$otherPlayer]])->assertUnprocessable();
    $this->putJson('/api/v1/squad', ['season_id' => $season, 'gameweek_id' => $week, 'player_ids' => [$player]])->assertUnprocessable()->assertJsonValidationErrors('player_ids');
    $foreignWeek = DB::table('gameweeks')->insertGetId(['season_id' => $other, 'name' => 'Other week', 'deadline' => '2027-01-01 12:30:00']);
    $this->putJson('/api/v1/squad', ['season_id' => $season, 'gameweek_id' => $foreignWeek, 'player_ids' => [$player]])->assertUnprocessable();
    $this->putJson('/api/v1/squad', ['season_id' => $season, 'gameweek_id' => $week, 'player_ids' => ['not-a-list' => $player]])->assertUnprocessable();

    $literal = DB::table('players')->insertGetId(['season_id' => $season, 'club_id' => $home, 'name' => 'Test 100%_!', 'source_id' => 'P3', 'position' => 'DEF', 'price' => '4.00', 'status' => 'active']);
    $query = http_build_query(['season_id' => $season, 'search' => '%_!']);
    $this->getJson('/api/v1/players?'.$query)->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $literal);

    // The current-gameweek contract uses a strictly future deadline.
    $this->travelTo(now()->setDate(2027, 1, 1)->setTime(12, 15));
    $this->getJson("/api/v1/gameweeks/current?season_id=$season")->assertOk()->assertJsonPath('data', null);
});
