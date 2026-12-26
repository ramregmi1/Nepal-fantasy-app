<?php

use App\Http\Controllers\MobileEmailAuthController;
use App\Http\Middleware\RequireMobileToken;
use Illuminate\Support\Facades\Route;

Route::prefix('v1/auth')->group(function () {
    Route::middleware('throttle:10,1')->group(function () {
        Route::post('register', [MobileEmailAuthController::class, 'register']);
        Route::post('verify-email', [MobileEmailAuthController::class, 'verify']);
        Route::post('login', [MobileEmailAuthController::class, 'login']);
        Route::post('forgot-password', [MobileEmailAuthController::class, 'forgot']);
        Route::post('reset-password', [MobileEmailAuthController::class, 'reset']);
    });
    Route::get('me', [MobileEmailAuthController::class, 'me'])
        ->middleware(['auth:sanctum', RequireMobileToken::class, 'throttle:120,1']);
    Route::middleware(['auth:sanctum', RequireMobileToken::class, 'throttle:10,1'])->group(function () {
        Route::post('link-password', [MobileEmailAuthController::class, 'requestPasswordLink']);
        Route::post('confirm-password-link', [MobileEmailAuthController::class, 'completePasswordLink']);
    });
});
