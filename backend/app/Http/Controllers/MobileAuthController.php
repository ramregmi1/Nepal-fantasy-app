<?php

namespace App\Http\Controllers;

use App\Models\User;
use App\Modules\Auth\GoogleIdTokenVerifier;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class MobileAuthController extends Controller
{
    public function google(Request $request, GoogleIdTokenVerifier $verifier)
    {
        $data = $request->validate([
            'id_token' => 'required|string|max:10000',
            'installation_id' => 'required|uuid',
            'login_attempt' => 'required_with:login_nonce|integer|min:1|max:2147483647',
            'login_nonce' => 'required_with:login_attempt|uuid',
        ]);
        $claims = $verifier->verify($data['id_token']);
        $email = strtolower(trim($claims['email']));
        $installation = strtolower($data['installation_id']);

        $attempt = (int) ($data['login_attempt'] ?? 0);
        $nonce = strtolower($data['login_nonce'] ?? '');
        $nonceHash = hash('sha256', $nonce);

        try {
            return DB::transaction(function () use ($claims, $email, $installation, $attempt, $nonce, $nonceHash) {
                // Only Google's stable subject identifies an account. Never merge by email.
                $user = User::where('google_id', $claims['sub'])->lockForUpdate()->first();
                abort_if(User::where('email', $email)->whereKeyNot($user?->id ?? 0)->exists(), 409, 'Account email conflicts with an existing account.');
                $user ??= new User(['google_id' => $claims['sub']]);
                $name = is_string($claims['name'] ?? null) ? trim($claims['name']) : '';
                $user->forceFill([
                    'name' => Str::limit($name ?: $email, 255, ''),
                    'email' => $email,
                    'email_verified_at' => now(),
                ])->save();

                $device = DB::table('devices')->where('user_id', $user->id)
                    ->where('installation_id', $installation)->first();
                $previous = (int) ($device?->auth_attempt ?? 0);
                $tokenName = 'mobile:'.$installation;

                // The user row lock serializes replacements for an existing subject.
                // Legacy clients may rotate only until this installation is upgraded.
                abort_if($attempt < $previous, 409, 'A newer sign-in already completed.');
                if ($attempt > 0) {
                    $key = config('app.key');
                    abort_if(! is_string($key) || $key === '', 503, 'Sign-in service unavailable.');
                    // Derive the replayable token without storing bearer plaintext.
                    $secret = hash_hmac('sha256', json_encode([
                        'nepal-fantasy-mobile-login-v1', $user->id, $installation, $attempt, $nonce,
                    ], JSON_THROW_ON_ERROR), $key);
                    $digest = hash('sha256', $secret);
                    if ($attempt === $previous) {
                        abort_unless(hash_equals((string) $device->auth_nonce_hash, $nonceHash), 409, 'Sign-in attempt conflict.');
                        $existing = $user->tokens()->where('name', $tokenName)->where('token', $digest)->first();
                        // Never resurrect a token after logout, expiry or revocation.
                        abort_unless($existing && $existing->expires_at?->isFuture(), 409, 'Sign-in attempt expired. Start a new attempt.');
                        $expiresAt = $existing->expires_at;
                        $plainTextToken = $existing->getKey().'|'.$secret;
                    } else {
                        DB::table('devices')->upsert(
                            [['user_id' => $user->id, 'installation_id' => $installation,
                                'auth_attempt' => $attempt, 'auth_nonce_hash' => $nonceHash,
                                'created_at' => now(), 'updated_at' => now()]],
                            ['user_id', 'installation_id'],
                            ['auth_attempt', 'auth_nonce_hash', 'updated_at']
                        );
                        $user->tokens()->where('name', $tokenName)->delete();
                        $expiresAt = now()->addDays(30);
                        $token = $user->tokens()->create([
                            'name' => $tokenName, 'token' => $digest,
                            'abilities' => ['mobile'], 'expires_at' => $expiresAt,
                        ]);
                        $plainTextToken = $token->getKey().'|'.$secret;
                    }
                } else {
                    DB::table('devices')->upsert(
                        [['user_id' => $user->id, 'installation_id' => $installation, 'created_at' => now(), 'updated_at' => now()]],
                        ['user_id', 'installation_id'],
                        ['updated_at']
                    );
                    $user->tokens()->where('name', $tokenName)->delete();
                    $expiresAt = now()->addDays(30);
                    $plainTextToken = $user->createToken($tokenName, ['mobile'], $expiresAt)->plainTextToken;
                }

                return response()->json([
                    'token_type' => 'Bearer',
                    'access_token' => $plainTextToken,
                    'expires_at' => $expiresAt->toISOString(),
                    'user' => ['id' => $user->id, 'name' => $user->name, 'email' => $user->email],
                ])->header('Cache-Control', 'no-store');
            });
        } catch (UniqueConstraintViolationException $e) {
            abort(409, 'Account changed concurrently. Please try signing in again.');
        }
    }

    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()->delete();

        return response()->noContent();
    }
}
