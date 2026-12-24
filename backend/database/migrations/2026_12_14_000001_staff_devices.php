<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('staff_access', function (Blueprint $t) {
            $t->string('email')->primary();
            $t->enum('role', ['admin', 'operator', 'verifier']);
        });
        Schema::create('devices', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->uuid('installation_id');
            $t->unique(['user_id', 'installation_id']);
            $t->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('devices');
        Schema::dropIfExists('staff_access');
    }
};
