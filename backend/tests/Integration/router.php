<?php

// PHP built-in HTTP server router for the CI-only scenario, never public/index.php.
use Illuminate\Contracts\Http\Kernel;
use Illuminate\Http\Request;

require __DIR__.'/bootstrap.php';
integrationCheck(PHP_SAPI === 'cli-server' && ($_SERVER['REMOTE_ADDR'] ?? '') === '127.0.0.1',
    'HTTP integration server must be loopback-only.');
$request = Request::capture();

// The Android emulator cannot modify the host's clock file directly. This
// control path exists only in the isolated CI router, never Laravel routes.
// Accept exactly two forward transitions, authenticated by the ephemeral
// primary fixture token, only for the explicit Android acceptance run.
if ($request->getPathInfo() === '/__nf_android_clock') {
    if (getenv('NF_PHASE4_ANDROID_ACCEPTANCE') !== '1' || ! $request->isMethod('POST')) {
        http_response_code(404);
        return;
    }
    $manifest = json_decode(file_get_contents($dir.'/fixture.json'), true, 512, JSON_THROW_ON_ERROR);
    if (! hash_equals($manifest['token'], (string) $request->bearerToken())) {
        http_response_code(401);
        return;
    }
    $transitions = [
        '2030-01-01T12:00:00Z' => '2030-01-01T12:15:00Z',
        '2030-01-01T12:15:00Z' => '2030-01-02T12:15:00Z',
    ];
    $current = trim(file_get_contents($dir.'/clock'));
    $next = $request->getContent();
    if (($transitions[$current] ?? null) !== $next) {
        http_response_code(409);
        return;
    }
    file_put_contents($dir.'/clock', $next, LOCK_EX);
    http_response_code(204);
    return;
}
integrationTime($dir);
$kernel = $app->make(Kernel::class);
$response = $kernel->handle($request);
$response->send();
$kernel->terminate($request, $response);
