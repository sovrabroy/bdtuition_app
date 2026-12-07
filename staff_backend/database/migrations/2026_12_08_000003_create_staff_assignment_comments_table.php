<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Threaded staff comments on an assignment (POST /staff/assignments/{id}/comments).
 * New table only — nothing existing is touched. The legacy single
 * assignments.comment column stays as-is; this table is the comment
 * thread, with an author recorded as (staff_source, staff_id) because
 * a Call user id and a Manage agent id live in different tables and
 * can collide (same reason staff_call_notes has staff_source).
 * Run only this migration (see deploy.sh) — plain `php artisan migrate`
 * fails on a pre-existing panel migration.
 */
return new class extends Migration {
    public function up(): void
    {
        Schema::create('staff_assignment_comments', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('assignment_id');
            $table->string('staff_source', 20)->nullable(); // call | manage_agent | manage_admin
            $table->unsignedBigInteger('staff_id')->nullable();
            $table->text('comment');
            $table->timestamp('created_at')->nullable();

            $table->index(['assignment_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('staff_assignment_comments');
    }
};
