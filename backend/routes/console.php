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
