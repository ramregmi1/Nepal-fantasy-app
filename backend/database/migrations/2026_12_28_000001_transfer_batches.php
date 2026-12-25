<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('squad_gameweeks', function (Blueprint $t) {
            $t->unsignedInteger('free_transfers_start')->default(0);
            $t->unsignedInteger('free_transfers_remaining')->default(0);
        });
        Schema::create('transfer_batches', function (Blueprint $t) {
            $t->id();
            $t->foreignId('season_id')->constrained();
            $t->foreignId('squad_id');
            $t->foreignId('squad_gameweek_id');
            $t->uuid('idempotency_key');
            $t->string('request_hash', 64);
            $t->json('replacements');
            $t->unsignedInteger('deduction');
            $t->json('response');
            $t->unique(['squad_id', 'idempotency_key']);
            $t->foreign(['season_id', 'squad_id'])->references(['season_id', 'id'])->on('squads');
            $t->foreign(['season_id', 'squad_gameweek_id'])->references(['season_id', 'id'])->on('squad_gameweeks');
            $t->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('transfer_batches');
        Schema::table('squad_gameweeks', function (Blueprint $t) {
            $t->dropColumn(['free_transfers_start', 'free_transfers_remaining']);
        });
    }
};
