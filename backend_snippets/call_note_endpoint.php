<?php
// ============================================================================
// TEACHER APP — post-call NOTE feature (mirrors the website feature)
//
// Two backend changes are needed so the Flutter app can save a note after a
// masked "Call Guardian":
//
//   1) The existing call() endpoint must RETURN the new call-log id (`log_id`)
//      so the app knows which row to attach the note to.
//   2) A new authenticated endpoint saves the note against that log id.
//
// This paste goes into the PANEL app (panel.bdtuition.com — the API backend
// the Flutter app talks to, NOT the manage/admin panel).
//
// Adjust parts marked  // <-- CHECK  to your real table/column names.
// ============================================================================


// ----------------------------------------------------------------------------
// STEP 0 — migration: NOT NEEDED.
//
// Verified on the server (2026-08-24): `teacher_call_logs` already has the
// `note` column. Columns are:
//   id, teacher_id, assignment_id, tuition_id, guardian_number, status,
//   pbx_response, note, created_at
// There is NO `updated_at` column — so never write to it (query builder does
// not auto-manage timestamps and would throw "Column not found").
// ----------------------------------------------------------------------------


// ----------------------------------------------------------------------------
// STEP 1 — make guardianCall() return `log_id`.
//
// The app's call route is:
//   Route::post('/guardians/{assignmentId}/call',
//       [ApiTeacherController::class, 'guardianCall']);   (routes/api.php)
//
// So edit ApiTeacherController@guardianCall. If it ALREADY inserts a row into
// teacher_call_logs, just switch that insert() to insertGetId() and add
// `log_id` to the JSON it returns. If it inserts elsewhere, mirror the block
// below. Everything above it (PBX bridge request + the security gate) stays
// exactly as-is.
// ----------------------------------------------------------------------------

    // ... after the PBX call succeeds ...

    $logId = null;
    try {
        $logId = DB::table('teacher_call_logs')->insertGetId([
            'teacher_id'      => $teacher->id,
            'assignment_id'   => $assignmentId,
            'tuition_id'      => $row->tuition_id ?? null,        // <-- CHECK you select tuition_id in the lookup
            'guardian_number' => $row->guardian_number,
            'status'          => 'placed',
            'pbx_response'    => $response->body(),
            'note'            => null,
            'created_at'      => now(),
            // NO 'updated_at' — column does not exist on teacher_call_logs.
        ]);
    } catch (\Throwable $e) {
        // Don't fail the call over the audit row.
        \Log::warning('call log insert failed', ['error' => $e->getMessage()]);
    }

    return response()->json([
        'success' => true,
        'message' => 'Connecting… your phone will ring in a few seconds.',
        'log_id'  => $logId,   // <-- the app shows the note popup only when this is present
    ]);


// ----------------------------------------------------------------------------
// STEP 2 — the saveNote endpoint.
//
// Route (routes/api.php, inside the SAME auth:sanctum group as the call route
// on line ~48). The app posts to `/api/call-logs/{logId}/note`, so add:
//
//     Route::post('/call-logs/{logId}/note',
//         [ApiTeacherController::class, 'saveCallNote']);
//
// Put the saveCallNote() method below into the SAME controller that already
// has guardianCall():  app/Http/Controllers/Api/ApiTeacherController.php
// (No `/teacher` prefix — the app's ApiConfig.callNote() builds
//  '/call-logs/{logId}/note' to match the existing '/guardians/...' style.)
// ----------------------------------------------------------------------------

/**
 * POST /api/call-logs/{logId}/note
 *
 * Saves the teacher's optional note against one of THEIR OWN call logs. The
 * teacher_id match is the security gate: a teacher can never write a note on
 * another teacher's call.
 */
public function saveCallNote(\Illuminate\Http\Request $request, $logId)
{
    $teacher = $request->user();
    if (!$teacher) {
        return response()->json(['success' => false, 'message' => 'Unauthorized.'], 401);
    }

    $validated = $request->validate([
        'note' => 'nullable|string|max:1000',
    ]);

    // Only update a row that belongs to this teacher. affected == 0 means the
    // log id was wrong OR it isn't theirs — either way, a 404 is the safe reply
    // (don't reveal that the log exists for someone else).
    $affected = DB::table('teacher_call_logs')
        ->where('id', $logId)
        ->where('teacher_id', $teacher->id)
        ->update([
            'note' => $validated['note'] ?? null,
            // NO 'updated_at' — column does not exist on teacher_call_logs.
        ]);

    if ($affected === 0) {
        return response()->json([
            'success' => false,
            'message' => 'Call log not found.',
        ], 404);
    }

    return response()->json([
        'success' => true,
        'message' => 'Note saved.',
    ]);
}

// ----------------------------------------------------------------------------
// App / API contract (for reference)
//   POST https://panel.bdtuition.com/api/call-logs/{logId}/note
//   Headers: Authorization: Bearer <token>, Accept: application/json
//   Body:    { "note": "Guardian confirmed the demo time." }
//   200:     { "success": true,  "message": "Note saved." }
//   401:     { "success": false, "message": "Unauthorized." }
//   404:     { "success": false, "message": "Call log not found." }
//   422:     { "message": "...", "errors": { "note": ["..."] } }
//
// Admin views the saved notes at manage.bdtuition.com/manage/call-logs.
// ----------------------------------------------------------------------------
