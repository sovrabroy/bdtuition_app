<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Teacher check-ins synced from the app (POST /demo/{id}/check-in).
 *
 * This is the server-side proof staff can audit: live GPS + accuracy +
 * anti-fraud flags + an optional selfie, with the genuine-visit verdict
 * computed by the SERVER (haversine distance from the guardian's pinned
 * coordinates, 200 m radius, clean device flags). The client-measured
 * distance_m is stored for audit but never trusted on its own.
 *
 * The guardian's pinned coordinates are snapshotted onto the row at insert
 * time so the staff list can recompute genuine without joining demo tables.
 * When the guardian location was never pinned, guardian_lat/lng stay NULL
 * and is_genuine is false (unverified — never auto-pass).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('teacher_check_ins', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('demo_id')->nullable()->index();
            $table->unsignedBigInteger('teacher_id')->nullable()->index();
            $table->unsignedBigInteger('tuition_id')->nullable()->index();
            $table->decimal('lat', 10, 7);
            $table->decimal('lng', 10, 7);
            $table->decimal('accuracy', 8, 2)->nullable();
            // Client-measured distance (audit only — not trusted).
            $table->decimal('distance_m', 10, 2)->nullable();
            // Server-recomputed haversine distance (the trusted one).
            $table->decimal('distance_m_server', 10, 2)->nullable();
            $table->decimal('guardian_lat', 10, 7)->nullable();
            $table->decimal('guardian_lng', 10, 7)->nullable();
            $table->boolean('is_mock')->default(false);
            $table->boolean('is_rooted')->default(false);
            $table->boolean('is_developer_mode')->default(false);
            $table->boolean('is_real_device')->default(true);
            $table->boolean('is_genuine')->default(false);
            $table->string('selfie_path')->nullable();
            // verified | too_far | flagged | unverified_no_location
            $table->string('verification', 32)->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('teacher_check_ins');
    }
};
