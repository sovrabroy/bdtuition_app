<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Staff notifications inbox (GET /staff/notifications).
 * New table only — nothing existing is touched. A row with staff_id
 * NULL is a broadcast to every staff member of that staff_source;
 * a row with a staff_id is for that person only. staff_source is
 * always recorded because a Call user id and a Manage agent id live
 * in different tables and can collide (same reason staff_call_notes
 * has staff_source). Only real rows are listed — pending guardian
 * tutor requests are NOT synthesized into notifications (they have
 * their own queue at GET /staff/requests), so "mark as read" always
 * has a real row to mark. Run only this migration (see deploy.sh) —
 * plain `php artisan migrate` fails on a pre-existing panel migration.
 */
return new class extends Migration {
    public function up(): void
    {
        Schema::create('staff_notifications', function (Blueprint $table) {
            $table->id();
            $table->string('staff_source', 20); // call | manage_agent | manage_admin
            $table->unsignedBigInteger('staff_id')->nullable(); // NULL = broadcast to all of that source
            $table->string('title');
            $table->text('body')->nullable();
            $table->string('kind', 50)->nullable(); // e.g. assignment_created
            $table->string('related_type', 50)->nullable();
            $table->unsignedBigInteger('related_id')->nullable();
            $table->boolean('is_read')->default(false);
            $table->timestamp('created_at')->nullable();

            $table->index(['staff_source', 'staff_id']);
            $table->index(['is_read']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('staff_notifications');
    }
};
