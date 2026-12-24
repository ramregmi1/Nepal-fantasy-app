<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        foreach (['competitions', 'seasons'] as $table) {
            Schema::table($table, fn (Blueprint $t) => $t->boolean('is_synthetic')->default(false));
        }
    }

    public function down(): void
    {
        foreach (['seasons', 'competitions'] as $table) {
            Schema::table($table, fn (Blueprint $t) => $t->dropColumn('is_synthetic'));
        }
    }
};
