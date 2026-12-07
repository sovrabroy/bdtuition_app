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

// Call recording playback: a SIGNED route, not Sanctum — the app opens
// the URL in an external audio player, which cannot send the Bearer
// token. The signed URL is issued by GET /staff/call-logs (30 minutes)
// and verified by Laravel's `signed` middleware. See
// StaffController::callRecording().
Route::get('/staff/call-logs/{id}/recording', [\App\Http\Controllers\Api\StaffController::class, 'callRecording'])
    ->middleware('signed')
    ->name('staff.call-recording');

// Staff: authenticated (Sanctum token required)
Route::middleware('auth:sanctum')->group(function () {
    Route::post('/staff/logout',  [\App\Http\Controllers\Api\StaffAuthController::class, 'logout']);
    Route::get('/staff/profile',  [\App\Http\Controllers\Api\StaffAuthController::class, 'profile']);
    Route::put('/staff/profile',  [\App\Http\Controllers\Api\StaffAuthController::class, 'updateProfile']);
    Route::post('/staff/change-password', [\App\Http\Controllers\Api\StaffAuthController::class, 'changePassword']);

    Route::get('/staff/dashboard',  [\App\Http\Controllers\Api\StaffController::class, 'dashboard']);
    Route::get('/staff/leads',      [\App\Http\Controllers\Api\StaffController::class, 'leads']);
    Route::get('/staff/leads/{id}', [\App\Http\Controllers\Api\StaffController::class, 'leadDetail']);
    Route::post('/staff/leads/{id}/status',    [\App\Http\Controllers\Api\StaffController::class, 'updateLeadStatus']);
    Route::post('/staff/leads/{id}/call-note', [\App\Http\Controllers\Api\StaffController::class, 'saveCallNote']);
    // Call side: masked click-to-call (Issabel bridge) + tuition approval.
    Route::post('/staff/leads/{id}/call',    [\App\Http\Controllers\Api\StaffController::class, 'callLead']);
    Route::post('/staff/leads/{id}/approve', [\App\Http\Controllers\Api\StaffController::class, 'approveLead']);
    // Real Call-DB leads (mohaqtzn_call.leads) — separate from the
    // Manage tuitions above — plus masked calling for them.
    Route::get('/staff/call-leads',       [\App\Http\Controllers\Api\StaffController::class, 'callLeads']);
    Route::post('/staff/call-leads/{id}/call', [\App\Http\Controllers\Api\StaffController::class, 'callCallLead']);
    // My Tuition — the logged-in CALL staff member's own leads
    // (leads.assigned_to = Call staff id; Manage logins are linked by
    // matching username). GET /staff/my-tuitions/folders MUST come
    // before GET /staff/my-tuitions/{id}, or 'folders' would be
    // captured as {id}.
    Route::get('/staff/my-tuitions', [\App\Http\Controllers\Api\StaffController::class, 'myTuitions']);
    Route::get('/staff/my-tuitions/folders', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionFoldersList']);
    Route::post('/staff/my-tuitions/folders', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionFolderCreate']);
    Route::delete('/staff/my-tuitions/folders/{id}', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionFolderDelete']);
    Route::get('/staff/my-tuitions/{id}', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionDetail']);
    Route::put('/staff/my-tuitions/{id}', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionUpdate']);
    Route::post('/staff/my-tuitions/{id}/call', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionCall']);
    Route::post('/staff/my-tuitions/{id}/status', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionStatus']);
    Route::post('/staff/my-tuitions/{id}/approve', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionApprove']);
    Route::post('/staff/my-tuitions/{id}/assign-teacher', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionAssignTeacher']);
    Route::post('/staff/my-tuitions/{id}/note', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionNote']);
    Route::post('/staff/my-tuitions/{id}/cancel-request', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionCancelRequest']);
    Route::post('/staff/my-tuitions/{id}/move', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionMove']);
    // Manage side: assignments (creating one auto-sets the lead Booked).
    // GET /staff/assignments/cancellations MUST come before
    // GET /staff/assignments/{id}, or 'cancellations' would be captured
    // as {id}. Views: ?view=all|mine|complete|cancelled|reports.
    Route::get('/staff/assignments', [\App\Http\Controllers\Api\StaffController::class, 'assignments']);
    Route::post('/staff/assignments', [\App\Http\Controllers\Api\StaffController::class, 'createAssignment']);
    Route::get('/staff/assignments/cancellations', [\App\Http\Controllers\Api\StaffController::class, 'assignmentCancellations']);
    Route::get('/staff/assignments/{id}', [\App\Http\Controllers\Api\StaffController::class, 'assignmentDetail']);
    Route::put('/staff/assignments/{id}', [\App\Http\Controllers\Api\StaffController::class, 'updateAssignment']);
    Route::delete('/staff/assignments/{id}', [\App\Http\Controllers\Api\StaffController::class, 'deleteAssignment']);
    Route::post('/staff/assignments/{id}/comments', [\App\Http\Controllers\Api\StaffController::class, 'addAssignmentComment']);
    Route::delete('/staff/assignments/{id}/comments/{commentId}', [\App\Http\Controllers\Api\StaffController::class, 'deleteAssignmentComment']);
    // Assignment recordings (PBX, via teacher_call_logs for the
    // assignment's tuition) + masked Issabel calls to its teacher /
    // guardian. Audio itself streams from the existing signed
    // GET /staff/call-logs/{id}/recording?src=manage route, issued as
    // recording_url per row by the recordings endpoint.
    Route::get('/staff/assignments/{id}/recordings', [\App\Http\Controllers\Api\StaffController::class, 'assignmentRecordings']);
    Route::post('/staff/assignments/{id}/call-teacher', [\App\Http\Controllers\Api\StaffController::class, 'callAssignmentTeacher']);
    Route::post('/staff/assignments/{id}/call-guardian', [\App\Http\Controllers\Api\StaffController::class, 'callAssignmentGuardian']);
    // Cancellation decisions — admin only (the controller returns 403
    // for Manage agents and Call staff).
    Route::post('/staff/assignments/{id}/cancellation/approve', [\App\Http\Controllers\Api\StaffController::class, 'approveCancellation']);
    Route::post('/staff/assignments/{id}/cancellation/reject', [\App\Http\Controllers\Api\StaffController::class, 'rejectCancellation']);
    Route::get('/staff/tuitions',    [\App\Http\Controllers\Api\StaffController::class, 'tuitions']);
    Route::post('/staff/tuitions',    [\App\Http\Controllers\Api\StaffController::class, 'createTuition']);
    Route::put('/staff/tuitions/{id}', [\App\Http\Controllers\Api\StaffController::class, 'updateTuition']);
    Route::delete('/staff/tuitions/{id}', [\App\Http\Controllers\Api\StaffController::class, 'deleteTuition']);
    // Bulk actions + CSV upload (website TuitionController parity).
    // These POSTs must stay literal paths — no {id} route captures them.
    Route::post('/staff/tuitions/bulk-delete', [\App\Http\Controllers\Api\StaffController::class, 'bulkDeleteTuitions']);
    Route::post('/staff/tuitions/bulk-status', [\App\Http\Controllers\Api\StaffController::class, 'bulkStatusTuitions']);
    Route::post('/staff/tuitions/upload', [\App\Http\Controllers\Api\StaffController::class, 'uploadTuitionsCsv']);
    // Manual SMS to the guardian (number resolved server-side; needs
    // SMS_GATEWAY_URL in .env or it answers 503 — see the controller).
    Route::post('/staff/tuitions/{id}/manual-sms', [\App\Http\Controllers\Api\StaffController::class, 'manualSms']);
    // Tuition-level pending-cancellation decisions — admin only
    // (the controller returns 403 for agents / Call staff).
    Route::post('/staff/tuitions/{id}/cancellation/approve', [\App\Http\Controllers\Api\StaffController::class, 'approveTuitionCancellation']);
    Route::post('/staff/tuitions/{id}/cancellation/reset', [\App\Http\Controllers\Api\StaffController::class, 'resetTuitionToAvailable']);
    Route::get('/staff/teachers',    [\App\Http\Controllers\Api\StaffController::class, 'teachers']);
    Route::post('/staff/teachers',    [\App\Http\Controllers\Api\StaffController::class, 'createTeacher']);
    // GET /staff/teachers/export MUST come before GET /staff/teachers/{id},
    // or 'export' would be captured as {id}.
    Route::get('/staff/teachers/export', [\App\Http\Controllers\Api\StaffController::class, 'exportTeachers']);
    Route::get('/staff/teachers/{id}', [\App\Http\Controllers\Api\StaffController::class, 'teacherDetail']);
    Route::put('/staff/teachers/{id}', [\App\Http\Controllers\Api\StaffController::class, 'updateTeacher']);
    Route::delete('/staff/teachers/{id}', [\App\Http\Controllers\Api\StaffController::class, 'deleteTeacher']);
    Route::get('/staff/teachers/{id}/cv', [\App\Http\Controllers\Api\StaffController::class, 'teacherCv']);
    Route::get('/staff/call-logs',   [\App\Http\Controllers\Api\StaffController::class, 'callLogs']);
    Route::get('/staff/my-calls/stats', [\App\Http\Controllers\Api\StaffController::class, 'myCallsStats']);
    Route::get('/staff/demos',       [\App\Http\Controllers\Api\StaffController::class, 'demos']);
    // Staff schedules a demo (same demo_schedules table as the teacher
    // POST /demo/schedule flow).
    Route::post('/staff/demos',       [\App\Http\Controllers\Api\StaffController::class, 'scheduleDemo']);
    // Teacher check-ins synced from the app (Fix 1, staff side): server-
    // computed genuine-visit flag per row. ?demo_id=… / ?tuition_id=…
    Route::get('/staff/check-ins',   [\App\Http\Controllers\Api\StaffController::class, 'checkIns']);
    Route::get('/staff/guardian-requests', [\App\Http\Controllers\Api\StaffController::class, 'guardianRequests']);
    Route::post('/staff/guardian-requests/{id}/approve', [\App\Http\Controllers\Api\StaffController::class, 'guardianRequestApprove']);
    Route::post('/staff/guardian-requests/{id}/reject', [\App\Http\Controllers\Api\StaffController::class, 'guardianRequestReject']);
    Route::post('/staff/guardian-requests/{id}/assign-teacher', [\App\Http\Controllers\Api\StaffController::class, 'guardianRequestAssignTeacher']);
    // Unified requests queue (tutor + guardian-number requests).
    Route::get('/staff/requests', [\App\Http\Controllers\Api\StaffController::class, 'requests']);
    Route::post('/staff/requests/{id}/approve', [\App\Http\Controllers\Api\StaffController::class, 'requestApprove']);
    Route::post('/staff/requests/{id}/reject', [\App\Http\Controllers\Api\StaffController::class, 'requestReject']);
    Route::delete('/staff/requests/{id}', [\App\Http\Controllers\Api\StaffController::class, 'requestDelete']);
    // Staff notifications inbox (real staff_notifications rows only).
    // GET /staff/notifications/unread-count MUST come before the
    // POST /staff/notifications/{id}/read route is read as a GET —
    // they are different methods, but keep the order explicit anyway.
    Route::get('/staff/notifications', [\App\Http\Controllers\Api\StaffController::class, 'notifications']);
    Route::get('/staff/notifications/unread-count', [\App\Http\Controllers\Api\StaffController::class, 'notificationsUnreadCount']);
    Route::post('/staff/notifications/{id}/read', [\App\Http\Controllers\Api\StaffController::class, 'notificationRead']);
    // Transactions (probed tables only — empty honest list when none exist).
    Route::get('/staff/transactions', [\App\Http\Controllers\Api\StaffController::class, 'transactions']);
    Route::get('/staff/transactions/receipts', [\App\Http\Controllers\Api\StaffController::class, 'transactionReceipts']);
    Route::get('/staff/transactions/office-costs', [\App\Http\Controllers\Api\StaffController::class, 'transactionOfficeCosts']);
    Route::post('/staff/transactions', [\App\Http\Controllers\Api\StaffController::class, 'createTransaction']);
    // Areas (website Area model; columns probed — see the controller).
    Route::get('/staff/areas', [\App\Http\Controllers\Api\StaffController::class, 'areas']);
    Route::post('/staff/areas', [\App\Http\Controllers\Api\StaffController::class, 'createArea']);
    Route::delete('/staff/areas/{id}', [\App\Http\Controllers\Api\StaffController::class, 'deleteArea']);
    // Notify one teacher (writes their teacher_notifications inbox row).
    Route::post('/staff/teachers/{id}/notify', [\App\Http\Controllers\Api\StaffController::class, 'notifyTeacher']);
    // Settings: office WhatsApp numbers (settings table probed).
    Route::get('/staff/settings', [\App\Http\Controllers\Api\StaffController::class, 'settings']);
    Route::put('/staff/settings', [\App\Http\Controllers\Api\StaffController::class, 'updateSettings']);
});
