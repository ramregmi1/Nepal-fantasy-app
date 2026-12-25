<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('match_event_batches', function (Blueprint $t) {
            $t->id();
            $t->foreignId('fixture_id')->unique()->constrained();
            $t->foreignId('season_id')->constrained();
            $t->json('fixture_context');
            $t->json('roster_context');
            $t->foreignId('verified_by')->nullable()->constrained('users');
            $t->timestamp('verified_at')->nullable();
            $t->timestamps();
        });
        Schema::create('match_event_submissions', function (Blueprint $t) {
            $t->id();
            $t->foreignId('batch_id')->constrained('match_event_batches');
            $t->foreignId('entered_by')->constrained('users');
            $t->unsignedTinyInteger('entry_round');
            $t->unsignedInteger('row_count');
            $t->timestamp('submitted_at');
            $t->unique(['batch_id', 'entry_round']);
            $t->unique(['batch_id', 'entered_by']);
        });
        Schema::create('match_events', function (Blueprint $t) {
            $t->id();
            $t->foreignId('submission_id')->constrained('match_event_submissions');
            $t->foreignId('entered_by')->constrained('users');
            $t->unsignedTinyInteger('entry_round');
            $t->unsignedInteger('ordinal');
            $t->foreignId('player_id')->constrained();
            $t->string('event_type', 32);
            $t->unsignedSmallInteger('minute')->nullable();
            $t->unsignedSmallInteger('value');
            $t->string('signature', 64);
            $t->unique(['submission_id', 'ordinal']);
            $t->index(['submission_id', 'signature']);
        });
        Schema::create('event_conflicts', function (Blueprint $t) {
            $t->id();
            $t->foreignId('batch_id')->constrained('match_event_batches');
            $t->string('signature', 64);
            $t->json('event');
            $t->unsignedInteger('first_count');
            $t->unsignedInteger('second_count');
            $t->unsignedInteger('resolved_count')->nullable();
            $t->unsignedInteger('resolution_version')->default(0);
            $t->unique(['batch_id', 'signature']);
        });
        Schema::create('event_conflict_resolutions', function (Blueprint $t) {
            $t->id();
            $t->foreignId('event_conflict_id')->constrained('event_conflicts');
            $t->unsignedInteger('version');
            $t->unsignedInteger('chosen_count');
            $t->foreignId('resolved_by')->constrained('users');
            $t->text('reason');
            $t->timestamp('resolved_at');
            $t->unique(['event_conflict_id', 'version'], 'event_resolution_version_unique');
        });
        Schema::create('verified_match_events', function (Blueprint $t) {
            $t->id();
            $t->foreignId('batch_id')->constrained('match_event_batches');
            $t->string('signature', 64);
            $t->json('event');
            $t->unsignedInteger('occurrences');
            $t->unique(['batch_id', 'signature']);
        });
        // No defaults, approved rule records, activation mechanism or points.
        Schema::create('scoring_rule_sets', function (Blueprint $t) {
            $t->id();
            $t->string('version')->unique();
            $t->json('definition');
            $t->string('definition_sha256', 64);
            $t->foreignId('approved_by')->nullable()->constrained('users');
            $t->timestamp('approved_at')->nullable();
            $t->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['scoring_rule_sets', 'verified_match_events', 'event_conflict_resolutions',
            'event_conflicts', 'match_events', 'match_event_submissions', 'match_event_batches'] as $table) {
            Schema::dropIfExists($table);
        }
    }
};
