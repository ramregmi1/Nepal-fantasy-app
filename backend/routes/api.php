<?php

use App\Http\Controllers\MobileAuthController;
use App\Http\Controllers\MobileFootballController;
use App\Http\Controllers\MobileScheduleController;
use App\Http\Controllers\SquadTransferController;
use App\Http\Middleware\RequireMobileToken;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::post('auth/google', [MobileAuthController::class, 'google'])->middleware('throttle:10,1');
    Route::middleware(['auth:sanctum', RequireMobileToken::class, 'throttle:120,1'])->group(function () {
        Route::post('auth/logout', [MobileAuthController::class, 'logout']);
        Route::get('competitions', [MobileFootballController::class, 'competitions']);
        Route::get('gameweeks/current', [MobileFootballController::class, 'currentGameweek']);
        Route::get('gameweeks', [MobileScheduleController::class, 'gameweeks']);
        Route::get('fixtures', [MobileScheduleController::class, 'fixtures']);
        Route::get('players', [MobileFootballController::class, 'players']);
        Route::get('squad', [MobileFootballController::class, 'restoreSquad']);
        Route::put('squad', [MobileFootballController::class, 'squad']);
        Route::put('squad/captain', [SquadTransferController::class, 'captain']);
        Route::post('transfers/preview', [SquadTransferController::class, 'preview']);
        Route::post('transfers', [SquadTransferController::class, 'commit']);
    });
});
