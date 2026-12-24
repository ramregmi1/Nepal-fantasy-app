<?php

namespace App\Providers;

use App\Models\User;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\ServiceProvider;
use Laravel\Horizon\Horizon;

class AppServiceProvider extends ServiceProvider
{
    public function boot(): void
    {
        Gate::define('staff', fn (User $u) => in_array($u->staffRole(), ['admin', 'operator', 'verifier'], true));
        Gate::define('manage-football', fn (User $u) => $u->staffRole() === 'admin');
        foreach (['manage-users' => 'admin', 'enter-events' => 'operator', 'verify-events' => 'verifier'] as $ability => $role) {
            Gate::define($ability, fn (User $u) => $u->staffRole() === $role);
        }
        Horizon::auth(fn ($request) => $request->user()?->can('manage-users') ?? false);
    }
}
