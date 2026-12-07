<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Api\StaffAuthController;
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

    /** Which staff group the token's user came from. */
    private function staffSource(Request $request): string
    {
        return StaffAuthController::sourceOf($request->user());
    }

    /** Display name for audit fields (booked_by / caller_name). */
    private function staffDisplayName(Request $request): string
    {
        $u = $request->user();
        return (string) ($u->name ?? $u->username ?? 'Staff');
    }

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
            // Both staff groups, so the app can show who is who.
            'total_manage_agents' => $this->count('agents'),
            'total_call_staff' => $this->countOnConnection(
                config('staff.connection'), config('staff.table', 'staff')
            ),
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
        // booked_by is NOT NULL on this table and the Manage website
        // always records who booked (agent name). Record the app staff
        // member the same way, whichever staff group they came from.
        $by = $this->staffDisplayName($request);
        if (in_array('booked_by', $cols, true)) $row['booked_by'] = $by;
        if (in_array('assignment_by', $cols, true)) $row['assignment_by'] = $by;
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
     * Staff's own call history — per staff group, because the two
     * groups' calls live in DIFFERENT tables and must never leak
     * across people:
     *
     * - Call staff: the CALL database `call_logs` table, filtered by
     *   that call user's id (staff_id). No recording column there
     *   (recordings live on the PBX), so recording_url stays null and
     *   the app shows "No recording" honestly.
     * - Manage Agent: the panel database `teacher_call_logs` table,
     *   filtered by caller_type='agent' AND caller_id = agent id —
     *   exactly how the Manage website's Staff Call Logs page scopes
     *   it. Extensions are shared between people (several agents use
     *   1112, 1113, …), so extension must NEVER be used as the filter.
     * - Manage Admin: all teacher_call_logs (the web admin sees all).
     */
    public function callLogs(Request $request)
    {
        $source = $this->staffSource($request);
        $user = $request->user();

        if ($source === 'manage_agent') {
            if (! Schema::hasTable('teacher_call_logs')) {
                return response()->json(['success' => true, 'call_logs' => []]);
            }
            $rows = DB::table('teacher_call_logs')
                ->where('caller_type', 'agent')
                ->where('caller_id', $user->id)
                ->orderByDesc('id')->limit(50)->get();
            return response()->json(['success' => true, 'call_logs' => $rows]);
        }

        if ($source === 'manage_admin') {
            if (! Schema::hasTable('teacher_call_logs')) {
                return response()->json(['success' => true, 'call_logs' => []]);
            }
            $rows = DB::table('teacher_call_logs')
                ->orderByDesc('id')->limit(50)->get();
            return response()->json(['success' => true, 'call_logs' => $rows]);
        }

        // Call staff — unchanged from the first deploy.
        $callConn = config('staff.connection');
        if ($callConn && Schema::connection($callConn)->hasTable('call_logs')) {
            $q = DB::connection($callConn)->table('call_logs')
                ->orderByDesc('id')->limit(50);
            $cols = Schema::connection($callConn)->getColumnListing('call_logs');
            if (in_array('staff_id', $cols, true) && $user) {
                $q->where('staff_id', $user->id);
            }
            return response()->json([
                'success' => true, 'call_logs' => $q->get(),
            ]);
        }

        return response()->json(['success' => true, 'call_logs' => []]);
    }

    /**
     * Scheduled demo/visit verifications (Fix 3).
     *
     * The real table is `demo_schedules` (with `demo_otps` for OTP status),
     * NOT the guessed `demos` / `demo_classes` / `demo_verifications` tables
     * the old code probed — that probe never matched, so this endpoint
     * always returned 0. Now demo_schedules is read first with defensive
     * column fallbacks (only columns that actually exist are selected), the
     * latest OTP status is joined from demo_otps when that table exists,
     * and per-demo check-in / genuine-visit counts are attached from
     * teacher_check_ins when it exists. The old tables are kept only as a
     * last-resort fallback.
     */
    public function demos(Request $request)
    {
        if (Schema::hasTable('demo_schedules')) {
            $cols = $this->existingColumns('demo_schedules', [
                'id', 'teacher_id', 'tutor_id', 'tuition_id', 'assignment_id',
                'scheduled_at', 'guardian_lat', 'guardian_lng',
                'teacher_lat', 'teacher_lng', 'status', 'otp_status',
                'notes', 'created_at', 'updated_at',
            ]);
            // Qualify with the table name: the demo_otps join below shares
            // column names (id, status, created_at), and unqualified picks
            // would fail MySQL with "Column 'id' in field list is ambiguous".
            $cols = array_map(
                fn ($c) => $c === '*' ? $c : 'demo_schedules.'.$c,
                $cols
            );
            $q = DB::table('demo_schedules')->select($cols);

            // Latest OTP status per demo (demo_otps.demo_schedule_id or
            // demo_id — whichever column the live table uses).
            if (Schema::hasTable('demo_otps')) {
                $otpCols = Schema::getColumnListing('demo_otps');
                $fk = in_array('demo_schedule_id', $otpCols, true)
                    ? 'demo_schedule_id'
                    : (in_array('demo_id', $otpCols, true) ? 'demo_id' : null);
                $statusCol = in_array('status', $otpCols, true) ? 'status' : null;
                if ($fk !== null && $statusCol !== null) {
                    $q->leftJoin(
                        DB::raw('(SELECT '.$fk.', MAX(id) AS max_id FROM demo_otps GROUP BY '.$fk.') latest_otp'),
                        'latest_otp.'.$fk, '=', 'demo_schedules.id'
                    )->leftJoin('demo_otps', 'demo_otps.id', '=', 'latest_otp.max_id')
                     ->addSelect('demo_otps.'.$statusCol.' as latest_otp_status');
                }
            }

            $rows = $q->orderByDesc('demo_schedules.id')->limit(100)->get();

            // Per-demo check-in counts (genuine = server-verified 200 m +
            // clean flags; see TeacherCheckIn::computeGenuine).
            $checkinStats = [];
            if (Schema::hasTable('teacher_check_ins')) {
                $stats = DB::table('teacher_check_ins')
                    ->selectRaw('demo_id, COUNT(*) as check_ins, SUM(is_genuine) as genuine_visits')
                    ->groupBy('demo_id')->get();
                foreach ($stats as $s) {
                    $checkinStats[(int) $s->demo_id] = $s;
                }
            }
            foreach ($rows as $row) {
                $st = $checkinStats[(int) $row->id] ?? null;
                $row->check_ins = $st ? (int) $st->check_ins : 0;
                $row->genuine_visits = $st ? (int) $st->genuine_visits : 0;
                $row->location_pinned = isset($row->guardian_lat)
                    && isset($row->guardian_lng)
                    && $row->guardian_lat !== null
                    && $row->guardian_lng !== null;
            }

            return response()->json([
                'success' => true,
                'demos' => $rows,
                'total' => count($rows),
            ]);
        }

        // Last resort: the old guessed tables (kept, never preferred).
        $table = null;
        foreach (['demos', 'demo_classes', 'demo_verifications'] as $t) {
            if (Schema::hasTable($t)) { $table = $t; break; }
        }
        if ($table === null) {
            return response()->json(['success' => true, 'demos' => [], 'total' => 0]);
        }
        $rows = DB::table($table)->orderByDesc('id')->limit(50)->get();
        return response()->json(['success' => true, 'demos' => $rows, 'total' => count($rows)]);
    }

    /**
     * Staff/admin list of teacher check-ins (Fix 1, staff side).
     *
     * GET /staff/check-ins?demo_id=…&tuition_id=… — rows of
     * teacher_check_ins, newest first. The genuine-visit verdict is
     * recomputed HERE on the server (clean flags + pinned guardian location
     * + server distance within 200 m), never trusted from the client, and
     * returned as `is_genuine` with a human `verification` label. Unpinned
     * demos come back as unverified_no_location — never auto-genuine.
     * Before the teacher_check_ins migration runs this returns an empty
     * list with `table_missing: true` instead of a 500.
     */
    public function checkIns(Request $request)
    {
        if (! Schema::hasTable('teacher_check_ins')) {
            return response()->json([
                'success' => true,
                'check_ins' => [],
                'total' => 0,
                'table_missing' => true,
                'message' => 'teacher_check_ins table not migrated yet.',
            ]);
        }

        $cols = $this->existingColumns('teacher_check_ins', [
            'id', 'demo_id', 'teacher_id', 'tuition_id', 'lat', 'lng',
            'accuracy', 'distance_m', 'distance_m_server',
            'guardian_lat', 'guardian_lng', 'is_mock', 'is_rooted',
            'is_developer_mode', 'is_real_device', 'is_genuine',
            'selfie_path', 'verification', 'created_at',
        ]);
        $q = DB::table('teacher_check_ins')->select($cols);
        if ($request->filled('demo_id')) {
            $q->where('demo_id', (int) $request->demo_id);
        }
        if ($request->filled('tuition_id')) {
            $q->where('tuition_id', (int) $request->tuition_id);
        }
        if ($request->filled('teacher_id')) {
            $q->where('teacher_id', (int) $request->teacher_id);
        }
        $rows = $q->orderByDesc('id')->limit(100)->get();

        foreach ($rows as $row) {
            // Recomputed here, same rule as TeacherCheckIn::computeGenuine
            // (kept inline so this endpoint works even if the
            // TeacherCheckIn model file was not copied yet): clean flags +
            // pinned guardian location + server distance within 200 m.
            $clean = ! (bool) ($row->is_mock ?? false)
                && ! (bool) ($row->is_rooted ?? false)
                && ! (bool) ($row->is_developer_mode ?? false)
                && (bool) ($row->is_real_device ?? true);
            $pinned = isset($row->guardian_lat) && $row->guardian_lat !== null
                && isset($row->guardian_lng) && $row->guardian_lng !== null;
            $dist = isset($row->distance_m_server)
                ? (float) $row->distance_m_server
                : null;
            $row->is_genuine = $clean && $pinned && $dist !== null && $dist <= 200;
            if (! isset($row->verification) || $row->verification === null) {
                $row->verification = $row->is_genuine ? 'verified' : 'unverified_no_location';
            }
        }

        return response()->json([
            'success' => true,
            'check_ins' => $rows,
            'total' => count($rows),
        ]);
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

        // staff_source disambiguates the id: a Call user id and a
        // Manage agent id live in different tables and can collide.
        $note = [
            'tuition_id' => $id,
            'staff_id' => $request->user()->id,
            'note' => $request->note,
            'created_at' => now(),
            'updated_at' => now(),
        ];
        if (Schema::hasColumn('staff_call_notes', 'staff_source')) {
            $note['staff_source'] = $this->staffSource($request);
        }
        DB::table('staff_call_notes')->insert($note);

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

    /**
     * Best-effort audit row for a staff call. Returns the log id or
     * null. Written to the table that staff group actually uses, with
     * its own identity — never an unattributed row:
     * - Call staff → call DB `call_logs` (staff_id + phone + call_time).
     * - Manage agent/admin → panel DB `teacher_call_logs`
     *   (caller_type + caller_id + caller_name), the same table the
     *   Manage website's Staff Call Logs page reads.
     */
    private function logCall(Request $request, int $tuitionId, string $guardianNumber, string $status): ?int
    {
        $user = $request->user();
        $source = $this->staffSource($request);
        try {
            if ($source === 'call') {
                $callConn = config('staff.connection');
                if ($callConn && Schema::connection($callConn)->hasTable('call_logs')) {
                    return (int) DB::connection($callConn)->table('call_logs')->insertGetId([
                        'staff_id' => $user?->id,
                        'phone' => $guardianNumber,
                        'call_time' => now(),
                        'status' => $status,
                    ]);
                }
                return null;
            }

            if (! Schema::hasTable('teacher_call_logs')) {
                return null;
            }
            return (int) DB::table('teacher_call_logs')->insertGetId([
                'tuition_id' => $tuitionId,
                'caller_id' => $user?->id,
                'caller_type' => $source === 'manage_admin' ? 'admin' : 'agent',
                'caller_name' => $this->staffDisplayName($request),
                'guardian_number' => $guardianNumber,
                'status' => $status,
                'created_at' => now(),
            ]);
        } catch (\Throwable $e) {
            return null;
        }
    }

    private function count(string $table): int
    {
        return Schema::hasTable($table) ? (int) DB::table($table)->count() : 0;
    }

    /** Count a table on a named connection ('' = default). */
    private function countOnConnection(?string $conn, string $table): int
    {
        try {
            $schema = $conn ? Schema::connection($conn) : Schema::connection(config('database.default'));
            if (! $schema->hasTable($table)) {
                return 0;
            }
            $db = $conn ? DB::connection($conn) : DB::connection(config('database.default'));
            return (int) $db->table($table)->count();
        } catch (\Throwable $e) {
            return 0;
        }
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
