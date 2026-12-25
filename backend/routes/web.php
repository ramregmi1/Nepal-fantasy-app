<?php

use App\Models\User;
use GuzzleHttp\Exception\GuzzleException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;
use Inertia\Inertia;
use Laravel\Socialite\Facades\Socialite;
use Laravel\Socialite\Two\InvalidStateException;

Route::get('/', fn () => Inertia::render('Staff', [
    'configured' => (bool) (config('services.google.client_id') && config('services.google.client_secret')),
    'demoAvailable' => app()->environment('local'),
    'error' => session('oauth_error'),
]))->name('login');

Route::get('/auth/google', function () {
    abort_unless(config('services.google.client_id') && config('services.google.client_secret'), 503);

    return Socialite::driver('google')->redirect();
})->middleware('throttle:10,1');

Route::get('/auth/google/callback', function (Request $request) {
    if (! $request->filled('code')) {
        return redirect('/')->with('oauth_error', 'Sign-in cancelled. Please try again.');
    }
    try {
        $profile = Socialite::driver('google')->user();
    } catch (InvalidStateException|GuzzleException $e) {
        return redirect('/')->with('oauth_error', 'Sign-in failed. Please try again.');
    }
    $email = strtolower(trim((string) $profile->getEmail()));
    $raw = $profile->getRaw();
    abort_unless(($raw['email_verified'] ?? $raw['verified_email'] ?? false) === true
        && $profile->getId() && DB::table('staff_access')->where('email', $email)->exists(), 403);
    $user = User::firstOrNew(['google_id' => $profile->getId()]);
    abort_if(User::where('email', $email)->whereKeyNot($user->id ?? 0)->exists(), 403);
    $user->forceFill(['google_id' => $profile->getId(), 'email' => $email, 'email_verified_at' => now(), 'name' => $profile->getName() ?: $email])->save();
    Auth::login($user);
    $request->session()->regenerate();

    return redirect('/admin');
})->middleware('throttle:10,1');

Route::post('/logout', function (Request $request) {
    Auth::logout();
    $request->session()->invalidate();
    $request->session()->regenerateToken();

    return redirect('/');
})->middleware('auth');
use App\Http\Controllers\FootballController;
use App\Http\Controllers\MatchEventController;
use App\Http\Controllers\ScoringPreviewController;

Route::middleware(['auth', 'can:staff'])->prefix('admin')->group(function () {
    Route::get('/', [FootballController::class, 'index']);
    Route::get('match-events', [MatchEventController::class, 'workspace']);
    Route::prefix('fixtures/{fixture}/events')->where(['fixture' => '[0-9]+'])->group(function () {
        Route::middleware('can:enter-events')->group(function () {
            Route::get('entry', [MatchEventController::class, 'entry']);
            Route::post('entry', [MatchEventController::class, 'submit']);
            Route::get('scoring-facts', [ScoringPreviewController::class, 'entry']);
            Route::post('scoring-facts', [ScoringPreviewController::class, 'submit']);
        });
        Route::middleware('can:verify-events')->group(function () {
            Route::get('review', [MatchEventController::class, 'review']);
            Route::get('scoring-preview', [ScoringPreviewController::class, 'preview']);
            Route::post('conflicts/{conflict}', [MatchEventController::class, 'resolve'])->whereNumber('conflict');
            Route::post('finalize', [MatchEventController::class, 'finalize']);
        });
    });
    Route::middleware('can:manage-football')->group(function () {
        Route::post('roster', [FootballController::class, 'roster']);
        Route::post('{table}/{id?}', [FootballController::class, 'save'])->whereIn('table', FootballController::TABLES)->whereNumber('id');
    });
});
if (app()->environment('local')) {
    Route::get('/demo', fn () => Inertia::render('Dashboard', ['demo' => true]));
}
