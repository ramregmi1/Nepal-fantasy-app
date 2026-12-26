<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::create('mobile_email_challenges', function (Blueprint $t) {
            $t->uuid('id')->primary();
            $t->string('email')->index();
            $t->string('purpose');
            $t->string('name')->nullable();
            $t->string('password_hash')->nullable();
            $t->string('code_hash', 64);
            $t->unsignedSmallInteger('attempts')->default(0);
            $t->timestamp('expires_at')->index();
        });
    }
    public function down(): void
    {
        Schema::dropIfExists('mobile_email_challenges');
    }
};
