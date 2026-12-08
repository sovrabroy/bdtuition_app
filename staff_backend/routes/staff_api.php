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
use App\Http\Middleware\EnsureAppPermission;

// App Permissions (8 Dec 2026): every staff route below EXCEPT login,
// logout, GET profile and the signed recording URL carries
// ->middleware(EnsureAppPermission::class . ':app.<ability>') — the 33
// abilities in App\Support\AppPermissions (identical strings to the
// Manage side). A user without the ability gets 403 JSON:
// {"success":false,"message":"You do not have access to this feature.
// Ask the admin."} The middleware runs after auth:sanctum (group
// below), so the token user is already resolved. The recording URL is
// NOT gated here: it is a 30-minute signed link with no Sanctum user,
// issued only by the gated call-logs / recordings endpoints.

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
    Route::put('/staff/profile',  [\App\Http\Controllers\Api\StaffAuthController::class, 'updateProfile'])->middleware(EnsureAppPermission::class . ':app.profile_edit');
    Route::post('/staff/change-password', [\App\Http\Controllers\Api\StaffAuthController::class, 'changePassword'])->middleware(EnsureAppPermission::class . ':app.change_password');

    Route::get('/staff/dashboard',  [\App\Http\Controllers\Api\StaffController::class, 'dashboard'])->middleware(EnsureAppPermission::class . ':app.dashboard');
    Route::get('/staff/leads',      [\App\Http\Controllers\Api\StaffController::class, 'leads'])->middleware(EnsureAppPermission::class . ':app.call_leads');
    Route::get('/staff/leads/{id}', [\App\Http\Controllers\Api\StaffController::class, 'leadDetail'])->middleware(EnsureAppPermission::class . ':app.call_leads');
    Route::post('/staff/leads/{id}/status',    [\App\Http\Controllers\Api\StaffController::class, 'updateLeadStatus'])->middleware(EnsureAppPermission::class . ':app.my_tuition');
    Route::post('/staff/leads/{id}/call-note', [\App\Http\Controllers\Api\StaffController::class, 'saveCallNote'])->middleware(EnsureAppPermission::class . ':app.my_tuition');
    // Call side: masked click-to-call (Issabel bridge) + tuition approval.
    Route::post('/staff/leads/{id}/call',    [\App\Http\Controllers\Api\StaffController::class, 'callLead'])->middleware(EnsureAppPermission::class . ':app.call_guardian');
    Route::post('/staff/leads/{id}/approve', [\App\Http\Controllers\Api\StaffController::class, 'approveLead'])->middleware(EnsureAppPermission::class . ':app.approve');
    // Real Call-DB leads (mohaqtzn_call.leads) — separate from the
    // Manage tuitions above — plus masked calling for them.
    Route::get('/staff/call-leads',       [\App\Http\Controllers\Api\StaffController::class, 'callLeads'])->middleware(EnsureAppPermission::class . ':app.call_leads');
    Route::post('/staff/call-leads/{id}/call', [\App\Http\Controllers\Api\StaffController::class, 'callCallLead'])->middleware(EnsureAppPermission::class . ':app.call_guardian');
    // My Tuition — the logged-in CALL staff member's own leads
    // (leads.assigned_to = Call staff id; Manage logins are linked by
    // matching username). GET /staff/my-tuitions/folders MUST come
    // before GET /staff/my-tuitions/{id}, or 'folders' would be
    // captured as {id}.
    Route::get('/staff/my-tuitions', [\App\Http\Controllers\Api\StaffController::class, 'myTuitions'])->middleware(EnsureAppPermission::class . ':app.my_tuition');
    Route::get('/staff/my-tuitions/folders', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionFoldersList'])->middleware(EnsureAppPermission::class . ':app.my_tuition');
    Route::post('/staff/my-tuitions/folders', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionFolderCreate'])->middleware(EnsureAppPermission::class . ':app.my_tuition');
    Route::delete('/staff/my-tuitions/folders/{id}', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionFolderDelete'])->middleware(EnsureAppPermission::class . ':app.my_tuition');
    Route::get('/staff/my-tuitions/{id}', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionDetail'])->middleware(EnsureAppPermission::class . ':app.my_tuition');
    Route::put('/staff/my-tuitions/{id}', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionUpdate'])->middleware(EnsureAppPermission::class . ':app.my_tuition');
    Route::post('/staff/my-tuitions/{id}/call', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionCall'])->middleware(EnsureAppPermission::class . ':app.call_guardian');
    Route::post('/staff/my-tuitions/{id}/status', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionStatus'])->middleware(EnsureAppPermission::class . ':app.my_tuition');
    Route::post('/staff/my-tuitions/{id}/approve', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionApprove'])->middleware(EnsureAppPermission::class . ':app.approve');
    Route::post('/staff/my-tuitions/{id}/assign-teacher', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionAssignTeacher'])->middleware(EnsureAppPermission::class . ':app.assign_teacher');
    Route::post('/staff/my-tuitions/{id}/note', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionNote'])->middleware(EnsureAppPermission::class . ':app.my_tuition');
    Route::post('/staff/my-tuitions/{id}/cancel-request', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionCancelRequest'])->middleware(EnsureAppPermission::class . ':app.my_tuition');
    Route::post('/staff/my-tuitions/{id}/move', [\App\Http\Controllers\Api\StaffController::class, 'myTuitionMove'])->middleware(EnsureAppPermission::class . ':app.my_tuition');
    // Manage side: assignments (creating one auto-sets the lead Booked).
    // GET /staff/assignments/cancellations MUST come before
    // GET /staff/assignments/{id}, or 'cancellations' would be captured
    // as {id}. Views: ?view=all|mine|complete|cancelled|reports.
    Route::get('/staff/assignments', [\App\Http\Controllers\Api\StaffController::class, 'assignments'])->middleware(EnsureAppPermission::class . ':app.assignments');
    Route::post('/staff/assignments', [\App\Http\Controllers\Api\StaffController::class, 'createAssignment'])->middleware(EnsureAppPermission::class . ':app.assignment_create');
    Route::get('/staff/assignments/cancellations', [\App\Http\Controllers\Api\StaffController::class, 'assignmentCancellations'])->middleware(EnsureAppPermission::class . ':app.assignments');
    Route::get('/staff/assignments/{id}', [\App\Http\Controllers\Api\StaffController::class, 'assignmentDetail'])->middleware(EnsureAppPermission::class . ':app.assignments');
    Route::put('/staff/assignments/{id}', [\App\Http\Controllers\Api\StaffController::class, 'updateAssignment'])->middleware(EnsureAppPermission::class . ':app.assignment_edit');
    Route::delete('/staff/assignments/{id}', [\App\Http\Controllers\Api\StaffController::class, 'deleteAssignment'])->middleware(EnsureAppPermission::class . ':app.assignment_edit');
    Route::post('/staff/assignments/{id}/comments', [\App\Http\Controllers\Api\StaffController::class, 'addAssignmentComment'])->middleware(EnsureAppPermission::class . ':app.assignment_comment');
    Route::delete('/staff/assignments/{id}/comments/{commentId}', [\App\Http\Controllers\Api\StaffController::class, 'deleteAssignmentComment'])->middleware(EnsureAppPermission::class . ':app.assignment_comment');
    // Assignment recordings (PBX, via teacher_call_logs for the
    // assignment's tuition) + masked Issabel calls to its teacher /
    // guardian. Audio itself streams from the existing signed
    // GET /staff/call-logs/{id}/recording?src=manage route, issued as
    // recording_url per row by the recordings endpoint.
    Route::get('/staff/assignments/{id}/recordings', [\App\Http\Controllers\Api\StaffController::class, 'assignmentRecordings'])->middleware(EnsureAppPermission::class . ':app.recordings');
    Route::post('/staff/assignments/{id}/call-teacher', [\App\Http\Controllers\Api\StaffController::class, 'callAssignmentTeacher'])->middleware(EnsureAppPermission::class . ':app.call_guardian');
    Route::post('/staff/assignments/{id}/call-guardian', [\App\Http\Controllers\Api\StaffController::class, 'callAssignmentGuardian'])->middleware(EnsureAppPermission::class . ':app.call_guardian');
    // Cancellation decisions — admin only (the controller returns 403
    // for Manage agents and Call staff).
    Route::post('/staff/assignments/{id}/cancellation/approve', [\App\Http\Controllers\Api\StaffController::class, 'approveCancellation'])->middleware(EnsureAppPermission::class . ':app.cancellation_requests');
    Route::post('/staff/assignments/{id}/cancellation/reject', [\App\Http\Controllers\Api\StaffController::class, 'rejectCancellation'])->middleware(EnsureAppPermission::class . ':app.cancellation_requests');
    Route::get('/staff/tuitions',    [\App\Http\Controllers\Api\StaffController::class, 'tuitions'])->middleware(EnsureAppPermission::class . ':app.tuitions');
    Route::post('/staff/tuitions',    [\App\Http\Controllers\Api\StaffController::class, 'createTuition'])->middleware(EnsureAppPermission::class . ':app.tuition_create');
    Route::put('/staff/tuitions/{id}', [\App\Http\Controllers\Api\StaffController::class, 'updateTuition'])->middleware(EnsureAppPermission::class . ':app.tuition_edit');
    Route::delete('/staff/tuitions/{id}', [\App\Http\Controllers\Api\StaffController::class, 'deleteTuition'])->middleware(EnsureAppPermission::class . ':app.tuition_delete');
    // Bulk actions + CSV upload (website TuitionController parity).
    // These POSTs must stay literal paths — no {id} route captures them.
    Route::post('/staff/tuitions/bulk-delete', [\App\Http\Controllers\Api\StaffController::class, 'bulkDeleteTuitions'])->middleware(EnsureAppPermission::class . ':app.tuition_delete');
    Route::post('/staff/tuitions/bulk-status', [\App\Http\Controllers\Api\StaffController::class, 'bulkStatusTuitions'])->middleware(EnsureAppPermission::class . ':app.tuition_edit');
    Route::post('/staff/tuitions/upload', [\App\Http\Controllers\Api\StaffController::class, 'uploadTuitionsCsv'])->middleware(EnsureAppPermission::class . ':app.tuition_create');
    // Manual SMS to the guardian (number resolved server-side; needs
    // SMS_GATEWAY_URL in .env or it answers 503 — see the controller).
    Route::post('/staff/tuitions/{id}/manual-sms', [\App\Http\Controllers\Api\StaffController::class, 'manualSms'])->middleware(EnsureAppPermission::class . ':app.call_guardian');
    // Tuition-level pending-cancellation decisions — admin only
    // (the controller returns 403 for agents / Call staff).
    Route::post('/staff/tuitions/{id}/cancellation/approve', [\App\Http\Controllers\Api\StaffController::class, 'approveTuitionCancellation'])->middleware(EnsureAppPermission::class . ':app.cancellation_requests');
    Route::post('/staff/tuitions/{id}/cancellation/reset', [\App\Http\Controllers\Api\StaffController::class, 'resetTuitionToAvailable'])->middleware(EnsureAppPermission::class . ':app.cancellation_requests');
    Route::get('/staff/teachers',    [\App\Http\Controllers\Api\StaffController::class, 'teachers'])->middleware(EnsureAppPermission::class . ':app.teachers');
    Route::post('/staff/teachers',    [\App\Http\Controllers\Api\StaffController::class, 'createTeacher'])->middleware(EnsureAppPermission::class . ':app.teacher_create');
    // GET /staff/teachers/export MUST come before GET /staff/teachers/{id},
    // or 'export' would be captured as {id}.
    Route::get('/staff/teachers/export', [\App\Http\Controllers\Api\StaffController::class, 'exportTeachers'])->middleware(EnsureAppPermission::class . ':app.teacher_export');
    Route::get('/staff/teachers/{id}', [\App\Http\Controllers\Api\StaffController::class, 'teacherDetail'])->middleware(EnsureAppPermission::class . ':app.teachers');
    Route::put('/staff/teachers/{id}', [\App\Http\Controllers\Api\StaffController::class, 'updateTeacher'])->middleware(EnsureAppPermission::class . ':app.teacher_edit');
    Route::delete('/staff/teachers/{id}', [\App\Http\Controllers\Api\StaffController::class, 'deleteTeacher'])->middleware(EnsureAppPermission::class . ':app.teacher_delete');
    Route::get('/staff/teachers/{id}/cv', [\App\Http\Controllers\Api\StaffController::class, 'teacherCv'])->middleware(EnsureAppPermission::class . ':app.teachers');
    Route::get('/staff/call-logs',   [\App\Http\Controllers\Api\StaffController::class, 'callLogs'])->middleware(EnsureAppPermission::class . ':app.call_logs');
    Route::get('/staff/my-calls/stats', [\App\Http\Controllers\Api\StaffController::class, 'myCallsStats'])->middleware(EnsureAppPermission::class . ':app.call_logs');
    Route::get('/staff/demos',       [\App\Http\Controllers\Api\StaffController::class, 'demos'])->middleware(EnsureAppPermission::class . ':app.demos');
    // Staff schedules a demo (same demo_schedules table as the teacher
    // POST /demo/schedule flow).
    Route::post('/staff/demos',       [\App\Http\Controllers\Api\StaffController::class, 'scheduleDemo'])->middleware(EnsureAppPermission::class . ':app.demos');
    // Teacher check-ins synced from the app (Fix 1, staff side): server-
    // computed genuine-visit flag per row. ?demo_id=… / ?tuition_id=…
    Route::get('/staff/check-ins',   [\App\Http\Controllers\Api\StaffController::class, 'checkIns'])->middleware(EnsureAppPermission::class . ':app.call_logs');
    Route::get('/staff/guardian-requests', [\App\Http\Controllers\Api\StaffController::class, 'guardianRequests'])->middleware(EnsureAppPermission::class . ':app.guardian_requests');
    Route::post('/staff/guardian-requests/{id}/approve', [\App\Http\Controllers\Api\StaffController::class, 'guardianRequestApprove'])->middleware(EnsureAppPermission::class . ':app.guardian_requests');
    Route::post('/staff/guardian-requests/{id}/reject', [\App\Http\Controllers\Api\StaffController::class, 'guardianRequestReject'])->middleware(EnsureAppPermission::class . ':app.guardian_requests');
    Route::post('/staff/guardian-requests/{id}/assign-teacher', [\App\Http\Controllers\Api\StaffController::class, 'guardianRequestAssignTeacher'])->middleware(EnsureAppPermission::class . ':app.guardian_requests');
    // Unified requests queue (tutor + guardian-number requests).
    Route::get('/staff/requests', [\App\Http\Controllers\Api\StaffController::class, 'requests'])->middleware(EnsureAppPermission::class . ':app.tutor_requests');
    Route::post('/staff/requests/{id}/approve', [\App\Http\Controllers\Api\StaffController::class, 'requestApprove'])->middleware(EnsureAppPermission::class . ':app.tutor_requests');
    Route::post('/staff/requests/{id}/reject', [\App\Http\Controllers\Api\StaffController::class, 'requestReject'])->middleware(EnsureAppPermission::class . ':app.tutor_requests');
    Route::delete('/staff/requests/{id}', [\App\Http\Controllers\Api\StaffController::class, 'requestDelete'])->middleware(EnsureAppPermission::class . ':app.tutor_requests');
    // Staff notifications inbox (real staff_notifications rows only).
    // GET /staff/notifications/unread-count MUST come before the
    // POST /staff/notifications/{id}/read route is read as a GET —
    // they are different methods, but keep the order explicit anyway.
    Route::get('/staff/notifications', [\App\Http\Controllers\Api\StaffController::class, 'notifications'])->middleware(EnsureAppPermission::class . ':app.notifications');
    Route::get('/staff/notifications/unread-count', [\App\Http\Controllers\Api\StaffController::class, 'notificationsUnreadCount'])->middleware(EnsureAppPermission::class . ':app.notifications');
    Route::post('/staff/notifications/{id}/read', [\App\Http\Controllers\Api\StaffController::class, 'notificationRead'])->middleware(EnsureAppPermission::class . ':app.notifications');
    // Transactions (probed tables only — empty honest list when none exist).
    Route::get('/staff/transactions', [\App\Http\Controllers\Api\StaffController::class, 'transactions'])->middleware(EnsureAppPermission::class . ':app.transactions');
    Route::get('/staff/transactions/receipts', [\App\Http\Controllers\Api\StaffController::class, 'transactionReceipts'])->middleware(EnsureAppPermission::class . ':app.transactions');
    Route::get('/staff/transactions/office-costs', [\App\Http\Controllers\Api\StaffController::class, 'transactionOfficeCosts'])->middleware(EnsureAppPermission::class . ':app.transactions');
    Route::post('/staff/transactions', [\App\Http\Controllers\Api\StaffController::class, 'createTransaction'])->middleware(EnsureAppPermission::class . ':app.transaction_create');
    // Areas (website Area model; columns probed — see the controller).
    Route::get('/staff/areas', [\App\Http\Controllers\Api\StaffController::class, 'areas'])->middleware(EnsureAppPermission::class . ':app.areas');
    Route::post('/staff/areas', [\App\Http\Controllers\Api\StaffController::class, 'createArea'])->middleware(EnsureAppPermission::class . ':app.areas');
    Route::delete('/staff/areas/{id}', [\App\Http\Controllers\Api\StaffController::class, 'deleteArea'])->middleware(EnsureAppPermission::class . ':app.areas');
    // Notify one teacher (writes their teacher_notifications inbox row).
    Route::post('/staff/teachers/{id}/notify', [\App\Http\Controllers\Api\StaffController::class, 'notifyTeacher'])->middleware(EnsureAppPermission::class . ':app.teachers');
    // Settings: office WhatsApp numbers (settings table probed).
    Route::get('/staff/settings', [\App\Http\Controllers\Api\StaffController::class, 'settings'])->middleware(EnsureAppPermission::class . ':app.settings');
    Route::put('/staff/settings', [\App\Http\Controllers\Api\StaffController::class, 'updateSettings'])->middleware(EnsureAppPermission::class . ':app.settings');
});
