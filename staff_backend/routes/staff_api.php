<?php
/*
|--------------------------------------------------------------------------
| STAFF ROUTES (standalone include)
|--------------------------------------------------------------------------
| This whole file is included from routes/api.php with one line:
|
|     require __DIR__.'/staff_api.php';
|
| Fully-qualified class names are used, so NO `use` imports are needed
| in api.php. Nothing in your existing api.php is touched.
*/

use Illuminate\Support\Facades\Route;

// Staff: public auth (no token needed)
Route::post('/staff/login', [\App\Http\Controllers\Api\StaffAuthController::class, 'login']);

// Staff: authenticated (Sanctum token required)
Route::middleware('auth:sanctum')->group(function () {
    Route::post('/staff/logout',  [\App\Http\Controllers\Api\StaffAuthController::class, 'logout']);
    Route::get('/staff/profile',  [\App\Http\Controllers\Api\StaffAuthController::class, 'profile']);

    Route::get('/staff/dashboard',  [\App\Http\Controllers\Api\StaffController::class, 'dashboard']);
    Route::get('/staff/leads',      [\App\Http\Controllers\Api\StaffController::class, 'leads']);
    Route::get('/staff/leads/{id}', [\App\Http\Controllers\Api\StaffController::class, 'leadDetail']);
    Route::post('/staff/leads/{id}/status',    [\App\Http\Controllers\Api\StaffController::class, 'updateLeadStatus']);
    Route::post('/staff/leads/{id}/call-note', [\App\Http\Controllers\Api\StaffController::class, 'saveCallNote']);
    // Call side: masked click-to-call (Issabel bridge) + tuition approval.
    Route::post('/staff/leads/{id}/call',    [\App\Http\Controllers\Api\StaffController::class, 'callLead']);
    Route::post('/staff/leads/{id}/approve', [\App\Http\Controllers\Api\StaffController::class, 'approveLead']);
    // Manage side: assignments (creating one auto-sets the lead Booked).
    Route::get('/staff/assignments', [\App\Http\Controllers\Api\StaffController::class, 'assignments']);
    Route::post('/staff/assignments', [\App\Http\Controllers\Api\StaffController::class, 'createAssignment']);
    Route::get('/staff/assignments/{id}', [\App\Http\Controllers\Api\StaffController::class, 'assignmentDetail']);
    Route::get('/staff/tuitions',    [\App\Http\Controllers\Api\StaffController::class, 'tuitions']);
    Route::get('/staff/teachers',    [\App\Http\Controllers\Api\StaffController::class, 'teachers']);
    Route::get('/staff/call-logs',   [\App\Http\Controllers\Api\StaffController::class, 'callLogs']);
    Route::get('/staff/demos',       [\App\Http\Controllers\Api\StaffController::class, 'demos']);
    // Teacher check-ins synced from the app (Fix 1, staff side): server-
    // computed genuine-visit flag per row. ?demo_id=… / ?tuition_id=…
    Route::get('/staff/check-ins',   [\App\Http\Controllers\Api\StaffController::class, 'checkIns']);
    Route::get('/staff/guardian-requests', [\App\Http\Controllers\Api\StaffController::class, 'guardianRequests']);
});
