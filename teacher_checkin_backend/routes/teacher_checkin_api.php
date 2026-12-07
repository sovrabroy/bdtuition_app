<?php
/*
|--------------------------------------------------------------------------
| TEACHER CHECK-IN ROUTES (standalone include)
|--------------------------------------------------------------------------
| Teacher check-in sync (Fix 1): POST /demo/{id}/check-in stores the
| teacher's live GPS + device flags in teacher_check_ins so staff can audit
| it. Teacher Sanctum token required — same auth as the other /demo routes.
|
| DEPLOY: copy this file to panel.bdtuition.com/routes/
| teacher_checkin_api.php, then add ONE line at the bottom of
| routes/api.php (next to the staff_api.php require):
|
|     require __DIR__.'/teacher_checkin_api.php';
|
| Fully-qualified class names are used, so NO `use` imports are needed
| in api.php. Also copy:
|   teacher_checkin_backend/app/Http/Controllers/Api/TeacherCheckInController.php
|     -> app/Http/Controllers/Api/TeacherCheckInController.php
|   teacher_checkin_backend/app/Models/TeacherCheckIn.php
|     -> app/Models/TeacherCheckIn.php
|   teacher_checkin_backend/database/migrations/2026_12_08_000002_create_teacher_check_ins_table.php
|     -> database/migrations/2026_12_08_000002_create_teacher_check_ins_table.php
| Then run ONLY that migration by path (plain `php artisan migrate` fails
| on a pre-existing 2024 tuitions migration — see staff deploy.sh):
|   php artisan migrate --path=database/migrations/2026_12_08_000002_create_teacher_check_ins_table.php --force
*/

use Illuminate\Support\Facades\Route;

Route::middleware('auth:sanctum')->group(function () {
    Route::post('/demo/{id}/check-in', [\App\Http\Controllers\Api\TeacherCheckInController::class, 'store']);
});
