<?php

namespace App\Modules\Auth;

use Firebase\JWT\JWK;
use Firebase\JWT\JWT;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Symfony\Component\HttpKernel\Exception\HttpException;

class GoogleIdTokenVerifier
{
    public const CERTS_URL = 'https://www.googleapis.com/oauth2/v3/certs';

    /** Verify Google signature locally against Google's HTTPS-served public keys. */
    public function verify(string $token): array
    {
        $audience = trim((string) config('services.google.mobile_audience'));
        abort_if($audience === '', 503, 'Mobile Google sign-in is not configured.');

        try {
            $jwks = Cache::remember('google:oidc:jwks:v1', 300, function () {
                $document = Http::acceptJson()->connectTimeout(3)->timeout(5)
                    ->get(self::CERTS_URL)->throw()->json();
                if (! is_array($document) || ! is_array($document['keys'] ?? null)) {
                    throw new \UnexpectedValueException('Unexpected Google key response.');
                }
                $keys = array_values(array_filter($document['keys'], fn ($key) =>
                    is_array($key) && ($key['kty'] ?? null) === 'RSA'
                    && ($key['alg'] ?? 'RS256') === 'RS256'
                    && ($key['use'] ?? 'sig') === 'sig'
                    && is_string($key['kid'] ?? null) && $key['kid'] !== ''
                    && is_string($key['n'] ?? null) && $key['n'] !== ''
                    && is_string($key['e'] ?? null) && $key['e'] !== ''
                ));
                if ($keys === []) {
                    throw new \UnexpectedValueException('No usable Google keys.');
                }

                // Do not cache a provider document that the verifier cannot use.
                $keySet = ['keys' => $keys];
                JWK::parseKeySet($keySet, 'RS256');

                return $keySet;
            });
            $keys = JWK::parseKeySet($jwks, 'RS256');
        } catch (\Throwable $e) {
            throw new HttpException(503, 'Google sign-in verification is temporarily unavailable.');
        }

        try {
            $claims = (array) JWT::decode($token, $keys);
        } catch (\Throwable $e) {
            throw new HttpException(401, 'Invalid or expired Google ID token.');
        }

        $authorizedParties = array_filter(array_map('trim', explode(',', (string) config('services.google.mobile_authorized_parties'))));
        $authorizedParties[] = $audience;
        $valid = in_array($claims['iss'] ?? null, ['accounts.google.com', 'https://accounts.google.com'], true)
            && ($claims['aud'] ?? null) === $audience
            && (! array_key_exists('azp', $claims) || in_array($claims['azp'], $authorizedParties, true))
            && is_int($claims['exp'] ?? null) && $claims['exp'] > time()
            && is_int($claims['iat'] ?? null) && $claims['iat'] <= time()
            && is_string($claims['sub'] ?? null) && trim($claims['sub']) !== '' && strlen($claims['sub']) <= 255
            && is_string($claims['email'] ?? null) && strlen($claims['email']) <= 255
            && filter_var($claims['email'], FILTER_VALIDATE_EMAIL)
            && ($claims['email_verified'] ?? false) === true;
        abort_unless($valid, 401, 'Invalid or expired Google ID token.');

        return $claims;
    }
}
