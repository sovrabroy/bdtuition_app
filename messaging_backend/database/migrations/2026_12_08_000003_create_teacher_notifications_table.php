<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * In-app notifications inbox (audit item 13).
 *
 * One row per push the backend sends to a teacher, so the app inbox
 * (GET /notifications) survives the OS tray being cleared. Rows are
 * created server-side — see NotificationController::createForTeacher(),
 * called from the tuition-posting / FCM code at the moment the push is
 * sent. The app never creates inbox rows for itself.
 *
 * Table is `teacher_notifications`, NOT `notifications`: that name is
 * Laravel's default for the Notifiable trait and must not be collided with.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('teacher_notifications', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('teacher_id')->index();
            // tuition | demo | payment | message | general
            $table->string('type', 32)->default('general')->index();
            $table->string('title', 255);
            $table->text('body');
            $table->unsignedBigInteger('tuition_id')->nullable()->index();
            $table->unsignedBigInteger('demo_id')->nullable()->index();
            $table->timestamp('read_at')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('teacher_notifications');
    }
};
