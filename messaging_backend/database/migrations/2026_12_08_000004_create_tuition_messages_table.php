<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Per-tuition chat threads (audit item 14).
 *
 * One thread per tuition_id, shared by teacher / guardian / staff.
 * sender_type is teacher | guardian | staff, set server-side from the
 * Sanctum token — clients never send it. No seed/fake rows: a thread is
 * empty until a real user sends a message.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('tuition_messages', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('tuition_id')->index();
            // teacher | guardian | staff (derived from the Sanctum token)
            $table->string('sender_type', 16)->index();
            $table->unsignedBigInteger('sender_id')->nullable()->index();
            $table->string('sender_name', 255)->nullable();
            $table->text('body');
            $table->timestamps();
            $table->index(['tuition_id', 'id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('tuition_messages');
    }
};
