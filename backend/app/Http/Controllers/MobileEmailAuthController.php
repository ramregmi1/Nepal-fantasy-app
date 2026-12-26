<?php

namespace App\Http\Controllers;

use App\Models\User;
use App\Notifications\MobileEmailCode;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;

final class MobileEmailAuthController extends Controller
{
    private function email(Request $r): string
    {
        $input = $r->input('email');
        if (is_string($input)) $r->merge(['email' => strtolower(trim($input))]);
        return $r->validate(['email' => 'required|string|email:rfc|max:254'])['email'];
    }

    private function passwordRules(): array
    {
        return ['required', 'string', 'min:12', 'max:72', 'confirmed',
            function ($attribute, $value, $fail) {
                if (is_string($value) && strlen($value) > 72) $fail('Password is too long.');
            }];
    }

    private function digest(string $id, string $code): string
    {
        $key = config('app.key');
        abort_unless(is_string($key) && $key !== '', 503);
        return hash_hmac('sha256', $id.':'.$code, $key);
    }

    private function allowedEmail(string $email): bool
    {
        return ! DB::table('staff_access')->whereRaw('LOWER(email) = ?', [$email])->exists();
    }

    private function codeRequest(string $email, string $purpose, ?string $name = null, ?string $password = null)
    {
        $id = (string) Str::uuid();
        $key = 'mobile-email:'.$purpose.':'.hash('sha256', $email);
        abort_unless(RateLimiter::attempt($key, 5, fn () => true, 3600), 429);
        abort_if(! app()->environment(['local', 'testing']) && in_array(config('mail.default'), ['log', 'array'], true), 503);
        $user = User::whereRaw('LOWER(email) = ?', [$email])->first();
        $eligible = $this->allowedEmail($email) && match ($purpose) {
            'register' => $user === null,
            'link' => $user && $user->google_id && $user->email_verified_at && ! $user->password,
            default => $user && $user->email_verified_at && $user->password,
        };
        if ($eligible) {
            $code = str_pad((string) random_int(0, 99999999), 8, '0', STR_PAD_LEFT);
            DB::table('mobile_email_challenges')->where('expires_at', '<=', now())->delete();
            DB::table('mobile_email_challenges')->insert([
                'id' => $id, 'email' => $email, 'purpose' => $purpose, 'name' => $name,
                'password_hash' => $purpose === 'reset' ? hash('sha256', $user->password) : Hash::make($password),
                'code_hash' => $this->digest($id, $code), 'expires_at' => now()->addMinutes(10),
            ]);
            try {
                Notification::route('mail', $email)->notify(new MobileEmailCode($code, $purpose));
            } catch (\Throwable) {
                // Avoid leaking email existence or the delivery code in an exception/log.
                DB::table('mobile_email_challenges')->where('id', $id)->delete();
            }
        }
        return response()->json(['challenge_id' => $id, 'message' => 'If eligible, a code was sent.'], 202)
            ->header('Cache-Control', 'no-store');
    }

    public function register(Request $r)
    {
        $email = $this->email($r);
        if (is_string($r->input('name'))) $r->merge(['name' => trim($r->input('name'))]);
        $data = $r->validate(['name' => 'required|string|min:2|max:100', 'password' => $this->passwordRules()]);
        return $this->codeRequest($email, 'register', trim($data['name']), $data['password']);
    }

    public function forgot(Request $r)
    {
        return $this->codeRequest($this->email($r), 'reset');
    }

    public function requestPasswordLink(Request $r)
    {
        $user = $r->user();
        abort_unless($user->google_id && $user->email_verified_at && ! $user->password && $this->allowedEmail($user->email), 409);
        $data = $r->validate(['password' => $this->passwordRules()]);
        return $this->codeRequest($user->email, 'link', null, $data['password']);
    }

    private function consume(Request $r, string $purpose)
    {
        $rules = ['challenge_id' => 'required|uuid', 'code' => 'required|string|regex:/^[0-9]{8}$/'];
        if ($purpose === 'reset') $rules['password'] = $this->passwordRules();
        $data = $r->validate($rules);
        try {
            $done = DB::transaction(function () use ($data, $purpose, $r) {
                $challenge = DB::table('mobile_email_challenges')->where('id', $data['challenge_id'])->lockForUpdate()->first();
                if (! $challenge || $challenge->purpose !== $purpose || $challenge->attempts >= 5 ||
                    now()->greaterThanOrEqualTo(\Illuminate\Support\Carbon::parse($challenge->expires_at))) return false;
                if (! hash_equals($challenge->code_hash, $this->digest($challenge->id, $data['code']))) {
                    DB::table('mobile_email_challenges')->where('id', $challenge->id)->increment('attempts');
                    return false;
                }
                if (! $this->allowedEmail($challenge->email)) return false;
                $user = User::whereRaw('LOWER(email) = ?', [$challenge->email])->lockForUpdate()->first();
                if ($purpose === 'register') {
                    if ($user) return false;
                    $user = new User(['name' => $challenge->name, 'email' => $challenge->email]);
                    $user->forceFill(['password' => $challenge->password_hash, 'email_verified_at' => now()])->save();
                } elseif ($purpose === 'link') {
                    if (! $user || $user->id !== $r->user()?->id || ! $user->google_id || ! $user->email_verified_at || $user->password || ! $challenge->password_hash) return false;
                    $user->forceFill(['password' => $challenge->password_hash])->save();
                } else {
                    if (! $user || ! $user->email_verified_at || ! $user->password || ! hash_equals($challenge->password_hash, hash('sha256', $user->password))) return false;
                    $user->forceFill(['password' => Hash::make($data['password']), 'remember_token' => null])->save();
                    $user->tokens()->delete();
                    DB::table('sessions')->where('user_id', $user->id)->delete();
                }
                DB::table('mobile_email_challenges')->where('id', $challenge->id)->delete();
                return true;
            });
        } catch (UniqueConstraintViolationException) {
            $done = false;
        }
        abort_unless($done, 422, 'Invalid or expired code.');
        return response()->json(['message' => 'Completed. Sign in to continue.'])->header('Cache-Control', 'no-store');
    }

    public function verify(Request $r) { return $this->consume($r, 'register'); }
    public function reset(Request $r) { return $this->consume($r, 'reset'); }
    public function completePasswordLink(Request $r) { return $this->consume($r, 'link'); }

    public function login(Request $r)
    {
        $email = $this->email($r);
        $data = $r->validate([
            'password' => 'required|string|max:72',
            'installation_id' => 'required|uuid',
            'login_attempt' => 'required|integer|min:1|max:2147483647',
            'login_nonce' => 'required|uuid',
        ]);
        abort_if(strlen($data['password']) > 72, 401);
        abort_unless(RateLimiter::attempt('mobile-password:'.hash('sha256', $email), 10, fn () => true, 60), 429);
        return DB::transaction(function () use ($email, $data) {
            $user = User::whereRaw('LOWER(email) = ?', [$email])->lockForUpdate()->first();
            $valid = Hash::check($data['password'], $user?->password ?? Hash::make(Str::random(32)));
            abort_unless($valid && $user && $user->email_verified_at && $this->allowedEmail($email), 401, 'Invalid credentials.');
            if (Hash::needsRehash($user->password)) $user->forceFill(['password' => Hash::make($data['password'])])->save();
            $installation = strtolower($data['installation_id']);
            $attempt = (int) $data['login_attempt'];
            $name = 'mobile:'.$installation;
            $device = DB::table('devices')->where('user_id', $user->id)->where('installation_id', $installation)->first();
            abort_if($attempt <= (int) ($device?->auth_attempt ?? 0), 409, 'Start a new sign-in attempt.');
            DB::table('devices')->upsert([[
                'user_id' => $user->id, 'installation_id' => $installation,
                'auth_attempt' => $attempt, 'auth_nonce_hash' => hash('sha256', strtolower($data['login_nonce'])),
                'created_at' => now(), 'updated_at' => now(),
            ]], ['user_id', 'installation_id'], ['auth_attempt', 'auth_nonce_hash', 'updated_at']);
            $user->tokens()->where('name', $name)->delete();
            $expires = now()->addDays(30);
            $token = $user->createToken($name, ['mobile'], $expires)->plainTextToken;
            return response()->json(['token_type' => 'Bearer', 'access_token' => $token,
                'expires_at' => $expires->toISOString(), 'user' => $this->profile($user)])
                ->header('Cache-Control', 'no-store');
        });
    }

    private function profile(User $user): array
    {
        return ['id' => $user->id, 'name' => $user->name, 'email' => $user->email,
            'provider' => $user->google_id ? ($user->password ? 'both' : 'google') : 'email'];
    }

    public function me(Request $r)
    {
        return response()->json(['user' => $this->profile($r->user())])->header('Cache-Control', 'no-store');
    }
}
