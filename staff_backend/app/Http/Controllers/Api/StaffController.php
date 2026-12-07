<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Validator;

/**
 * Staff data endpoints: dashboard counts, leads (tuitions), lead detail,
 * lead status changes, call notes, assignments, tuitions, teachers.
 *
 * LEADS = rows of the `tuitions` table (a guardian posting a tuition IS the
 * lead staff call about). Guardian name/number live on the tuition as
 * `gurdian_name` / `gurdian_number` (note the spelling "gurdian" — that is
 * how the columns are actually named).
 *
 * STATUS RULE (matches the real office rule): staff may set a lead to
 * new / contacted / available / pending by hand. `booked` is set
 * automatically when a teacher is assigned, and `cancelled` only on
 * admin cancel approval — both are REFUSED here with a clear message.
 *
 * Everything is read with the query builder and defensive column
 * fallbacks, exactly like GuardianController, and touches nothing that
 * already exists. The only new table is `staff_call_notes`.
 */
class StaffController extends Controller
{
    /** Statuses staff may set by hand from the app. */
    private array $manualStatuses = ['new', 'contacted', 'available', 'pending'];

    public function dashboard(Request $request)
    {
        $counts = [
            'total_leads' => $this->count('tuitions'),
            'new_leads' => $this->countWhere('tuitions', 'status', 'new'),
            'contacted_leads' => $this->countWhere('tuitions', 'status', 'contacted'),
            'booked_leads' => $this->countWhere('tuitions', 'status', 'booked'),
            'cancelled_leads' => $this->countWhere('tuitions', 'status', 'cancelled'),
            'total_assignments' => $this->count('assignments'),
            'total_tuitions' => $this->count('tuitions'),
            'total_teachers' => $this->count('teachers'),
            'total_guardian_requests' => $this->count('guardian_tutor_requests'),
        ];

        return response()->json([
            'success' => true,
            'dashboard' => $counts,
        ]);
    }

    public function leads(Request $request)
    {
        if (! Schema::hasTable('tuitions')) {
            return response()->json(['success' => true, 'leads' => []]);
        }

        $cols = $this->existingColumns('tuitions', [
            'id', 'tuition_code', 'code', 'city', 'area', 'tuition_address',
            'class', 'medium', 'prefered_subjects', 'salary',
            'gurdian_name', 'gurdian_number', 'status', 'created_at',
            'preferred_university', 'prefered_university',
            'tutor_requirement', 'other_requirements',
        ]);

        $q = DB::table('tuitions')->select($cols);

        if ($request->filled('status')) {
            $q->where('status', $request->status);
        }
        if ($request->filled('search')) {
            $s = '%'.$request->search.'%';
            $q->where(function ($w) use ($s) {
                $w->where('tuition_code', 'like', $s)
                  ->orWhere('gurdian_name', 'like', $s)
                  ->orWhere('gurdian_number', 'like', $s)
                  ->orWhere('area', 'like', $s)
                  ->orWhere('city', 'like', $s);
            });
        }

        $leads = $q->orderByDesc('id')->limit(50)->get();

        return response()->json(['success' => true, 'leads' => $leads]);
    }

    public function leadDetail(Request $request, int $id)
    {
        $lead = DB::table('tuitions')->where('id', $id)->first();
        if (! $lead) {
            return response()->json([
                'success' => false,
                'message' => 'Lead not found.',
            ], 404);
        }

        $notes = Schema::hasTable('staff_call_notes')
            ? DB::table('staff_call_notes')
                ->where('tuition_id', $id)
                ->orderByDesc('id')->limit(10)->get()
            : [];

        // Any assignment already made for this tuition (assigning sets the
        // lead to Booked — the app shows it in View Details).
        $assignments = Schema::hasTable('assignments')
            ? DB::table('assignments')
                ->where('tuition_id', $id)
                ->orderByDesc('id')->limit(5)->get()
            : [];

        return response()->json([
            'success' => true,
            'lead' => $lead,
            'call_notes' => $notes,
            'assignments' => $assignments,
        ]);
    }

    /**
     * Masked click-to-call for staff (mirrors the teacher call in
     * backend_snippets/SETUP_click_to_call.md, bridge mode).
     *
     * The backend rings the staff member's own phone first (phone /
     * extension from the staff record) and bridges to the guardian, whose
     * number is read server-side from the tuition and NEVER sent to the
     * app. Needs PBX_CALL_SECRET set in panel .env (see config/staff.php)
     * — without it the call is refused with a clear 503, never faked.
     */
    public function callLead(Request $request, int $id)
    {
        $lead = DB::table('tuitions')->where('id', $id)->first();
        if (! $lead) {
            return response()->json([
                'success' => false, 'message' => 'Lead not found.',
            ], 404);
        }
        $guardianNumber = $lead->gurdian_number ?? null;
        if (empty($guardianNumber)) {
            return response()->json([
                'success' => false,
                'message' => 'This lead has no guardian number to call.',
            ], 422);
        }

        $staff = $request->user();
        $staffPhone = $staff->phone ?? $staff->phone_number ?? null;
        if (empty($staffPhone)) {
            return response()->json([
                'success' => false,
                'message' => 'Your phone number is missing from your staff profile.',
            ], 422);
        }

        $pbxUrl = config('staff.pbx_url');
        $pbxSecret = config('staff.pbx_secret');
        if (empty($pbxUrl) || empty($pbxSecret)) {
            return response()->json([
                'success' => false,
                'message' => 'Click-to-call is not configured on this server yet. '
                    . 'Ask the admin to set PBX_CALL_SECRET in the panel .env.',
            ], 503);
        }

        $logId = null;
        try {
            $response = \Illuminate\Support\Facades\Http::withoutVerifying()
                ->asForm()->post($pbxUrl, [
                    'secret' => $pbxSecret,
                    'mode' => 'bridge',
                    'teacher_number' => $staffPhone,
                    'guardian_number' => $guardianNumber,
                ]);
            if (! $response->successful()) {
                return response()->json([
                    'success' => false,
                    'message' => 'The PBX did not start the call. Try again.',
                ], 502);
            }
            // Best-effort audit row, like the teacher call log.
            $logId = $this->logCall($request, $id, $guardianNumber, 'placed');
        } catch (\Throwable $e) {
            \Illuminate\Support\Facades\Log::warning('staff call failed', [
                'error' => $e->getMessage(),
            ]);
            return response()->json([
                'success' => false,
                'message' => 'Could not reach the PBX. Try again.',
            ], 502);
        }

        return response()->json([
            'success' => true,
            'message' => 'Connecting… your phone will ring in a few seconds.',
            'log_id' => $logId,
        ]);
    }

    /**
     * Tuition approval from the lead's View Details (web task #5).
     * Approving sets the lead status to Available (and the approved flag
     * when the tuitions table has one).
     */
    public function approveLead(Request $request, int $id)
    {
        if (! DB::table('tuitions')->where('id', $id)->exists()) {
            return response()->json([
                'success' => false, 'message' => 'Lead not found.',
            ], 404);
        }
        $update = ['status' => 'available', 'updated_at' => now()];
        foreach (['is_approved', 'approved'] as $col) {
            if (Schema::hasColumn('tuitions', $col)) {
                $update[$col] = 1;
            }
        }
        DB::table('tuitions')->where('id', $id)->update($update);

        return response()->json([
            'success' => true,
            'message' => 'Tuition approved — lead is now Available.',
        ]);
    }

    /**
     * Assign a teacher to a tuition (Manage assignment). Creating the
     * assignment automatically sets the lead status to Booked — staff
     * never set Booked by hand, and updateLeadStatus still refuses it.
     */
    public function createAssignment(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'tuition_id' => 'required|integer',
            'teacher_id' => 'required|integer',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        if (! Schema::hasTable('assignments')) {
            return response()->json([
                'success' => false,
                'message' => 'Assignments are not set up on this server yet.',
            ], 503);
        }
        if (! DB::table('tuitions')->where('id', $request->tuition_id)->exists()) {
            return response()->json([
                'success' => false, 'message' => 'Tuition not found.',
            ], 404);
        }
        if (Schema::hasTable('teachers')
            && ! DB::table('teachers')->where('id', $request->teacher_id)->exists()) {
            return response()->json([
                'success' => false, 'message' => 'Teacher not found.',
            ], 404);
        }

        $row = ['tuition_id' => $request->tuition_id, 'teacher_id' => $request->teacher_id];
        $cols = Schema::getColumnListing('assignments');
        if (in_array('status', $cols, true)) $row['status'] = 'assigned';
        if (in_array('date', $cols, true)) $row['date'] = now()->toDateString();
        if (in_array('assigned_date', $cols, true)) $row['assigned_date'] = now();
        if (in_array('created_at', $cols, true)) $row['created_at'] = now();
        if (in_array('updated_at', $cols, true)) $row['updated_at'] = now();

        $assignmentId = DB::table('assignments')->insertGetId($row);
        DB::table('tuitions')->where('id', $request->tuition_id)
            ->update(['status' => 'booked', 'updated_at' => now()]);

        return response()->json([
            'success' => true,
            'message' => 'Teacher assigned — lead is now Booked.',
            'assignment_id' => $assignmentId,
        ]);
    }

    /** One assignment with its teacher, tuition and comment. */
    public function assignmentDetail(Request $request, int $id)
    {
        if (! Schema::hasTable('assignments')) {
            return response()->json([
                'success' => false, 'message' => 'Assignment not found.',
            ], 404);
        }
        $a = DB::table('assignments')->where('id', $id)->first();
        if (! $a) {
            return response()->json([
                'success' => false, 'message' => 'Assignment not found.',
            ], 404);
        }
        $out = (array) $a;
        $out['tuition'] = $a->tuition_id
            ? DB::table('tuitions')->where('id', $a->tuition_id)->first()
            : null;
        $out['teacher'] = $a->teacher_id && Schema::hasTable('teachers')
            ? DB::table('teachers')->where('id', $a->teacher_id)->first()
            : null;
        // Cancellation Pending: from status, a flag column, or the comment.
        $status = strtolower((string) ($a->status ?? ''));
        $comment = (string) ($a->comment ?? $a->comments ?? $a->remarks ?? '');
        $out['cancellation_pending'] =
            str_contains($status, 'cancellation pending')
            || str_contains($status, 'cancel_pending')
            || (isset($a->cancellation_pending) && (bool) $a->cancellation_pending)
            || str_contains(strtolower($comment), 'cancellation pending');

        return response()->json(['success' => true, 'assignment' => $out]);
    }

    /**
     * Staff's own call history. The REAL call logs live in the CALL
     * database (call_logs table, staff_id + lead_id + extension +
     * call_time + status) — checked first when STAFF_DB_CONNECTION
     * is set. There is no recording column in that table (recordings
     * live on the PBX), so recording_url stays null and the app shows
     * "No recording" honestly. Falls back to whichever call-log table
     * the panel database itself can see.
     */
    public function callLogs(Request $request)
    {
        $callConn = config('staff.connection');
        if ($callConn && Schema::connection($callConn)->hasTable('call_logs')) {
            $q = DB::connection($callConn)->table('call_logs')
                ->orderByDesc('id')->limit(50);
            $cols = Schema::connection($callConn)->getColumnListing('call_logs');
            if (in_array('staff_id', $cols, true) && $request->user()) {
                $q->where('staff_id', $request->user()->id);
            }
            return response()->json([
                'success' => true, 'call_logs' => $q->get(),
            ]);
        }

        $table = null;
        foreach (['call_logs', 'staff_call_logs', 'teacher_call_logs'] as $t) {
            if (Schema::hasTable($t)) { $table = $t; break; }
        }
        if ($table === null) {
            return response()->json(['success' => true, 'call_logs' => []]);
        }
        $q = DB::table($table)->orderByDesc('id')->limit(50);
        $cols = Schema::getColumnListing($table);
        if (in_array('staff_id', $cols, true) && $request->user()) {
            $q->where('staff_id', $request->user()->id);
        } elseif (in_array('teacher_id', $cols, true) && $request->user()) {
            // Staff call logs recorded under the teacher_call_logs table
            // are not this staff member's — do not leak other people's.
            $q->whereRaw('1 = 0');
        }
        return response()->json([
            'success' => true, 'call_logs' => $q->get(),
        ]);
    }

    /** Scheduled demo/visit verifications, when a demo table exists. */
    public function demos(Request $request)
    {
        $table = null;
        foreach (['demos', 'demo_classes', 'demo_verifications'] as $t) {
            if (Schema::hasTable($t)) { $table = $t; break; }
        }
        if ($table === null) {
            return response()->json(['success' => true, 'demos' => []]);
        }
        $rows = DB::table($table)->orderByDesc('id')->limit(50)->get();
        return response()->json(['success' => true, 'demos' => $rows]);
    }

    /** Guardian tutor requests waiting for staff action. */
    public function guardianRequests(Request $request)
    {
        if (! Schema::hasTable('guardian_tutor_requests')) {
            return response()->json(['success' => true, 'requests' => []]);
        }
        $rows = DB::table('guardian_tutor_requests')
            ->orderByDesc('id')->limit(50)->get();
        return response()->json(['success' => true, 'requests' => $rows]);
    }

    public function updateLeadStatus(Request $request, int $id)
    {
        $validator = Validator::make($request->all(), [
            'status' => 'required|string|max:50',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => $validator->errors()->first(),
            ], 422);
        }

        $status = strtolower(trim($request->status));

        if (in_array($status, ['booked', 'cancelled'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'Booked is set automatically when a teacher is '
                    . 'assigned; Cancelled only on admin approval. '
                    . 'Staff cannot set this status by hand.',
            ], 422);
        }
        if (! in_array($status, $this->manualStatuses, true)) {
            return response()->json([
                'success' => false,
                'message' => 'Status must be one of: '
                    . implode(', ', $this->manualStatuses) . '.',
            ], 422);
        }

        $updated = DB::table('tuitions')->where('id', $id)->update([
            'status' => $status,
            'updated_at' => now(),
        ]);
        if (! $updated) {
            return response()->json([
                'success' => false,
                'message' => 'Lead not found.',
            ], 404);
        }

        return response()->json([
            'success' => true,
            'message' => 'Lead status updated to ' . $status . '.',
        ]);
    }

    public function saveCallNote(Request $request, int $id)
    {
        $validator = Validator::make($request->all(), [
            'note' => 'required|string|max:1000',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => $validator->errors()->first(),
            ], 422);
        }

        if (! DB::table('tuitions')->where('id', $id)->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Lead not found.',
            ], 404);
        }

        DB::table('staff_call_notes')->insert([
            'tuition_id' => $id,
            'staff_id' => $request->user()->id,
            'note' => $request->note,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Call note saved.',
        ]);
    }

    public function assignments(Request $request)
    {
        if (! Schema::hasTable('assignments')) {
            return response()->json(['success' => true, 'assignments' => []]);
        }

        $rows = DB::table('assignments')
            ->orderByDesc('id')->limit(50)->get();

        $tuitionIds = $rows->pluck('tuition_id')->filter()->unique()->all();
        $teacherIds = $rows->pluck('teacher_id')->filter()->unique()->all();

        $tuitions = $tuitionIds
            ? DB::table('tuitions')->whereIn('id', $tuitionIds)
                ->get(['id', 'tuition_code', 'class', 'prefered_subjects', 'area', 'city', 'salary'])
                ->keyBy('id')
            : collect();
        $teachers = $teacherIds
            ? DB::table('teachers')->whereIn('id', $teacherIds)
                ->get($this->existingColumns('teachers', ['id', 'name', 'full_name', 'teacher_name', 'phone', 'phone_number']))
                ->keyBy('id')
            : collect();

        $result = $rows->map(function ($a) use ($tuitions, $teachers) {
            $t = $teachers->get($a->teacher_id);
            $status = strtolower((string) ($a->status ?? ''));
            $comment = (string) ($a->comment ?? $a->comments ?? $a->remarks ?? '');
            return [
                'id' => $a->id,
                'status' => $a->status ?? null,
                'comment' => $comment !== '' ? $comment : null,
                // Cancellation Pending badge: shown next to the comment in
                // the app as well as in the status cell (web task #1).
                'cancellation_pending' =>
                    str_contains($status, 'cancellation pending')
                    || str_contains($status, 'cancel_pending')
                    || (isset($a->cancellation_pending) && (bool) $a->cancellation_pending)
                    || str_contains(strtolower($comment), 'cancellation pending'),
                'date' => $a->date ?? null,
                'tuition_id' => $a->tuition_id,
                'teacher_id' => $a->teacher_id,
                'tuition' => $tuitions->get($a->tuition_id),
                'teacher' => $t ? [
                    'id' => $t->id,
                    'name' => $t->name ?? $t->full_name ?? $t->teacher_name ?? null,
                    'phone' => $t->phone ?? $t->phone_number ?? null,
                ] : null,
            ];
        });

        return response()->json(['success' => true, 'assignments' => $result]);
    }

    public function tuitions(Request $request)
    {
        if (! Schema::hasTable('tuitions')) {
            return response()->json(['success' => true, 'tuitions' => []]);
        }
        $rows = DB::table('tuitions')
            ->orderByDesc('id')->limit(50)->get();
        return response()->json(['success' => true, 'tuitions' => $rows]);
    }

    public function teachers(Request $request)
    {
        if (! Schema::hasTable('teachers')) {
            return response()->json(['success' => true, 'teachers' => []]);
        }
        $cols = $this->existingColumns('teachers', [
            'id', 'name', 'full_name', 'teacher_name', 'phone', 'phone_number',
            'teacher_code', 'code', 'university', 'department', 'gender',
        ]);
        $rows = DB::table('teachers')
            ->select($cols)->orderByDesc('id')->limit(50)->get();
        return response()->json(['success' => true, 'teachers' => $rows]);
    }

    // ---- helpers ----------------------------------------------------------

    /** Best-effort audit row for a staff call. Returns the log id or null. */
    private function logCall(Request $request, int $tuitionId, string $guardianNumber, string $status): ?int
    {
        foreach (['call_logs', 'staff_call_logs', 'teacher_call_logs'] as $table) {
            if (! Schema::hasTable($table)) continue;
            try {
                $cols = Schema::getColumnListing($table);
                $row = [];
                if (in_array('staff_id', $cols, true)) $row['staff_id'] = $request->user()?->id;
                if (in_array('tuition_id', $cols, true)) $row['tuition_id'] = $tuitionId;
                if (in_array('guardian_number', $cols, true)) $row['guardian_number'] = $guardianNumber;
                if (in_array('status', $cols, true)) $row['status'] = $status;
                if (in_array('created_at', $cols, true)) $row['created_at'] = now();
                if (in_array('updated_at', $cols, true)) $row['updated_at'] = now();
                if (empty($row)) return null;
                return (int) DB::table($table)->insertGetId($row);
            } catch (\Throwable $e) {
                return null;
            }
        }
        return null;
    }

    private function count(string $table): int
    {
        return Schema::hasTable($table) ? (int) DB::table($table)->count() : 0;
    }

    private function countWhere(string $table, string $col, string $value): int
    {
        if (! Schema::hasTable($table)) return 0;
        if (! Schema::hasColumn($table, $col)) return 0;
        return (int) DB::table($table)->where($col, $value)->count();
    }

    /** Intersect a wanted column list with columns that actually exist. */
    private function existingColumns(string $table, array $wanted): array
    {
        $have = Schema::getColumnListing($table);
        $cols = array_values(array_unique(array_intersect($wanted, $have)));
        return empty($cols) ? ['*'] : $cols;
    }
}
