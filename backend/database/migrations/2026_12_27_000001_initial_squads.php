<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('squads', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained();
            $t->foreignId('season_id')->constrained();
            $t->foreignId('initial_gameweek_id');
            $t->unique(['user_id', 'season_id']);
            $t->unique(['season_id', 'id']);
            $t->foreign(['season_id', 'initial_gameweek_id'])->references(['season_id', 'id'])->on('gameweeks');
            $t->timestamps();
        });
        Schema::create('squad_gameweeks', function (Blueprint $t) {
            $t->id();
            $t->foreignId('season_id')->constrained();
            $t->foreignId('squad_id');
            $t->foreignId('gameweek_id');
            $t->foreignId('captain_id');
            $t->foreignId('vice_captain_id');
            $t->dateTime('deadline');
            $t->unsignedInteger('version');
            $t->unsignedInteger('cost_half_credits');
            $t->string('rules_version');
            $t->unsignedInteger('transfer_count')->default(0);
            $t->unsignedInteger('transfer_deduction')->default(0);
            $t->unique(['squad_id', 'gameweek_id']);
            $t->unique(['season_id', 'id']);
            $t->foreign(['season_id', 'squad_id'])->references(['season_id', 'id'])->on('squads');
            $t->foreign(['season_id', 'gameweek_id'])->references(['season_id', 'id'])->on('gameweeks');
            $t->foreign(['season_id', 'captain_id'])->references(['season_id', 'id'])->on('players');
            $t->foreign(['season_id', 'vice_captain_id'])->references(['season_id', 'id'])->on('players');
            $t->timestamps();
        });
        Schema::create('squad_players', function (Blueprint $t) {
            $t->id();
            $t->foreignId('season_id')->constrained();
            $t->foreignId('squad_gameweek_id');
            $t->foreignId('player_id');
            $t->unsignedInteger('price_half_credits');
            $t->enum('position', ['GK', 'DEF', 'MID', 'FWD']);
            $t->enum('status', ['active', 'injured']);
            $t->enum('role', ['starter', 'reserve_keeper', 'outfield_bench']);
            $t->unsignedInteger('selection_order');
            $t->unique(['squad_gameweek_id', 'player_id']);
            $t->unique(['squad_gameweek_id', 'role', 'selection_order']);
            $t->foreign(['season_id', 'squad_gameweek_id'])->references(['season_id', 'id'])->on('squad_gameweeks');
            $t->foreign(['season_id', 'player_id'])->references(['season_id', 'id'])->on('players');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('squad_players');
        Schema::dropIfExists('squad_gameweeks');
        Schema::dropIfExists('squads');
    }
};
