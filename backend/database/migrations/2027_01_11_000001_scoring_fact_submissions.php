<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('scoring_fact_submissions', function (Blueprint $t) {
            $t->id();
            $t->foreignId('batch_id')->constrained('match_event_batches');
            $t->foreignId('entered_by')->constrained('users');
            $t->unique(['batch_id','entered_by']);
            $t->string('evidence_ref', 200);
            $t->json('facts');
            $t->string('facts_hash', 64);
            $t->timestamp('submitted_at');
        });
    }
    public function down(): void
    {
        Schema::dropIfExists('scoring_fact_submissions');
    }
};
