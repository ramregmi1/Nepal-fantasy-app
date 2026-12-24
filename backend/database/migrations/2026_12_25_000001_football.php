<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('competitions', function (Blueprint $t) {
            $t->id();
            $t->string('name')->unique();
        });
        Schema::create('seasons', function (Blueprint $t) {
            $t->id();
            $t->foreignId('competition_id')->constrained();
            $t->string('name');
            $t->unique(['competition_id', 'name']);
        });
        foreach (['clubs', 'players', 'gameweeks', 'fixtures'] as $table) {
            Schema::create($table, function (Blueprint $t) use ($table) {
                $t->id();
                $t->foreignId('season_id')->constrained();
                if ($table != 'fixtures') {
                    $t->string('name');
                    $t->unique(['season_id', 'id']);
                    if ($table != 'players') {
                        $t->unique(['season_id', 'name']);
                    }
                }
                if (in_array($table, ['clubs', 'players'])) {
                    $t->string('source_id');
                    $t->unique(['season_id', 'source_id']);
                }
                if ($table == 'players') {
                    $t->foreignId('club_id')->index();
                    $t->foreign(['season_id', 'club_id'])->references(['season_id', 'id'])->on('clubs');
                    $t->enum('position', ['GK', 'DEF', 'MID', 'FWD']);
                    $t->decimal('price', 10, 2);
                    $t->enum('status', ['active', 'injured']);
                }
                if ($table == 'gameweeks') {
                    $t->dateTime('deadline')->index();
                }
                if ($table == 'fixtures') {
                    foreach (['home_id' => 'clubs', 'away_id' => 'clubs', 'gameweek_id' => 'gameweeks'] as $field => $target) {
                        $t->foreignId($field)->index();
                        $t->foreign(['season_id', $field])->references(['season_id', 'id'])->on($target);
                    }
                    $t->dateTime('kickoff')->index();
                    $t->unique(['gameweek_id', 'home_id', 'away_id']);
                }
            });
        }
    }

    public function down(): void
    {
        foreach (['fixtures', 'gameweeks', 'players', 'clubs', 'seasons', 'competitions'] as $table) {
            Schema::dropIfExists($table);
        }
    }
};
