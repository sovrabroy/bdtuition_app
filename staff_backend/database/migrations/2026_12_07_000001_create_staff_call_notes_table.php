<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Call notes staff save against a lead from the app.
 * New table only — nothing existing is touched. The staff table itself is
 * NOT created here: staff accounts already exist in the call panel.
 */
return new class extends Migration {
    public function up(): void
    {
        Schema::create('staff_call_notes', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('tuition_id'); // the lead (tuitions.id)
            $table->unsignedBigInteger('staff_id');   // staff table id
            $table->text('note');
            $table->timestamps();

            $table->index(['tuition_id']);
            $table->index(['staff_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('staff_call_notes');
    }
};
