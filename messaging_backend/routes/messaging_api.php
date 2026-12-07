<?php
/*
|--------------------------------------------------------------------------
| MESSAGING ROUTES (standalone include)
|--------------------------------------------------------------------------
| In-app notifications inbox (item 13) + per-tuition chat (item 14).
|
| DEPLOY: copy this file to panel.bdtuition.com/routes/
| messaging_api.php, then add ONE line at the bottom of
| routes/api.php (next to the staff_api.php / teacher_checkin_api.php
| requires):
|
|     require __DIR__.'/messaging_api.php';
|
| Fully-qualified class names are used, so NO `use` imports are needed
| in api.php. Also copy:
|   messaging_backend/app/Models/TeacherNotification.php
|     -> app/Models/TeacherNotification.php
|   messaging_backend/app/Models/TuitionMessage.php
|     -> app/Models/TuitionMessage.php
|   messaging_backend/app/Http/Controllers/Api/NotificationController.php
|     -> app/Http/Controllers/Api/NotificationController.php
|   messaging_backend/app/Http/Controllers/Api/TuitionMessageController.php
|     -> app/Http/Controllers/Api/TuitionMessageController.php
|   messaging_backend/database/migrations/2026_12_08_000003_create_teacher_notifications_table.php
|     -> database/migrations/2026_12_08_000003_create_teacher_notifications_table.php
|   messaging_backend/database/migrations/2026_12_08_000004_create_tuition_messages_table.php
|     -> database/migrations/2026_12_08_000004_create_tuition_messages_table.php
| Then run ONLY those two migrations by path (plain `php artisan migrate`
| fails on a pre-existing 2024 tuitions migration — see staff deploy.sh):
|   php artisan migrate --path=database/migrations/2026_12_08_000003_create_teacher_notifications_table.php --force
|   php artisan migrate --path=database/migrations/2026_12_08_000004_create_tuition_messages_table.php --force
|
| FCM is UNCHANGED: the existing FcmV1 push flow still sends the tray
| notification. The only addition is one line in the tuition-posting /
| push code — call NotificationController::createForTeacher() at the same
| moment the push is sent, so the inbox and the tray agree. No new push
| provider was invented.
*/

use Illuminate\Support\Facades\Route;

Route::middleware('auth:sanctum')->group(function () {
    // ---- Notifications inbox (teacher token) ----
    Route::get('/notifications', [\App\Http\Controllers\Api\NotificationController::class, 'index']);
    Route::get('/notifications/unread-count', [\App\Http\Controllers\Api\NotificationController::class, 'unreadCount']);
    Route::post('/notifications/{id}/read', [\App\Http\Controllers\Api\NotificationController::class, 'markRead']);
    // Create (staff/admin/server-side use; teachers cannot create rows for
    // other teachers — enforced in the controller). Safe to delete this
    // route and use ::createForTeacher() from server code only.
    Route::post('/notifications', [\App\Http\Controllers\Api\NotificationController::class, 'store']);

    // ---- Per-tuition chat (teacher / guardian / staff tokens) ----
    // GET returns the thread oldest-first; ?after_id=… polls for newer
    // messages, ?limit=… (default 50, max 100).
    Route::get('/tuitions/{tuitionId}/messages', [\App\Http\Controllers\Api\TuitionMessageController::class, 'index']);
    Route::post('/tuitions/{tuitionId}/messages', [\App\Http\Controllers\Api\TuitionMessageController::class, 'store']);
});
