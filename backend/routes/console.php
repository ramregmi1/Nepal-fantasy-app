<?php

use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;

Artisan::command('staff:grant {email} {role}', function () {
    $email = strtolower(trim($this->argument('email')));
    $role = $this->argument('role');
    if (! filter_var($email, FILTER_VALIDATE_EMAIL) || ! in_array($role, ['admin', 'operator', 'verifier'], true)) {
        $this->error('Provide a valid email and admin, operator or verifier.');

        return 1;
    }
    if (! $this->confirm("Grant $role access to $email?")) {
        return 1;
    }
    DB::table('staff_access')->updateOrInsert(compact('email'), compact('role'));
    $this->info('Access saved.');
});

Artisan::command('oauth:check {--target=both : staff, mobile, or both} {--staging : Require staging-safe settings}', function () {
    $target = $this->option('target');
    if (! in_array($target, ['staff', 'mobile', 'both'], true)) {
        $this->error('Target must be staff, mobile, or both.');

        return 1;
    }

    $checkStaff = $target !== 'mobile';
    $checkMobile = $target !== 'staff';
    $local = in_array(config('app.env'), ['local', 'testing'], true);
    $staging = $this->option('staging') || ! $local;
    $failed = false;
    $fail = function (string $message) use (&$failed) {
        $failed = true;
        $this->error($message);
    };
    $clientId = fn ($value) => is_string($value)
        && preg_match('/\A[A-Za-z0-9_-]+\.apps\.googleusercontent\.com\z/', $value) === 1;

    // Inspect effective Laravel configuration (including cached configuration).
    // Do not print OAuth values, secrets, tokens, staff addresses, or exceptions.
    $url = (string) config('app.url');
    $parsed = filter_var($url, FILTER_VALIDATE_URL) ? parse_url($url) : false;
    $host = strtolower($parsed['host'] ?? '');
    $loopback = in_array($host, ['localhost', '127.0.0.1', '[::1]'], true);
    $scheme = $parsed['scheme'] ?? '';
    $validUrl = $parsed && ! isset($parsed['user']) && ! isset($parsed['pass'])
        && ! isset($parsed['query']) && ! isset($parsed['fragment'])
        && in_array($parsed['path'] ?? '', ['', '/'], true)
        && ($scheme === 'https' || ($scheme === 'http' && $loopback && ! $staging));

    if (! $validUrl) {
        $fail('APP_URL must be a root HTTPS URL or a local loopback HTTP URL.');
    }
    if ($staging && ($loopback || $local || config('app.debug'))) {
        $fail('Staging requires a non-loopback URL, non-local APP_ENV, and APP_DEBUG=false.');
    } elseif (! $staging && ! $loopback) {
        $fail('Local development requires a loopback URL; use a non-local APP_ENV for staging.');
    }

    if (! filled(config('app.key'))) {
        $fail('APP_KEY is missing; generate a dedicated application key.');
    }

    if ($checkStaff) {
        if (! $clientId(config('services.google.client_id'))) {
            $fail('GOOGLE_CLIENT_ID is missing or not a Google OAuth client ID.');
        }
        if (! filled(config('services.google.client_secret'))) {
            $fail('GOOGLE_CLIENT_SECRET is missing.');
        }
        if ($validUrl) {
            $callback = rtrim($url, '/').'/auth/google/callback';
            if (config('services.google.redirect') !== $callback) {
                $fail('Staff redirect does not match APP_URL and /auth/google/callback; refresh configuration.');
            } else {
                $this->line('Staff redirect: '.$callback);
            }
        }
        if ($staging && config('session.secure') !== true) {
            $fail('Staging staff sessions require SESSION_SECURE_COOKIE=true.');
        }
        try {
            if (! DB::table('staff_access')->where('role', 'admin')->exists()) {
                $fail('No admin grant exists; use staff:grant with an approved test account.');
            }
        } catch (\Throwable) {
            $fail('Could not read staff grants; verify database connectivity and migrations.');
        }
    }

    if ($checkMobile) {
        if (! $clientId(config('services.google.mobile_audience'))) {
            $fail('GOOGLE_MOBILE_SERVER_CLIENT_ID is missing or not a Google OAuth client ID.');
        }
        $parties = array_map('trim', explode(',', (string) config('services.google.mobile_authorized_parties')));
        foreach (array_filter($parties, fn ($party) => $party !== '') as $party) {
            if (! $clientId($party)) {
                $fail('GOOGLE_MOBILE_AUTHORIZED_PARTIES contains an invalid Google OAuth client ID.');
                break;
            }
        }
    }

    if ($failed) {
        $this->error('OAuth configuration check failed. No credentials were printed.');

        return 1;
    }

    $this->info('OAuth configuration check passed. Live Google sign-in is not verified.');

    return 0;
})->purpose('Check effective staff and mobile Google OAuth configuration without revealing credentials');

Artisan::command('football:seed-synthetic {--proof= : One-time local database challenge} {--confirm : Explicitly allow the local synthetic import}', function () {
    if (! $this->option('confirm')) {
        $this->error('This command writes fictional football data. Pass --confirm to proceed.');
        return 1;
    }

    try {
        $result = app(\App\Modules\Football\SyntheticCompetition::class)->seed((string) $this->option('proof'));
    } catch (\Illuminate\Validation\ValidationException $e) {
        foreach ($e->errors() as $messages) foreach ($messages as $message) $this->error($message);
        return 1;
    } catch (\DomainException $e) {
        $this->error($e->getMessage());
        return 1;
    } catch (\Throwable $e) {
        // Log diagnostic type and code without SQL bindings, tokens or configuration.
        \Illuminate\Support\Facades\Log::error('Synthetic seed failed', ['exception_type' => get_class($e), 'code' => $e->getCode()]);
        $this->error('Synthetic import failed; verify migrations and local database connectivity. No partial writes retained.');
        return 1;
    }

    $this->info('SYNTHETIC local competition ready.');
    $this->line("Season ID: {$result['season_id']}");
    $this->line("Clubs: {$result['clubs']}; players: {$result['players']}; fixtures: {$result['fixtures']}");
    $this->line("Gameweek 1 deadline: {$result['deadline_nepal']} NPT");
    if ($result['expired']) {
        $this->warn('Original test deadline has passed. Create an additional synthetic gameweek in the dashboard; no deadline was moved.');
    }

    return 0;
})->purpose('Load the checked-in fictional competition for local browsing only');

Artisan::command('squads:finalize-deadlines {--season= : Limit to one season}', function () {
    $season = $this->option('season');
    if (! \App\Modules\Squads\InitialSquadService::enabled()
        && (! \App\Modules\Squads\InitialSquadService::localPilotConfigured() || $season === null)) {
        $this->error('Squad finalization is disabled unless tests are enabled or an explicit local synthetic season is selected.');
        return 1;
    }
    if ($season !== null && (! ctype_digit((string) $season) || (int) $season < 1)) {
        $this->error('Provide a positive season ID.');
        return 1;
    }
    $finalizer = app(\App\Modules\Squads\SquadRoundFinalizer::class);
    $rules = app(\App\Modules\Squads\TransferRules::class);
    $created = 0;
    try {
        if ($season !== null) {
            $created = $finalizer->finalizeSeason((int) $season, $rules);
        } else {
            DB::table('seasons')->whereExists(fn ($q) => $q->selectRaw('1')
                ->from('squads')->whereColumn('squads.season_id', 'seasons.id'))
                ->chunkById(100, function ($seasons) use ($finalizer, $rules, &$created) {
                    foreach ($seasons as $row) {
                        $created += $finalizer->finalizeSeason((int) $row->id, $rules);
                    }
                });
        }
    } catch (\DomainException $e) {
        $this->error($e->getMessage());
        return 1;
    }
    $this->info("Closed gameweek snapshots created: $created");
    return 0;
})->purpose('Materialize missed deadline snapshots in explicitly enabled tests or an opted-in local synthetic season');

\Illuminate\Support\Facades\Schedule::command('squads:finalize-deadlines')
    ->everyMinute()->when(fn () => \App\Modules\Squads\InitialSquadService::enabled());
