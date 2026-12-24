<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Laravel\Sanctum\PersonalAccessToken;

class RequireMobileToken
{
    public function handle(Request $request, Closure $next)
    {
        $token = $request->user()?->currentAccessToken();
        // Exclude staff/session authentication and unrelated wildcard API tokens.
        abort_unless(
            $token instanceof PersonalAccessToken
                && str_starts_with($token->name, 'mobile:')
                && in_array('mobile', $token->abilities ?? [], true),
            401
        );

        return $next($request);
    }
}
