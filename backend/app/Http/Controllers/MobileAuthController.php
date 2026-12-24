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
        ]);
        $claims = $verifier->verify($data['id_token']);
        $email = strtolower(trim($claims['email']));
        $installation = strtolower($data['installation_id']);

        try {
            return DB::transaction(function () use ($claims, $email, $installation) {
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

                DB::table('devices')->upsert(
                    [['user_id' => $user->id, 'installation_id' => $installation, 'created_at' => now(), 'updated_at' => now()]],
                    ['user_id', 'installation_id'],
                    ['updated_at']
                );
                $tokenName = 'mobile:'.$installation;
                $user->tokens()->where('name', $tokenName)->delete();
                $expiresAt = now()->addDays(30);
                $token = $user->createToken($tokenName, ['mobile'], $expiresAt);

                return response()->json([
                    'token_type' => 'Bearer',
                    'access_token' => $token->plainTextToken,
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
