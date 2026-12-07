<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Api\StaffAuthController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\URL;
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
 *
 * PHONE MASKING (8 Dec 2026, Sourav's rule): staff endpoints NEVER
 * return a guardian's full phone number in plain text. Every guardian
 * (and teacher) phone leaving this controller is masked by maskPhone()
 * — first 2 digits + "XXX-XXXXXX" (e.g. 01XXX-XXXXXX). Staff call
 * through the Issabel bridge: the real number is resolved server-side
 * only (placePbxCall / logCall / callRecording) and is never sent to
 * the app, and staff may not search by guardian phone either. The
 * real number is still stored in the DB (call_logs /
 * teacher_call_logs / tuitions) because the PBX recording lookup
 * (callRecording) finds recordings by (guardian number, call time);
 * it is masked on every read instead (see attachRecordingUrls).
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

    /**
     * Mask a phone number for staff responses: first 2 digits +
     * "XXX-XXXXXX" (e.g. 01XXX-XXXXXX). Null/empty stays null.
     * A +880... number is normalised to its 0... form first so the
     * visible prefix is the familiar 01..., not 88.
     */
    private function maskPhone($value): ?string
    {
        if ($value === null || $value === '') return null;
        $digits = preg_replace('/\D+/', '', (string) $value);
        if ($digits === '' || $digits === null) return 'XXX-XXXXXX';
        if (strlen($digits) === 13 && str_starts_with($digits, '880')) {
            $digits = '0'.substr($digits, 3);
        }
        if (strlen($digits) < 5) return 'XXX-XXXXXX';
        return substr($digits, 0, 2).'XXX-XXXXXX';
    }

    /** Mask every phone-bearing key in a response row (array form). */
    private function maskPhoneFields(array $arr): array
    {
        foreach (['phone', 'phone_number', 'guardian_number', 'gurdian_number', 'guardian_phone'] as $k) {
            if (array_key_exists($k, $arr) && $arr[$k] !== null && $arr[$k] !== '') {
                $arr[$k] = $this->maskPhone($arr[$k]);
            }
        }
        // The PBX `response` field is a raw JSON string that itself
        // contains the guardian number (e.g. {"number":"01..."}).
        // Masking the row's phone keys is not enough — scrub it too.
        if (isset($arr['response']) && is_string($arr['response']) && $arr['response'] !== '') {
            $arr['response'] = $this->maskPhoneInText($arr['response']);
        }
        return $arr;
    }

    /**
     * Mask any phone number hidden inside a free-text / JSON string
     * (e.g. a PBX response payload). Decodes JSON and masks known
     * phone keys; as a fallback, masks any Bangladeshi number pattern
     * (01XXXXXXXXX or +8801XXXXXXXXX) found in the raw text.
     */
    private function maskPhoneInText(string $text): string
    {
        $decoded = json_decode($text, true);
        if (is_array($decoded)) {
            $decoded = $this->maskPhoneFields($decoded);
            // PBX payloads carry the guardian number under `number`.
            if (isset($decoded['number']) && is_string($decoded['number'])) {
                $decoded['number'] = $this->maskPhone($decoded['number']);
            }
            return (string) json_encode($decoded);
        }
        return (string) preg_replace_callback(
            '/\+?8801\d{9}|01\d{9}/',
            fn ($m) => $this->maskPhone($m[0]) ?? 'XXX-XXXXXX',
            $text
        );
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
            // Real Call-DB leads (mohaqtzn_call.leads) — separate from the
            // Manage tuitions above; see callLeads().
            'total_call_leads' => $this->countOnConnection(
                config('staff.connection'), 'leads'
            ),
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
                  ->orWhere('area', 'like', $s)
                  ->orWhere('city', 'like', $s);
            });
        }

        $leads = $q->orderByDesc('id')->limit(50)->get();

        // Masked: staff never see the guardian's full number (and can
        // no longer search by it, above).
        $leads = $leads->map(fn ($l) => (object) $this->maskPhoneFields((array) $l));

        return response()->json(['success' => true, 'leads' => $leads]);
    }

    /**
     * REAL Call-DB leads — rows of mohaqtzn_call.leads (8,055 rows), NOT
     * Manage tuitions. The old /staff/leads endpoint returns Manage
     * tuitions (the "lead" staff call about from the Manage side); this
     * is the call panel's own lead list, with its own statuses:
     * New / Called / Interested / Follow Up.
     *
     * Columns are read defensively (only columns that actually exist
     * are selected): the call panel code confirms id, name, class,
     * area, serial_no (see workspace/call-panel-rupsha/calls.php,
     * which joins call_logs to leads on lead_id). The phone column is
     * probed as phone / guardian_number / gurdian_number.
     *
     * ?status=… filters (case-insensitive — MySQL's default collation
     * already is, the LOWER() compare just makes it explicit);
     * ?search=… matches name / serial / class / area (never phone —
     * staff must not search by guardian phone).
     */
    public function callLeads(Request $request)
    {
        $callConn = config('staff.connection');
        $schema = $callConn
            ? Schema::connection($callConn)
            : Schema::connection(config('database.default'));
        if (! $schema->hasTable('leads')) {
            return response()->json(['success' => true, 'call_leads' => []]);
        }

        $cols = $this->existingColumnsOnConnection($callConn, 'leads', [
            'id', 'name', 'phone', 'guardian_number', 'gurdian_number',
            'class', 'area', 'city', 'address', 'serial_no', 'status',
            'notes', 'note', 'staff_id', 'created_at', 'updated_at',
        ]);
        $db = $callConn ? DB::connection($callConn) : DB::connection(config('database.default'));
        $q = $db->table('leads')->select($cols);

        if ($request->filled('status')) {
            $q->whereRaw('LOWER(status) = ?', [strtolower($request->status)]);
        }
        if ($request->filled('search')) {
            $s = '%'.$request->search.'%';
            $searchCols = array_values(array_intersect(
                ['name', 'serial_no', 'class', 'area'],
                $cols
            ));
            if (! empty($searchCols)) {
                $q->where(function ($w) use ($s, $searchCols) {
                    foreach ($searchCols as $i => $c) {
                        $i === 0 ? $w->where($c, 'like', $s) : $w->orWhere($c, 'like', $s);
                    }
                });
            }
        }

        $rows = $q->orderByDesc('id')->limit(50)->get();

        // Masked: phone / guardian_number / gurdian_number, whichever
        // column the Call DB actually uses.
        $rows = $rows->map(fn ($r) => (object) $this->maskPhoneFields((array) $r));

        return response()->json(['success' => true, 'call_leads' => $rows]);
    }

    /** One Call-DB lead row, or null. Used by callCallLead(). */
    private function callLeadRow(int $id)
    {
        $callConn = config('staff.connection');
        $schema = $callConn
            ? Schema::connection($callConn)
            : Schema::connection(config('database.default'));
        if (! $schema->hasTable('leads')) {
            return null;
        }
        $db = $callConn ? DB::connection($callConn) : DB::connection(config('database.default'));
        return $db->table('leads')->where('id', $id)->first();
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

        // Masked: the tuition row carries gurdian_number in plain text.
        if (isset($lead->gurdian_number)) {
            $lead->gurdian_number = $this->maskPhone($lead->gurdian_number);
        }
        $assignments = collect($assignments)
            ->map(fn ($a) => (object) $this->maskPhoneFields((array) $a));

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

        $result = $this->placePbxCall($request, (string) $guardianNumber);
        if (! $result['ok']) {
            return response()->json([
                'success' => false, 'message' => $result['message'],
            ], $result['http']);
        }

        // Best-effort audit row, like the teacher call log.
        $logId = $this->logCall($request, $id, (string) $guardianNumber, 'placed');

        return response()->json([
            'success' => true,
            'message' => $result['message'],
            'log_id' => $logId,
        ]);
    }

    /**
     * Masked click-to-call for a REAL Call-DB lead (GET /staff/call-leads
     * rows). Same PBX bridge as callLead, but the guardian number comes
     * from mohaqtzn_call.leads and the audit row goes to the Call DB
     * call_logs table (staff_id + lead_id), like the call panel itself.
     */
    public function callCallLead(Request $request, int $id)
    {
        $lead = $this->callLeadRow($id);
        if (! $lead) {
            return response()->json([
                'success' => false, 'message' => 'Call lead not found.',
            ], 404);
        }
        $guardianNumber = $lead->phone
            ?? $lead->guardian_number
            ?? $lead->gurdian_number
            ?? null;
        if (empty($guardianNumber)) {
            return response()->json([
                'success' => false,
                'message' => 'This lead has no guardian number to call.',
            ], 422);
        }

        $result = $this->placePbxCall($request, (string) $guardianNumber);
        if (! $result['ok']) {
            return response()->json([
                'success' => false, 'message' => $result['message'],
            ], $result['http']);
        }

        // Best-effort audit row in the Call DB call_logs, like the call
        // panel's own calls (staff_id + lead_id + phone + call_time).
        $logId = null;
        try {
            $callConn = config('staff.connection');
            if ($callConn && Schema::connection($callConn)->hasTable('call_logs')) {
                $cols = Schema::connection($callConn)->getColumnListing('call_logs');
                $row = [];
                if (in_array('staff_id', $cols, true)) $row['staff_id'] = $request->user()?->id;
                if (in_array('lead_id', $cols, true)) $row['lead_id'] = $id;
                // Real number stored server-side only (the PBX
                // recording lookup needs it); callLogs() masks it on read.
                if (in_array('phone', $cols, true)) $row['phone'] = (string) $guardianNumber;
                if (in_array('call_time', $cols, true)) $row['call_time'] = now();
                if (in_array('status', $cols, true)) $row['status'] = 'placed';
                if (! empty($row)) {
                    $logId = (int) DB::connection($callConn)->table('call_logs')->insertGetId($row);
                }
            }
        } catch (\Throwable $e) {
            $logId = null;
        }

        return response()->json([
            'success' => true,
            'message' => $result['message'],
            'log_id' => $logId,
        ]);
    }

    /**
     * The actual PBX POST, shared by callLead() and callCallLead().
     *
     * WIRING (verified against backend_snippets/call.php, bridge mode):
     * POST form fields secret + mode=bridge + teacher_number +
     * guardian_number. The PBX rings the staff member's mobile first
     * and bridges to the guardian; neither side sees the other's number.
     *
     * BUG FIXED 8 Dec 2026: staff with no mobile on file (the Manage
     * admin has only an extension, no phone column at all) used to get
     * a 422 "phone number is missing" and could never call. They now
     * fall back to the panel's ORIGINAL extension mode (POST secret +
     * extension + number), which rings their SIP extension and dials
     * the guardian — exactly how the call panel itself calls.
     */
    private function placePbxCall(Request $request, string $guardianNumber): array
    {
        $pbxUrl = config('staff.pbx_url');
        $pbxSecret = config('staff.pbx_secret');
        if (empty($pbxUrl) || empty($pbxSecret)) {
            return [
                'ok' => false, 'http' => 503,
                'message' => 'Click-to-call is not configured on this server yet. '
                    . 'Ask the admin to set PBX_CALL_SECRET in the panel .env.',
            ];
        }

        $staff = $request->user();
        $staffPhone = $staff->phone ?? $staff->phone_number ?? null;
        $extension = $staff->extension ?? null;

        if (! empty($staffPhone)) {
            $payload = [
                'secret' => $pbxSecret,
                'mode' => 'bridge',
                'teacher_number' => $staffPhone,
                'guardian_number' => $guardianNumber,
            ];
        } elseif (! empty($extension)) {
            $payload = [
                'secret' => $pbxSecret,
                'extension' => $extension,
                'number' => $guardianNumber,
            ];
        } else {
            return [
                'ok' => false, 'http' => 422,
                'message' => 'Your phone number is missing from your staff profile.',
            ];
        }

        try {
            $response = Http::withoutVerifying()
                ->asForm()->post($pbxUrl, $payload);
            if (! $response->successful()) {
                return [
                    'ok' => false, 'http' => 502,
                    'message' => 'The PBX did not start the call. Try again.',
                ];
            }
        } catch (\Throwable $e) {
            Log::warning('staff call failed', ['error' => $e->getMessage()]);
            return [
                'ok' => false, 'http' => 502,
                'message' => 'Could not reach the PBX. Try again.',
            ];
        }

        return [
            'ok' => true, 'http' => 200,
            'message' => 'Connecting… your phone will ring in a few seconds.',
        ];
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

        $assignmentId = $this->insertAssignment(
            (int) $request->tuition_id,
            (int) $request->teacher_id,
            $this->staffDisplayName($request)
        );
        DB::table('tuitions')->where('id', $request->tuition_id)
            ->update(['status' => 'booked', 'updated_at' => now()]);
        // Staff inbox: tell the admin + all agents a teacher was
        // assigned (best-effort — never breaks the assignment).
        $this->notifyAssignmentCreated($request, (int) $request->tuition_id, (int) $request->teacher_id, $assignmentId);

        return response()->json([
            'success' => true,
            'message' => 'Teacher assigned — lead is now Booked.',
            'assignment_id' => $assignmentId,
        ]);
    }

    /**
     * Insert one assignment row (booked_by is NOT NULL on this table
     * and the Manage website always records who booked). Shared by
     * createAssignment() and guardianRequestAssignTeacher().
     */
    private function insertAssignment(int $tuitionId, int $teacherId, string $by): int
    {
        $row = ['tuition_id' => $tuitionId, 'teacher_id' => $teacherId];
        $cols = Schema::getColumnListing('assignments');
        if (in_array('booked_by', $cols, true)) $row['booked_by'] = $by;
        if (in_array('assignment_by', $cols, true)) $row['assignment_by'] = $by;
        if (in_array('status', $cols, true)) $row['status'] = 'assigned';
        if (in_array('date', $cols, true)) $row['date'] = now()->toDateString();
        if (in_array('assigned_date', $cols, true)) $row['assigned_date'] = now();
        if (in_array('created_at', $cols, true)) $row['created_at'] = now();
        if (in_array('updated_at', $cols, true)) $row['updated_at'] = now();

        return (int) DB::table('assignments')->insertGetId($row);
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
        // Masked: the tuition row carries gurdian_number; the teacher
        // row carries phone / phone_number.
        if ($out['tuition'] && isset($out['tuition']->gurdian_number)) {
            $out['tuition']->gurdian_number = $this->maskPhone($out['tuition']->gurdian_number);
        }
        if ($out['teacher']) {
            foreach (['phone', 'phone_number'] as $k) {
                if (isset($out['teacher']->$k)) {
                    $out['teacher']->$k = $this->maskPhone($out['teacher']->$k);
                }
            }
        }
        // Cancellation Pending: from status, a flag column, or the comment.
        $status = strtolower((string) ($a->status ?? ''));
        $comment = (string) ($a->comment ?? $a->comments ?? $a->remarks ?? '');
        $out['cancellation_pending'] =
            str_contains($status, 'cancellation pending')
            || str_contains($status, 'cancel_pending')
            || (isset($a->cancellation_pending) && (bool) $a->cancellation_pending)
            || str_contains(strtolower($comment), 'cancellation pending');
        // Staff comments on this assignment (staff_assignment_comments
        // table when migrated; [] before that — never a 500).
        $out['comments'] = $this->assignmentComments((int) $id);

        return response()->json(['success' => true, 'assignment' => $out]);
    }

    /**
     * Assignment reports: counts by status (raw status values, as
     * stored), by month for the last 6 months (created_at when the
     * column exists, else the assignment `date` column, else empty),
     * and the total. Read-only — no status is written anywhere here.
     */
    private function assignmentReports(): array
    {
        $byStatus = [];
        try {
            $byStatus = DB::table('assignments')
                ->selectRaw('status, COUNT(*) as total')
                ->groupBy('status')->orderByDesc('total')->get()
                ->map(fn ($r) => ['status' => $r->status, 'total' => (int) $r->total])
                ->all();
        } catch (\Throwable $e) {
            $byStatus = [];
        }
        $byMonth = [];
        $cols = Schema::getColumnListing('assignments');
        $dateCol = in_array('created_at', $cols, true) ? 'created_at'
            : (in_array('date', $cols, true) ? 'date' : null);
        if ($dateCol !== null) {
            try {
                $from = now()->subMonths(6)->startOfMonth()->toDateString();
                $byMonth = DB::table('assignments')
                    ->selectRaw("DATE_FORMAT($dateCol, '%Y-%m') as month, COUNT(*) as total")
                    ->whereDate($dateCol, '>=', $from)
                    ->groupBy('month')->orderBy('month')->get()
                    ->map(fn ($r) => ['month' => $r->month, 'total' => (int) $r->total])
                    ->all();
            } catch (\Throwable $e) {
                $byMonth = [];
            }
        }
        return [
            'total' => $this->count('assignments'),
            'by_status' => $byStatus,
            'by_month' => $byMonth,
        ];
    }

    /**
     * Edit an assignment: ONLY teacher_id and date/comment may
     * change. `status` is NEVER writable here — status changes only
     * via the existing flows (createAssignment sets Booked on assign,
     * approveCancellation sets Cancelled on admin approval).
     * Any `status` field in the request is ignored, not applied.
     */
    public function updateAssignment(Request $request, int $id)
    {
        $validator = Validator::make($request->all(), [
            'teacher_id' => 'sometimes|required|integer',
            'date' => 'sometimes|nullable|date',
            'comment' => 'sometimes|nullable|string|max:1000',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        if (! Schema::hasTable('assignments')) {
            return response()->json(['success' => false, 'message' => 'Assignment not found.'], 404);
        }
        $a = DB::table('assignments')->where('id', $id)->first();
        if (! $a) {
            return response()->json(['success' => false, 'message' => 'Assignment not found.'], 404);
        }
        if ($request->filled('teacher_id')
            && Schema::hasTable('teachers')
            && ! DB::table('teachers')->where('id', $request->teacher_id)->exists()) {
            return response()->json(['success' => false, 'message' => 'Teacher not found.'], 404);
        }
        $cols = Schema::getColumnListing('assignments');
        $row = [];
        if ($request->filled('teacher_id') && in_array('teacher_id', $cols, true)) {
            $row['teacher_id'] = (int) $request->teacher_id;
        }
        if ($request->has('date') && in_array('date', $cols, true) && $request->date !== null) {
            $row['date'] = $request->date;
        }
        // Comment goes to the assignments.comment column (the legacy
        // single-comment field) — the threaded staff_assignment_comments
        // table is for POST /comments, not for this edit.
        if ($request->has('comment') && $request->comment !== null) {
            foreach (['comment', 'comments', 'remarks'] as $c) {
                if (in_array($c, $cols, true)) { $row[$c] = $request->comment; break; }
            }
        }
        if (empty($row)) {
            return response()->json([
                'success' => false, 'message' => 'Nothing to update.',
            ], 422);
        }
        if (in_array('updated_at', $cols, true)) $row['updated_at'] = now();
        DB::table('assignments')->where('id', $id)->update($row);
        return response()->json(['success' => true, 'message' => 'Assignment updated.']);
    }

    /**
     * Delete an assignment row. Refused when the assignment is
     * cancelled or completed (history that must stay). If its tuition
     * is Booked because of this assignment, the tuition goes back to
     * 'available' ONLY when no other assignment exists for it.
     * Cancelled is NEVER set by hand here — the tuition is only ever
     * moved Booked -> available, never to cancelled.
     */
    public function deleteAssignment(Request $request, int $id)
    {
        if (! Schema::hasTable('assignments')) {
            return response()->json(['success' => false, 'message' => 'Assignment not found.'], 404);
        }
        $a = DB::table('assignments')->where('id', $id)->first();
        if (! $a) {
            return response()->json(['success' => false, 'message' => 'Assignment not found.'], 404);
        }
        $status = strtolower((string) ($a->status ?? ''));
        if (in_array($status, ['cancelled', 'completed', 'done'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'A '.$status.' assignment cannot be deleted.',
            ], 422);
        }
        $tuitionId = $a->tuition_id ?? null;
        DB::table('assignments')->where('id', $id)->delete();
        if ($tuitionId && Schema::hasTable('tuitions')) {
            $others = DB::table('assignments')->where('tuition_id', $tuitionId)->exists();
            if (! $others) {
                $tuition = DB::table('tuitions')->where('id', $tuitionId)->first();
                if ($tuition && strtolower((string) ($tuition->status ?? '')) === 'booked') {
                    DB::table('tuitions')->where('id', $tuitionId)
                        ->update(['status' => 'available', 'updated_at' => now()]);
                }
            }
        }
        return response()->json(['success' => true, 'message' => 'Assignment deleted.']);
    }

    /** Comments on one assignment (new table; [] when not migrated). */
    private function assignmentComments(int $assignmentId): array
    {
        if (! Schema::hasTable('staff_assignment_comments')) return [];
        try {
            return DB::table('staff_assignment_comments')
                ->where('assignment_id', $assignmentId)
                ->orderBy('id')->get()->all();
        } catch (\Throwable $e) {
            return [];
        }
    }

    /**
     * Add a comment to an assignment. Stored in the
     * staff_assignment_comments table when it exists; before the
     * migration runs, it falls back to appending to the legacy
     * assignments.comment column so the comment is not lost.
     */
    public function addAssignmentComment(Request $request, int $id)
    {
        $validator = Validator::make($request->all(), [
            'comment' => 'required|string|max:1000',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        if (! Schema::hasTable('assignments')
            || ! DB::table('assignments')->where('id', $id)->exists()) {
            return response()->json(['success' => false, 'message' => 'Assignment not found.'], 404);
        }
        if (Schema::hasTable('staff_assignment_comments')) {
            $commentId = (int) DB::table('staff_assignment_comments')->insertGetId([
                'assignment_id' => $id,
                'staff_source' => $this->staffSource($request),
                'staff_id' => $request->user()?->id,
                'comment' => $request->comment,
                'created_at' => now(),
            ]);
            return response()->json([
                'success' => true, 'message' => 'Comment added.',
                'comment_id' => $commentId,
            ]);
        }
        // Pre-migration fallback: append to the legacy comment column.
        $cols = Schema::getColumnListing('assignments');
        foreach (['comment', 'comments', 'remarks'] as $c) {
            if (! in_array($c, $cols, true)) continue;
            $a = DB::table('assignments')->where('id', $id)->first();
            $old = (string) ($a->$c ?? '');
            $new = $old !== '' ? $old."\n".$request->comment : $request->comment;
            DB::table('assignments')->where('id', $id)->update([$c => $new]);
            return response()->json(['success' => true, 'message' => 'Comment added.']);
        }
        return response()->json([
            'success' => false,
            'message' => 'Comments are not set up on this server yet.',
        ], 503);
    }

    /**
     * Delete one assignment comment. Only the staff member who wrote
     * it (same staff_source + staff_id — ids collide across staff
     * groups) or a Manage admin may delete; everyone else gets 403.
     * Legacy comments stored in assignments.comment have no author
     * and cannot be deleted from here (404 — honest, not faked).
     */
    public function deleteAssignmentComment(Request $request, int $id, int $commentId)
    {
        if (! Schema::hasTable('staff_assignment_comments')) {
            return response()->json(['success' => false, 'message' => 'Comment not found.'], 404);
        }
        $c = DB::table('staff_assignment_comments')
            ->where('id', $commentId)->where('assignment_id', $id)->first();
        if (! $c) {
            return response()->json(['success' => false, 'message' => 'Comment not found.'], 404);
        }
        $isAuthor = $c->staff_source === $this->staffSource($request)
            && (int) $c->staff_id === (int) ($request->user()?->id ?? 0);
        if (! $isAuthor && $this->staffSource($request) !== 'manage_admin') {
            return response()->json([
                'success' => false,
                'message' => 'Only the staff member who wrote this comment, or a Manage admin, can delete it.',
            ], 403);
        }
        DB::table('staff_assignment_comments')->where('id', $commentId)->delete();
        return response()->json(['success' => true, 'message' => 'Comment deleted.']);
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
        $scoped = $this->scopedCallLogsQuery($request);
        if ($scoped === null) {
            return response()->json(['success' => true, 'call_logs' => [], 'filters' => $this->callLogFiltersEcho($request)]);
        }
        $q = $scoped['query'];
        $this->applyCallLogFilters($q, $request, $scoped);
        $rows = $q->orderByDesc($scoped['table'].'.id')->limit(50)->get();
        return response()->json([
            'success' => true,
            'call_logs' => $this->attachRecordingUrls($rows, $scoped['src']),
            'filters' => $this->callLogFiltersEcho($request),
        ]);
    }

    /**
     * My Calls stats for the logged-in staff member — same per-source
     * scoping as callLogs() (manage_agent: own teacher_call_logs rows;
     * manage_admin: all teacher_call_logs; call staff: own Call-DB
     * call_logs rows). NEVER leaks across staff members.
     *
     * Status meaning (from the call panel's calls.php, which is the
     * only other reader of these tables): 'Initiated' = the call went
     * through (green pill), 'Failed' = it did not (red pill). This
     * backend's own click-to-call writes 'placed', and the wider
     * answered/completed/success/ok values are counted as ok too.
     * Any other status value counts in total/today only — never
     * guessed into ok or failed. `today` uses the Asia/Dhaka date
     * (the call panel's stats use the PHP day in Asia/Dhaka too).
     * A missing table returns honest zeros, never a 500.
     */
    public function myCallsStats(Request $request)
    {
        $zero = ['total' => 0, 'today' => 0, 'ok' => 0, 'failed' => 0];
        $scoped = $this->scopedCallLogsQuery($request);
        if ($scoped === null) {
            return response()->json(['success' => true, 'stats' => $zero]);
        }
        $q = $scoped['query'];
        $dateCol = $scoped['date_column'];
        $table = $scoped['table'];
        $today = now('Asia/Dhaka')->toDateString();
        $okValues = ['initiated', 'placed', 'answered', 'completed', 'success', 'ok'];
        $failedValues = ['failed'];
        try {
            $total = (clone $q)->count();
            $todayCount = (clone $q)->whereDate($table.'.'.$dateCol, $today)->count();
            $ok = (clone $q)->whereRaw('LOWER('.$table.'.status) IN ('.implode(',', array_fill(0, count($okValues), '?')).')', $okValues)->count();
            $failed = (clone $q)->whereRaw('LOWER('.$table.'.status) IN ('.implode(',', array_fill(0, count($failedValues), '?')).')', $failedValues)->count();
        } catch (\Throwable $e) {
            return response()->json(['success' => true, 'stats' => $zero]);
        }
        return response()->json(['success' => true, 'stats' => [
            'total' => (int) $total,
            'today' => (int) $todayCount,
            'ok' => (int) $ok,
            'failed' => (int) $failed,
        ]]);
    }

    /**
     * The per-source call-logs query builder, shared by callLogs()
     * and myCallsStats() so both scope exactly the same way.
     * Returns null when the scoped table does not exist.
     * Keys: query, table, src ('manage'|'call'), date_column.
     * The query selects "<table>.*" so joined tables (tuitions /
     * leads, used only for the ?search= filter) never collide with
     * the log row's own columns.
     */
    private function scopedCallLogsQuery(Request $request): ?array
    {
        $source = $this->staffSource($request);
        $user = $request->user();

        if ($source === 'manage_agent' || $source === 'manage_admin') {
            if (! Schema::hasTable('teacher_call_logs')) return null;
            $cols = Schema::getColumnListing('teacher_call_logs');
            $q = DB::table('teacher_call_logs')->select('teacher_call_logs.*');
            if ($source === 'manage_agent') {
                if (in_array('caller_type', $cols, true)) $q->where('teacher_call_logs.caller_type', 'agent');
                if (in_array('caller_id', $cols, true) && $user) $q->where('teacher_call_logs.caller_id', $user->id);
            }
            // Join tuitions for the ?search= filter (tuition code /
            // guardian name) — never for phone (see applyCallLogFilters).
            if (in_array('tuition_id', $cols, true) && Schema::hasTable('tuitions')) {
                $q->leftJoin('tuitions', 'tuitions.id', '=', 'teacher_call_logs.tuition_id');
            }
            $dateCol = in_array('call_time', $cols, true) ? 'call_time'
                : (in_array('created_at', $cols, true) ? 'created_at' : 'id');
            return ['query' => $q, 'table' => 'teacher_call_logs', 'src' => 'manage', 'date_column' => $dateCol];
        }

        // Call staff — Call DB call_logs, own staff_id only.
        $callConn = config('staff.connection');
        if (! $callConn || ! Schema::connection($callConn)->hasTable('call_logs')) return null;
        $cols = Schema::connection($callConn)->getColumnListing('call_logs');
        $db = DB::connection($callConn);
        $q = $db->table('call_logs')->select('call_logs.*');
        if (in_array('staff_id', $cols, true) && $user) {
            $q->where('call_logs.staff_id', $user->id);
        }
        // Join Call-DB leads for the ?search= filter (name / serial).
        if (in_array('lead_id', $cols, true) && Schema::connection($callConn)->hasTable('leads')) {
            $q->leftJoin('leads', 'leads.id', '=', 'call_logs.lead_id');
        }
        $dateCol = in_array('call_time', $cols, true) ? 'call_time'
            : (in_array('created_at', $cols, true) ? 'created_at' : 'id');
        return ['query' => $q, 'table' => 'call_logs', 'src' => 'call', 'date_column' => $dateCol];
    }

    /**
     * ?search= / ?date= / ?status= on a scoped call-logs query.
     * search matches teacher/guardian name, tuition code and serial —
     * NEVER phone (staff may not search by guardian phone, and the
     * joined tables' phone columns are deliberately not in the list).
     * date is YYYY-MM-DD on call_time (else created_at). status is a
     * case-insensitive LIKE so 'Initiated' matches exactly too.
     */
    private function applyCallLogFilters($q, Request $request, array $scoped): void
    {
        $table = $scoped['table'];
        if ($request->filled('search')) {
            $s = '%'.$request->search.'%';
            $q->where(function ($w) use ($s, $table) {
                if ($table === 'teacher_call_logs') {
                    $cols = Schema::getColumnListing('teacher_call_logs');
                    $first = true;
                    foreach (['guardian_name', 'teacher_name', 'name', 'caller_name'] as $c) {
                        if (! in_array($c, $cols, true)) continue;
                        $first ? $w->where($table.'.'.$c, 'like', $s) : $w->orWhere($table.'.'.$c, 'like', $s);
                        $first = false;
                    }
                    // The tuitions join exists only when teacher_call_logs
                    // has a tuition_id column (see scopedCallLogsQuery).
                    if (in_array('tuition_id', $cols, true) && Schema::hasTable('tuitions')) {
                        $w->orWhere('tuitions.tuition_code', 'like', $s)
                          ->orWhere('tuitions.gurdian_name', 'like', $s);
                    }
                } else {
                    $callConn = config('staff.connection');
                    $cols = Schema::connection($callConn)->getColumnListing('call_logs');
                    $first = true;
                    foreach (['guardian_name', 'name'] as $c) {
                        if (! in_array($c, $cols, true)) continue;
                        $first ? $w->where($table.'.'.$c, 'like', $s) : $w->orWhere($table.'.'.$c, 'like', $s);
                        $first = false;
                    }
                    // The leads join exists only when call_logs has a
                    // lead_id column (see scopedCallLogsQuery).
                    if (in_array('lead_id', $cols, true)
                        && Schema::connection($callConn)->hasTable('leads')) {
                        $w->orWhere('leads.name', 'like', $s)
                          ->orWhere('leads.serial_no', 'like', $s)
                          ->orWhere('leads.class', 'like', $s)
                          ->orWhere('leads.area', 'like', $s);
                    }
                }
            });
        }
        if ($request->filled('date')) {
            $date = $request->date;
            if (preg_match('/^\d{4}-\d{2}-\d{2}$/', $date)) {
                $q->whereDate($table.'.'.$scoped['date_column'], $date);
            }
        }
        if ($request->filled('status')) {
            $q->where($table.'.status', 'like', '%'.$request->status.'%');
        }
    }

    /** Echo of the call-log filters the request actually applied. */
    private function callLogFiltersEcho(Request $request): array
    {
        return [
            'search' => $request->input('search'),
            'date' => $request->input('date'),
            'status' => $request->input('status'),
        ];
    }

    /**
     * Call recording proxy — GET /staff/call-logs/{id}/recording.
     *
     * A SIGNED route (no Sanctum token needed — the app opens the URL
     * in an external player, which cannot send the Bearer token). The
     * signed URL is issued by callLogs() above and expires after
     * 30 minutes; sharing it later does nothing.
     *
     * Flow (mirrors the call panel's call_recording.php, which lives
     * on call.bdtuition.com and needs an admin web session the app
     * does not have): look the call up (Call DB call_logs for src=call,
     * panel teacher_call_logs for src=manage), then POST the PBX
     * get_recording.php with PBX_CALL_SECRET + guardian number +
     * call time, and stream the .wav back.
     *
     * NO recording column exists anywhere — recordings live on the PBX
     * (pbx.bdtuition.com) and are found by (guardian number, call
     * time), exactly like the web panel does. When the PBX has no
     * recording for the call this returns 404 with an honest message,
     * and the app shows "No recording".
     */
    public function callRecording(Request $request, int $id)
    {
        $src = $request->query('src', 'call');
        $phone = null;
        $callTime = null;

        if ($src === 'manage') {
            if (! Schema::hasTable('teacher_call_logs')) {
                return response()->json(['success' => false, 'message' => 'Call not found.'], 404);
            }
            $row = DB::table('teacher_call_logs')->where('id', $id)->first();
            if (! $row) {
                return response()->json(['success' => false, 'message' => 'Call not found.'], 404);
            }
            $phone = $row->phone ?? $row->guardian_number ?? $row->gurdian_number ?? null;
            $callTime = $row->call_time ?? $row->created_at ?? null;
        } else {
            $callConn = config('staff.connection');
            $schema = $callConn
                ? Schema::connection($callConn)
                : Schema::connection(config('database.default'));
            if (! $schema->hasTable('call_logs')) {
                return response()->json(['success' => false, 'message' => 'Call not found.'], 404);
            }
            $db = $callConn ? DB::connection($callConn) : DB::connection(config('database.default'));
            $row = $db->table('call_logs')->where('id', $id)->first();
            if (! $row) {
                return response()->json(['success' => false, 'message' => 'Call not found.'], 404);
            }
            $phone = $row->phone ?? null;
            $callTime = $row->call_time ?? null;
        }

        if (empty($phone) || empty($callTime)) {
            return response()->json([
                'success' => false,
                'message' => 'No recording for this call.',
            ], 404);
        }

        $base = $this->pbxBaseUrl();
        $secret = config('staff.pbx_secret');
        if (empty($base) || empty($secret)) {
            return response()->json([
                'success' => false,
                'message' => 'Recordings are not configured on this server yet.',
            ], 503);
        }

        try {
            $response = Http::withoutVerifying()->timeout(30)->asForm()->post(
                $base.'/get_recording.php',
                [
                    'secret' => $secret,
                    'guardian_number' => (string) $phone,
                    'call_time' => (string) $callTime,
                ]
            );
        } catch (\Throwable $e) {
            Log::warning('staff recording proxy failed', ['error' => $e->getMessage()]);
            return response()->json([
                'success' => false,
                'message' => 'Could not reach the PBX. Try again.',
            ], 502);
        }

        if ($response->status() === 404) {
            return response()->json([
                'success' => false,
                'message' => 'No recording for this call.',
            ], 404);
        }
        if (! $response->successful()) {
            return response()->json([
                'success' => false,
                'message' => 'Could not reach the PBX. Try again.',
            ], 502);
        }

        return response($response->body(), 200)
            ->header('Content-Type', 'audio/x-wav')
            ->header('Content-Disposition', 'inline; filename="call-'.$id.'.wav"');
    }

    /**
     * Attach `recording_url` (a 30-minute signed URL to callRecording(),
     * or null) to call-log rows, plus `has_recording` / `disposition` /
     * `billsec` when the PBX reports them.
     *
     * Availability comes from the PBX get_call_status.php batch check —
     * the same call the web panel's calls.php makes — because no table
     * has a recording column. If the PBX is not configured or does not
     * answer, every row honestly gets recording_url = null ("No
     * recording" in the app) instead of a dead link.
     */
    private function attachRecordingUrls($rows, string $src): array
    {
        $out = [];
        $calls = [];
        foreach ($rows as $row) {
            $arr = (array) $row;
            $phone = $arr['phone'] ?? $arr['guardian_number'] ?? $arr['gurdian_number'] ?? null;
            $callTime = $arr['call_time'] ?? $arr['created_at'] ?? null;
            $arr['recording_url'] = null;
            $arr['has_recording'] = false;
            if (! empty($phone) && ! empty($callTime)) {
                $calls[] = [
                    'id' => (int) $arr['id'],
                    'guardian_number' => (string) $phone,
                    'call_time' => (string) $callTime,
                ];
            }
            // Masked for staff: $calls above already captured the real
            // number for the server-side PBX batch check. This covers
            // both branches (call_logs phone/guardian_number and
            // teacher_call_logs guardian_number).
            $arr = $this->maskPhoneFields($arr);
            $out[(int) $arr['id']] = $arr;
        }

        $statuses = $this->pbxRecordingStatuses($calls);
        foreach ($statuses as $id => $st) {
            if (! isset($out[(int) $id])) continue;
            $has = ! empty($st['has_recording']);
            $out[(int) $id]['has_recording'] = $has;
            if (isset($st['disposition'])) $out[(int) $id]['disposition'] = $st['disposition'];
            if (isset($st['billsec'])) $out[(int) $id]['billsec'] = $st['billsec'];
            if ($has) {
                $out[(int) $id]['recording_url'] = URL::temporarySignedRoute(
                    'staff.call-recording',
                    now()->addMinutes(30),
                    ['id' => (int) $id, 'src' => $src]
                );
            }
        }

        return array_values($out);
    }

    /**
     * Batch recording-availability check against the PBX
     * (get_call_status.php), mirroring the call panel's calls.php.
     * Returns results keyed by call id, or [] on any failure
     * (unconfigured PBX, timeout, bad response) — never throws.
     */
    private function pbxRecordingStatuses(array $calls): array
    {
        if (empty($calls)) return [];
        $base = $this->pbxBaseUrl();
        $secret = config('staff.pbx_secret');
        if (empty($base) || empty($secret)) return [];
        try {
            $response = Http::withoutVerifying()->timeout(8)->post(
                $base.'/get_call_status.php',
                ['secret' => $secret, 'calls' => $calls]
            );
            if (! $response->successful()) return [];
            $decoded = $response->json();
            return is_array($decoded['results'] ?? null) ? $decoded['results'] : [];
        } catch (\Throwable $e) {
            Log::warning('staff pbx status check failed', ['error' => $e->getMessage()]);
            return [];
        }
    }

    /**
     * PBX base URL derived from PBX_CALL_URL (config/staff.php), e.g.
     * https://pbx.bdtuition.com/call.php -> https://pbx.bdtuition.com.
     * The recording/status endpoints live next to call.php on the PBX.
     */
    private function pbxBaseUrl(): ?string
    {
        $url = (string) config('staff.pbx_url', '');
        if ($url === '') return null;
        $parts = parse_url($url);
        if (empty($parts['scheme']) || empty($parts['host'])) return null;
        $base = $parts['scheme'].'://'.$parts['host'];
        if (! empty($parts['port'])) $base .= ':'.$parts['port'];
        return $base;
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
        // Masked defensively: these legacy tables are read with select(*).
        $rows = $rows->map(fn ($r) => (object) $this->maskPhoneFields((array) $r));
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

        // The request table only carries guardian_id — attach the
        // guardian's name/phone from the guardians table so the app
        // can show who asked (the old list returned neither).
        $guardians = collect();
        if (Schema::hasTable('guardians')) {
            $guardians = DB::table('guardians')
                ->whereIn('id', $rows->pluck('guardian_id')->filter()->unique()->all())
                ->get(['id', 'name', 'phone'])
                ->keyBy('id');
        }
        $result = $rows->map(function ($r) use ($guardians) {
            $arr = (array) $r;
            $g = $guardians->get($r->guardian_id ?? 0);
            if ($g) {
                $arr['guardian_name'] = $g->name ?? null;
                // Masked: guardian's phone from the guardians table.
                $arr['guardian_phone'] = $this->maskPhone($g->phone ?? null);
                $arr['phone'] = $this->maskPhone($g->phone ?? null);
            }
            return $arr;
        });

        return response()->json(['success' => true, 'requests' => $result]);
    }

    /**
     * Approve a guardian tutor request: pending -> processing (staff
     * accepted it and will find a tutor). Any staff group may approve.
     */
    public function guardianRequestApprove(Request $request, int $id)
    {
        $req = DB::table('guardian_tutor_requests')->where('id', $id)->first();
        if (! $req) {
            return response()->json(['success' => false, 'message' => 'Request not found.'], 404);
        }
        if (strtolower((string) ($req->status ?? '')) !== 'pending') {
            return response()->json([
                'success' => false,
                'message' => 'Only a pending request can be approved.',
            ], 422);
        }
        DB::table('guardian_tutor_requests')->where('id', $id)->update([
            'status' => 'processing', 'updated_at' => now(),
        ]);
        return response()->json([
            'success' => true,
            'message' => 'Request approved — now processing.',
        ]);
    }

    /**
     * Reject a guardian tutor request: pending -> rejected. The
     * 'rejected' value is new (the original statuses are
     * pending/processing/done); the column is a plain string, so it
     * stores fine, and the staff list shows it as-is.
     */
    public function guardianRequestReject(Request $request, int $id)
    {
        $req = DB::table('guardian_tutor_requests')->where('id', $id)->first();
        if (! $req) {
            return response()->json(['success' => false, 'message' => 'Request not found.'], 404);
        }
        if (strtolower((string) ($req->status ?? '')) !== 'pending') {
            return response()->json([
                'success' => false,
                'message' => 'Only a pending request can be rejected.',
            ], 422);
        }
        DB::table('guardian_tutor_requests')->where('id', $id)->update([
            'status' => 'rejected', 'updated_at' => now(),
        ]);
        return response()->json([
            'success' => true,
            'message' => 'Request rejected.',
        ]);
    }

    /**
     * Assign a teacher to a guardian request: the request is copied
     * into the main tuition pipeline (a real tuitions row — the
     * migration comment for guardian_tutor_requests says exactly this
     * is how requests feed the pipeline), the teacher is assigned
     * (which sets that tuition Booked automatically), and the request
     * becomes done. Any staff group may assign.
     */
    public function guardianRequestAssignTeacher(Request $request, int $id)
    {
        $validator = Validator::make($request->all(), [
            'teacher_id' => 'required|integer',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        $req = DB::table('guardian_tutor_requests')->where('id', $id)->first();
        if (! $req) {
            return response()->json(['success' => false, 'message' => 'Request not found.'], 404);
        }
        $status = strtolower((string) ($req->status ?? ''));
        if (! in_array($status, ['pending', 'processing'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'Only a pending or processing request can be assigned a teacher.',
            ], 422);
        }
        if (Schema::hasTable('teachers')
            && ! DB::table('teachers')->where('id', $request->teacher_id)->exists()) {
            return response()->json(['success' => false, 'message' => 'Teacher not found.'], 404);
        }
        if (! Schema::hasTable('tuitions') || ! Schema::hasTable('assignments')) {
            return response()->json([
                'success' => false,
                'message' => 'Tuitions are not set up on this server yet.',
            ], 503);
        }

        $guardian = null;
        if (Schema::hasTable('guardians') && ! empty($req->guardian_id)) {
            $guardian = DB::table('guardians')->where('id', $req->guardian_id)->first();
        }

        $tuition = $this->tuitionRowFromRequest($req, $guardian);
        $tuitionId = DB::table('tuitions')->insertGetId($tuition);
        $assignmentId = $this->insertAssignment(
            (int) $tuitionId,
            (int) $request->teacher_id,
            $this->staffDisplayName($request)
        );
        DB::table('tuitions')->where('id', $tuitionId)
            ->update(['status' => 'booked', 'updated_at' => now()]);
        DB::table('guardian_tutor_requests')->where('id', $id)->update([
            'status' => 'done', 'updated_at' => now(),
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Teacher assigned — tuition created and Booked.',
            'tuition_id' => (int) $tuitionId,
            'assignment_id' => $assignmentId,
        ]);
    }

    /** Build a tuitions row from a guardian request (+ guardian record). */
    private function tuitionRowFromRequest($req, $guardian): array
    {
        $wanted = [
            'gurdian_name' => $guardian->name ?? null,
            'gurdian_number' => $guardian->phone ?? null,
            'class' => $req->student_class ?? null,
            'prefered_subjects' => $req->subjects ?? null,
            'city' => $req->city ?? null,
            'area' => $req->area ?? null,
            'tuition_address' => $req->address ?? null,
            'tutor_requirement' => ! empty($req->preferred_tutor_gender)
                ? 'Preferred tutor gender: '.$req->preferred_tutor_gender
                : null,
            'salary' => $req->budget ?? null,
        ];
        $cols = Schema::getColumnListing('tuitions');
        $row = [];
        foreach ($wanted as $col => $value) {
            if (in_array($col, $cols, true) && $value !== null && $value !== '') {
                $row[$col] = $value;
            }
        }
        if (in_array('status', $cols, true)) $row['status'] = 'new';
        if (in_array('tuition_code', $cols, true)) {
            $row['tuition_code'] = 'app-'.now()->format('YmdHis');
        }
        if (in_array('created_at', $cols, true)) $row['created_at'] = now();
        if (in_array('updated_at', $cols, true)) $row['updated_at'] = now();
        return $row;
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
            if ($request->input('view') === 'reports') {
                return response()->json(['success' => true, 'reports' => [
                    'total' => 0, 'by_status' => [], 'by_month' => [],
                ]]);
            }
            return response()->json(['success' => true, 'assignments' => []]);
        }

        // ?view=reports — summary counts, not a row list.
        if ($request->input('view') === 'reports') {
            return response()->json([
                'success' => true,
                'reports' => $this->assignmentReports(),
            ]);
        }

        $rows = DB::table('assignments');
        // ?view=complete — status completed/done; cancelled — cancelled.
        // No status is ever written here; these are read filters only.
        if ($request->input('view') === 'complete') {
            $rows->whereRaw('LOWER(status) IN (?, ?)', ['completed', 'done']);
        } elseif ($request->input('view') === 'cancelled') {
            $rows->whereRaw('LOWER(status) = ?', ['cancelled']);
        }
        $rows = $rows->orderByDesc('id')->limit(50)->get();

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
                    // Masked: teacher's phone in staff responses.
                    'phone' => $this->maskPhone($t->phone ?? $t->phone_number ?? null),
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
        // Masked: rows carry gurdian_number in plain text.
        $rows = $rows->map(fn ($r) => (object) $this->maskPhoneFields((array) $r));
        return response()->json(['success' => true, 'tuitions' => $rows]);
    }

    /**
     * Create a tuition from the app (staff-entered lead).
     *
     * Only the whitelisted fields below are written, and only into
     * columns that actually exist. Status is always 'new' — staff
     * cannot create a tuition already Booked/Cancelled, and this
     * endpoint never accepts a status field at all.
     *
     * NOTE on tuition_code: the Manage website generates zone-based
     * codes (e.g. sreenagar2bmA.tud17446) on import; the app cannot
     * reproduce that scheme, so a staff-created tuition gets a
     * placeholder code 'app-<timestamp>' when the column exists.
     * Staff/admin can fix the code from the Manage website. The
     * gurdian_serial is likewise left empty — the Call<->Manage link
     * (serial_no) is created by the web import, not by the app.
     */
    public function createTuition(Request $request)
    {
        // Accept either spelling the panel uses (guardian_* / gurdian_*).
        $request->merge([
            'gurdian_name' => $request->input('gurdian_name', $request->input('guardian_name')),
            'gurdian_number' => $request->input('gurdian_number', $request->input('guardian_number', $request->input('phone'))),
            'prefered_subjects' => $request->input('prefered_subjects', $request->input('subjects')),
            'tuition_address' => $request->input('tuition_address', $request->input('address')),
        ]);
        $validator = Validator::make($request->all(), [
            'gurdian_name' => 'required|string|max:255',
            'gurdian_number' => 'required|string|max:30',
            'class' => 'nullable|string|max:100',
            'medium' => 'nullable|string|max:100',
            'prefered_subjects' => 'nullable|string|max:500',
            'subjects' => 'nullable|string|max:500',
            'city' => 'nullable|string|max:100',
            'area' => 'nullable|string|max:255',
            'tuition_address' => 'nullable|string|max:500',
            'address' => 'nullable|string|max:500',
            'salary' => 'nullable|string|max:50',
            'preferred_university' => 'nullable|string|max:255',
            'prefered_university' => 'nullable|string|max:255',
            'tutor_requirement' => 'nullable|string|max:1000',
            'other_requirements' => 'nullable|string|max:1000',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        if (! Schema::hasTable('tuitions')) {
            return response()->json([
                'success' => false,
                'message' => 'Tuitions are not set up on this server yet.',
            ], 503);
        }

        $row = $this->tuitionRowFromInput($request);
        $cols = Schema::getColumnListing('tuitions');
        if (in_array('status', $cols, true)) $row['status'] = 'new';
        if (in_array('tuition_code', $cols, true)) {
            $row['tuition_code'] = 'app-'.now()->format('YmdHis');
        } elseif (in_array('code', $cols, true)) {
            $row['code'] = 'app-'.now()->format('YmdHis');
        }
        if (in_array('created_at', $cols, true)) $row['created_at'] = now();
        if (in_array('updated_at', $cols, true)) $row['updated_at'] = now();

        $id = DB::table('tuitions')->insertGetId($row);
        // Deliberately returns only the id — the guardian number just
        // submitted (intake) is NOT echoed back.
        return response()->json([
            'success' => true,
            'message' => 'Tuition created.',
            'tuition_id' => (int) $id,
        ]);
    }

    /**
     * Edit a tuition from the app. Same whitelist as createTuition;
     * status and tuition_code are NEVER writable here (status changes
     * go through updateLeadStatus / assignment / admin cancel approval).
     */
    public function updateTuition(Request $request, int $id)
    {
        // Accept either spelling the panel uses (guardian_* / gurdian_*).
        $request->merge([
            'gurdian_name' => $request->input('gurdian_name', $request->input('guardian_name')),
            'gurdian_number' => $request->input('gurdian_number', $request->input('guardian_number', $request->input('phone'))),
            'prefered_subjects' => $request->input('prefered_subjects', $request->input('subjects')),
            'tuition_address' => $request->input('tuition_address', $request->input('address')),
        ]);
        $validator = Validator::make($request->all(), [
            'gurdian_name' => 'sometimes|required|string|max:255',
            'gurdian_number' => 'sometimes|required|string|max:30',
            'class' => 'nullable|string|max:100',
            'medium' => 'nullable|string|max:100',
            'prefered_subjects' => 'nullable|string|max:500',
            'subjects' => 'nullable|string|max:500',
            'city' => 'nullable|string|max:100',
            'area' => 'nullable|string|max:255',
            'tuition_address' => 'nullable|string|max:500',
            'address' => 'nullable|string|max:500',
            'salary' => 'nullable|string|max:50',
            'preferred_university' => 'nullable|string|max:255',
            'prefered_university' => 'nullable|string|max:255',
            'tutor_requirement' => 'nullable|string|max:1000',
            'other_requirements' => 'nullable|string|max:1000',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        if (! DB::table('tuitions')->where('id', $id)->exists()) {
            return response()->json(['success' => false, 'message' => 'Tuition not found.'], 404);
        }

        $row = $this->tuitionRowFromInput($request);
        if (Schema::hasColumn('tuitions', 'updated_at')) {
            $row['updated_at'] = now();
        }
        DB::table('tuitions')->where('id', $id)->update($row);
        // Deliberately returns only a message — a guardian number in
        // the update is NOT echoed back.
        return response()->json([
            'success' => true,
            'message' => 'Tuition updated.',
        ]);
    }

    /**
     * Map the app's tuition fields onto the columns that actually
     * exist. Accepts both spellings the panel uses
     * (prefered_subjects / subjects, prefered_university /
     * preferred_university, tuition_address / address) and writes the
     * spelling the live table has.
     */
    private function tuitionRowFromInput(Request $request): array
    {
        $cols = Schema::getColumnListing('tuitions');
        $row = [];
        $map = [
            'gurdian_name' => $request->input('gurdian_name', $request->input('guardian_name')),
            'gurdian_number' => $request->input('gurdian_number', $request->input('guardian_number', $request->input('phone'))),
            'class' => $request->input('class'),
            'medium' => $request->input('medium'),
            'prefered_subjects' => $request->input('prefered_subjects', $request->input('subjects')),
            'city' => $request->input('city'),
            'area' => $request->input('area'),
            'tuition_address' => $request->input('tuition_address', $request->input('address')),
            'salary' => $request->input('salary'),
            'preferred_university' => $request->input('preferred_university', $request->input('prefered_university')),
            'prefered_university' => $request->input('prefered_university', $request->input('preferred_university')),
            'tutor_requirement' => $request->input('tutor_requirement'),
            'other_requirements' => $request->input('other_requirements'),
        ];
        foreach ($map as $col => $value) {
            if (in_array($col, $cols, true) && $value !== null && $value !== '') {
                $row[$col] = $value;
            }
        }
        return $row;
    }

    /**
     * Approve a pending cancellation — MANAGE ADMIN ONLY.
     *
     * The office rule: Cancelled is set only on admin cancel approval,
     * never by staff by hand (updateLeadStatus refuses it with 422,
     * and the app hides the buttons from non-admins). Approving sets
     * the assignment to cancelled and the linked tuition/lead to
     * cancelled as well.
     */
    public function approveCancellation(Request $request, int $id)
    {
        if ($this->staffSource($request) !== 'manage_admin') {
            return response()->json([
                'success' => false,
                'message' => 'Only a Manage admin can approve a cancellation.',
            ], 403);
        }
        $assignment = $this->cancellationPendingAssignment($id);
        if (! $assignment) {
            return response()->json([
                'success' => false,
                'message' => 'Assignment not found or no cancellation pending.',
            ], 404);
        }
        $update = ['updated_at' => now()];
        $cols = Schema::getColumnListing('assignments');
        if (in_array('status', $cols, true)) $update['status'] = 'cancelled';
        if (in_array('cancellation_pending', $cols, true)) $update['cancellation_pending'] = 0;
        DB::table('assignments')->where('id', $id)->update($update);
        if (! empty($assignment->tuition_id)) {
            DB::table('tuitions')->where('id', $assignment->tuition_id)
                ->update(['status' => 'cancelled', 'updated_at' => now()]);
        }
        return response()->json([
            'success' => true,
            'message' => 'Cancellation approved — assignment and lead are now Cancelled.',
        ]);
    }

    /**
     * Reject a pending cancellation — MANAGE ADMIN ONLY. The assignment
     * goes back to assigned; the tuition stays Booked.
     */
    public function rejectCancellation(Request $request, int $id)
    {
        if ($this->staffSource($request) !== 'manage_admin') {
            return response()->json([
                'success' => false,
                'message' => 'Only a Manage admin can reject a cancellation.',
            ], 403);
        }
        $assignment = $this->cancellationPendingAssignment($id);
        if (! $assignment) {
            return response()->json([
                'success' => false,
                'message' => 'Assignment not found or no cancellation pending.',
            ], 404);
        }
        $update = ['updated_at' => now()];
        $cols = Schema::getColumnListing('assignments');
        if (in_array('status', $cols, true)) $update['status'] = 'assigned';
        if (in_array('cancellation_pending', $cols, true)) $update['cancellation_pending'] = 0;
        DB::table('assignments')->where('id', $id)->update($update);
        return response()->json([
            'success' => true,
            'message' => 'Cancellation rejected — assignment stays active.',
        ]);
    }

    /**
     * The assignment row, but only when a cancellation is actually
     * pending on it (status/flag/comment — same rule as the badge in
     * assignmentDetail()). Returns null otherwise.
     */
    private function cancellationPendingAssignment(int $id)
    {
        if (! Schema::hasTable('assignments')) return null;
        $a = DB::table('assignments')->where('id', $id)->first();
        if (! $a) return null;
        $status = strtolower((string) ($a->status ?? ''));
        $comment = (string) ($a->comment ?? $a->comments ?? $a->remarks ?? '');
        $pending = str_contains($status, 'cancellation pending')
            || str_contains($status, 'cancel_pending')
            || (isset($a->cancellation_pending) && (bool) $a->cancellation_pending)
            || str_contains(strtolower($comment), 'cancellation pending');
        return $pending ? $a : null;
    }

    /**
     * Staff schedules a demo — POST /staff/demos.
     *
     * Reuses the teacher flow (POST /demo/schedule): the row goes into
     * demo_schedules, the guardian OTP is auto-sent 2 hours before
     * scheduled_at by the existing cron, and the demo shows up in the
     * staff demos list. Only columns that actually exist are written.
     *
     * NOTE: `status` is deliberately NOT set — the teacher endpoint's
     * initial status value is not in this repo, and guessing an enum
     * value could fail the insert. The server default applies; verify
     * the stored status after the first deploy.
     */
    public function scheduleDemo(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'teacher_id' => 'required|integer',
            'tuition_id' => 'nullable|integer',
            'assignment_id' => 'nullable|integer',
            'scheduled_at' => 'required|date',
            'guardian_lat' => 'nullable|numeric',
            'guardian_lng' => 'nullable|numeric',
            'teacher_lat' => 'nullable|numeric',
            'teacher_lng' => 'nullable|numeric',
            'notes' => 'nullable|string|max:1000',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        if (empty($request->tuition_id) && empty($request->assignment_id)) {
            return response()->json([
                'success' => false,
                'message' => 'Pick a tuition (or an assignment) for the demo.',
            ], 422);
        }
        if (! Schema::hasTable('demo_schedules')) {
            return response()->json([
                'success' => false,
                'message' => 'Demo scheduling is not set up on this server yet.',
            ], 503);
        }
        if (Schema::hasTable('teachers')
            && ! DB::table('teachers')->where('id', $request->teacher_id)->exists()) {
            return response()->json(['success' => false, 'message' => 'Teacher not found.'], 404);
        }
        if (! empty($request->tuition_id)
            && ! DB::table('tuitions')->where('id', $request->tuition_id)->exists()) {
            return response()->json(['success' => false, 'message' => 'Tuition not found.'], 404);
        }
        if (! empty($request->assignment_id)
            && Schema::hasTable('assignments')
            && ! DB::table('assignments')->where('id', $request->assignment_id)->exists()) {
            return response()->json(['success' => false, 'message' => 'Assignment not found.'], 404);
        }

        $cols = Schema::getColumnListing('demo_schedules');
        $row = [];
        $wanted = [
            'teacher_id' => (int) $request->teacher_id,
            'tutor_id' => (int) $request->teacher_id,
            'tuition_id' => $request->tuition_id ? (int) $request->tuition_id : null,
            'assignment_id' => $request->assignment_id ? (int) $request->assignment_id : null,
            'scheduled_at' => $request->scheduled_at,
            'guardian_lat' => $request->guardian_lat,
            'guardian_lng' => $request->guardian_lng,
            'teacher_lat' => $request->teacher_lat,
            'teacher_lng' => $request->teacher_lng,
            'notes' => $request->notes,
            'scheduled_by' => $this->staffDisplayName($request),
        ];
        foreach ($wanted as $col => $value) {
            if (in_array($col, $cols, true) && $value !== null && $value !== '') {
                $row[$col] = $value;
            }
        }
        if (in_array('created_at', $cols, true)) $row['created_at'] = now();
        if (in_array('updated_at', $cols, true)) $row['updated_at'] = now();

        $id = DB::table('demo_schedules')->insertGetId($row);
        return response()->json([
            'success' => true,
            'message' => 'Demo scheduled.',
            'demo_id' => (int) $id,
        ]);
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
        $q = DB::table('teachers')->select($cols);
        if ($request->filled('search')) {
            $s = '%'.$request->search.'%';
            $searchCols = array_values(array_intersect(
                ['name', 'full_name', 'teacher_name', 'teacher_code', 'code', 'university', 'department'],
                $cols
            ));
            if (! empty($searchCols)) {
                $q->where(function ($w) use ($s, $searchCols) {
                    foreach ($searchCols as $i => $c) {
                        $i === 0 ? $w->where($c, 'like', $s) : $w->orWhere($c, 'like', $s);
                    }
                });
            }
        }
        $rows = $q->orderByDesc('id')->limit(50)->get();
        // Masked: rows carry phone / phone_number in plain text.
        $rows = $rows->map(fn ($r) => (object) $this->maskPhoneFields((array) $r));
        return response()->json(['success' => true, 'teachers' => $rows]);
    }

    // ---- My Tuition (Call staff) -----------------------------------------
    //
    // "My Tuition" = mohaqtzn_call.leads WHERE assigned_to = the
    // logged-in CALL staff user's id (leads.assigned_to ->
    // mohaqtzn_call.users.id). Verified live 8 Dec 2026 from
    // call.bdtuition.com/staff/index.php, staff/lead_meta.php,
    // staff/lead_approve.php and api/save_note.php — same tables and
    // columns as the website, no parallel model:
    //
    // - Display fields prefer the t_* column when non-empty, else the
    //   base column (t_medium/medium, t_subject/subject, ...).
    // - Notes live in mohaqtzn_call.notes (append-only, last 5 shown).
    // - Folders: staff_folders + staff_lead_folder (max 30 per staff).
    // - Booked / Cancelled are NEVER set by staff by hand (422).
    // - Guardian phone is masked in every response (maskPhone).
    //
    // STAFF IDENTITY: My Tuition is scoped by CALL staff id. A Manage
    // agent/admin login is linked to a Call user by matching username
    // (9 usernames exist in both tables, e.g. arko). A login with no
    // matching Call user gets 403 on every my-tuition endpoint.
    // Ownership: a lead whose assigned_to is not the resolved Call id
    // is 404 (never 403 — do not leak existence).

    /** All 10 Call-lead statuses (list filter). */
    private array $myTuitionStatuses = [
        'New', 'Called', 'Interested', 'Follow Up', 'Not Interested',
        'Converted', 'Booked', 'Cancelled', 'Transferred',
        'Available for Tutor',
    ];

    /** Statuses staff may set by hand (exact case, as the website). */
    private array $myTuitionManualStatuses = [
        'New', 'Called', 'Interested', 'Follow Up', 'Not Interested',
        'Converted', 'Transferred',
    ];

    /** Web note colour palette (staff/lead_meta.php). */
    private array $myTuitionNoteColors = [
        '#ffffff', '#fff3a3', '#c8f7c5', '#cfe8ff',
        '#ffd6e7', '#ffe0b2', '#e5e7eb',
    ];

    /** Call-DB query builder (config('staff.connection') or default). */
    private function callDb()
    {
        $conn = config('staff.connection');
        return $conn ? DB::connection($conn) : DB::connection(config('database.default'));
    }

    /** Call-DB schema builder (same connection as callDb()). */
    private function callSchema()
    {
        $conn = config('staff.connection');
        return $conn ? Schema::connection($conn) : Schema::connection(config('database.default'));
    }

    /**
     * Resolve the CALL staff id for this login, or null when no Call
     * staff account is linked. Source 'call' => the token user's own
     * id; 'manage_agent' / 'manage_admin' => mohaqtzn_call.users
     * looked up by username (config('staff.table'), live value
     * 'users').
     */
    private function resolveCallStaffId(Request $request): ?int
    {
        $user = $request->user();
        if (! $user) return null;
        if ($this->staffSource($request) === 'call') {
            return (int) $user->id;
        }
        $username = $user->username ?? null;
        if (empty($username)) return null;
        $table = config('staff.table', 'users');
        try {
            if (! $this->callSchema()->hasTable($table)) return null;
            $row = $this->callDb()->table($table)->where('username', $username)->first();
            return $row ? (int) $row->id : null;
        } catch (\Throwable $e) {
            return null;
        }
    }

    /** 403 for a login with no linked Call staff account. */
    private function noCallStaffResponse()
    {
        return response()->json([
            'success' => false,
            'message' => 'No Call staff account is linked to this login — My Tuition is for Call staff.',
        ], 403);
    }

    /** First non-empty value wins (t_* display preference). */
    private function prefer($preferred, $fallback)
    {
        return ($preferred !== null && $preferred !== '') ? $preferred : $fallback;
    }

    /**
     * One owned My Tuition lead, or null (missing, or assigned to
     * another staff member — both are 404, never 403).
     */
    private function myTuitionLead(int $id, int $callStaffId)
    {
        if (! $this->callSchema()->hasTable('leads')) return null;
        try {
            $cols = $this->callSchema()->getColumnListing('leads');
            if (! in_array('assigned_to', $cols, true)) return null;
            return $this->callDb()->table('leads')
                ->where('id', $id)
                ->where('assigned_to', $callStaffId)
                ->first();
        } catch (\Throwable $e) {
            return null;
        }
    }

    /** Linked Manage tuition (mohaqtzn_wp37.tuitions, gurdian_serial = serial_no). */
    private function linkedManageTuition($lead)
    {
        if (! $lead || empty($lead->serial_no)) return null;
        if (! Schema::hasTable('tuitions')) return null;
        if (! Schema::hasColumn('tuitions', 'gurdian_serial')) return null;
        return DB::table('tuitions')->where('gurdian_serial', $lead->serial_no)->first();
    }

    /** True when any call_logs row exists for this lead. */
    private function myTuitionHasCalled(int $leadId): bool
    {
        try {
            return $this->callSchema()->hasTable('call_logs')
                && $this->callDb()->table('call_logs')->where('lead_id', $leadId)->exists();
        } catch (\Throwable $e) {
            return false;
        }
    }

    /**
     * Last 5 web notes per lead id, newest first, with the writer's
     * name (notes.staff_id -> Call users.name) as by_name.
     * Returns [lead_id => [ {id, note, color, created_at, by_name} ]].
     */
    private function myTuitionNotesFor(array $leadIds): array
    {
        $out = [];
        if (empty($leadIds)) return $out;
        try {
            if (! $this->callSchema()->hasTable('notes')) return $out;
            $usersTable = config('staff.table', 'users');
            $q = $this->callDb()->table('notes')->select('notes.*');
            if ($this->callSchema()->hasTable($usersTable)) {
                $q->addSelect($usersTable.'.name as by_name')
                  ->leftJoin($usersTable, $usersTable.'.id', '=', 'notes.staff_id');
            }
            $rows = $q->whereIn('notes.lead_id', $leadIds)
                ->orderByDesc('notes.id')->get();
            foreach ($rows as $r) {
                $lid = (int) $r->lead_id;
                if (! isset($out[$lid])) $out[$lid] = [];
                if (count($out[$lid]) >= 5) continue;
                $out[$lid][] = [
                    'id' => (int) $r->id,
                    'note' => $r->note ?? null,
                    'color' => $r->color ?? null,
                    'created_at' => $r->created_at ?? null,
                    'by_name' => $r->by_name ?? null,
                ];
            }
        } catch (\Throwable $e) {
            return $out;
        }
        return $out;
    }

    /** Folders of this staff member with their lead counts. */
    private function myTuitionFolders(int $callStaffId): array
    {
        try {
            if (! $this->callSchema()->hasTable('staff_folders')) return [];
            $folders = $this->callDb()->table('staff_folders')
                ->where('staff_id', $callStaffId)->orderBy('name')->get();
            $counts = [];
            if ($this->callSchema()->hasTable('staff_lead_folder')) {
                $rows = $this->callDb()->table('staff_lead_folder')
                    ->selectRaw('folder_id, COUNT(*) as cnt')
                    ->where('staff_id', $callStaffId)
                    ->groupBy('folder_id')->get();
                foreach ($rows as $r) $counts[(int) $r->folder_id] = (int) $r->cnt;
            }
            return collect($folders)->map(fn ($f) => [
                'id' => (int) $f->id,
                'name' => $f->name,
                'cnt' => $counts[(int) $f->id] ?? 0,
            ])->all();
        } catch (\Throwable $e) {
            return [];
        }
    }

    /** [total_all, no_folder] for this staff member's My Tuition leads. */
    private function myTuitionCounts(int $callStaffId): array
    {
        try {
            $totalAll = (int) $this->callDb()->table('leads')
                ->where('assigned_to', $callStaffId)->count();
        } catch (\Throwable $e) {
            return [0, 0];
        }
        $noFolder = $totalAll;
        try {
            if ($this->callSchema()->hasTable('staff_lead_folder')) {
                $inFolder = (int) $this->callDb()->table('staff_lead_folder')
                    ->where('staff_id', $callStaffId)
                    ->distinct()->count('lead_id');
                $noFolder = max(0, $totalAll - $inFolder);
            }
        } catch (\Throwable $e) {
            $noFolder = $totalAll;
        }
        return [$totalAll, $noFolder];
    }

    /**
     * One My Tuition list/detail row. Display fields prefer t_* when
     * non-empty, else the base column; phone is masked.
     */
    private function formatMyTuition($lead, $folderId, array $notes, bool $hasCalled, bool $approved): array
    {
        return [
            'id' => (int) $lead->id,
            'serial_no' => $lead->serial_no ?? null,
            'name' => $lead->name ?? null,
            'guardian_name' => $lead->name ?? null,
            'class' => $lead->class ?? null,
            'area' => $lead->area ?? null,
            'status' => $lead->status ?? null,
            'cancel_status' => $lead->cancel_status ?? null,
            'cancel_reason' => $lead->cancel_reason ?? null,
            'created_at' => $lead->created_at ?? null,
            'folder_id' => $folderId !== null ? (int) $folderId : null,
            'medium' => $this->prefer($lead->t_medium ?? null, $lead->medium ?? null),
            'subject' => $this->prefer($lead->t_subject ?? null, $lead->subject ?? null),
            'days' => $this->prefer($lead->t_days ?? null, $lead->days ?? null),
            'time' => $this->prefer($lead->t_time ?? null, $lead->time_slot ?? null),
            'duration' => $this->prefer($lead->t_duration ?? null, $lead->duration ?? null),
            'gender' => $this->prefer($lead->t_gender ?? null, $lead->gender ?? null),
            'requirement' => $this->prefer($lead->t_requirement ?? null, $lead->requirement ?? null),
            'salary' => $this->prefer($lead->t_salary ?? null, $lead->salary ?? null),
            // Masked: staff never see the guardian's full number.
            'phone' => $this->maskPhone($lead->phone ?? $lead->guardian_number ?? $lead->gurdian_number ?? null),
            'has_called' => $hasCalled,
            'approved' => $approved,
            'notes' => $notes,
        ];
    }

    /** Approved = linked tuition status Available OR lead status 'Available for Tutor'. */
    private function myTuitionApproved($lead, $tuition): bool
    {
        if (($lead->status ?? '') === 'Available for Tutor') return true;
        return $tuition !== null
            && strtolower((string) ($tuition->status ?? '')) === 'available';
    }

    /** Insert one web note (mohaqtzn_call.notes), best-effort. */
    private function insertWebNote(int $leadId, int $callStaffId, string $note, string $color): void
    {
        try {
            if (! $this->callSchema()->hasTable('notes')) return;
            $cols = $this->callSchema()->getColumnListing('notes');
            $row = [];
            if (in_array('lead_id', $cols, true)) $row['lead_id'] = $leadId;
            if (in_array('staff_id', $cols, true)) $row['staff_id'] = $callStaffId;
            if (in_array('note', $cols, true)) $row['note'] = $note;
            if (in_array('color', $cols, true)) $row['color'] = $color;
            if (in_array('created_at', $cols, true)) $row['created_at'] = now();
            if (! empty($row)) $this->callDb()->table('notes')->insert($row);
        } catch (\Throwable $e) {
            // Notes are append-only history; a failed note must not
            // roll back the status/cancel change it accompanied.
        }
    }

    /** Update a Call lead, writing only columns that actually exist. */
    private function updateCallLead(int $id, array $values): void
    {
        $cols = $this->callSchema()->getColumnListing('leads');
        $row = [];
        foreach ($values as $col => $value) {
            if (in_array($col, $cols, true)) $row[$col] = $value;
        }
        if (! empty($row)) {
            $this->callDb()->table('leads')->where('id', $id)->update($row);
        }
    }

    /**
     * GET /staff/my-tuitions — the logged-in Call staff member's own
     * leads (assigned_to = resolved Call id), 24 per page, newest
     * first. ?search= matches serial_no / name / class / area (never
     * phone). ?status= exact (one of the 10 Call statuses).
     * ?folder= all | 0 (no folder) | {folder id}.
     */
    public function myTuitions(Request $request)
    {
        $callStaffId = $this->resolveCallStaffId($request);
        if ($callStaffId === null) return $this->noCallStaffResponse();
        if (! $this->callSchema()->hasTable('leads')) {
            return response()->json([
                'success' => true, 'my_tuitions' => [], 'folders' => [],
                'total' => 0, 'total_all' => 0, 'no_folder' => 0,
                'page' => 1, 'total_pages' => 1,
                'linked_call_staff' => true, 'call_staff_id' => $callStaffId,
            ]);
        }

        $perPage = 24;
        $page = max(1, (int) $request->input('page', 1));
        $hasFolderTable = $this->callSchema()->hasTable('staff_lead_folder');

        $q = $this->callDb()->table('leads');
        if ($hasFolderTable) {
            $q->leftJoin('staff_lead_folder', function ($j) use ($callStaffId) {
                $j->on('staff_lead_folder.lead_id', '=', 'leads.id')
                  ->where('staff_lead_folder.staff_id', '=', $callStaffId);
            })->select('leads.*', 'staff_lead_folder.folder_id as folder_id');
        } else {
            $q->select('leads.*');
        }
        $q->where('leads.assigned_to', $callStaffId);

        if ($request->filled('search')) {
            $s = '%'.$request->search.'%';
            $q->where(function ($w) use ($s) {
                $w->where('leads.serial_no', 'like', $s)
                  ->orWhere('leads.name', 'like', $s)
                  ->orWhere('leads.class', 'like', $s)
                  ->orWhere('leads.area', 'like', $s);
            });
        }
        if ($request->filled('status')
            && in_array($request->status, $this->myTuitionStatuses, true)) {
            $q->where('leads.status', $request->status);
        }
        $folder = $request->input('folder', 'all');
        if ($hasFolderTable && $folder !== null && (string) $folder !== 'all') {
            if ((string) $folder === '0') {
                $q->whereNull('staff_lead_folder.folder_id');
            } elseif (ctype_digit((string) $folder)) {
                $q->where('staff_lead_folder.folder_id', (int) $folder);
            }
        }

        $total = (clone $q)->count();
        $totalPages = max(1, (int) ceil($total / $perPage));
        $page = min($page, $totalPages);
        $rows = $q->orderByDesc('leads.id')
            ->offset(($page - 1) * $perPage)->limit($perPage)->get();

        $ids = $rows->pluck('id')->all();
        $notesMap = $this->myTuitionNotesFor($ids);
        $serials = $rows->pluck('serial_no')->filter()->unique()->all();
        $tuitions = collect();
        if (! empty($serials) && Schema::hasTable('tuitions')
            && Schema::hasColumn('tuitions', 'gurdian_serial')) {
            $tuitions = DB::table('tuitions')->whereIn('gurdian_serial', $serials)
                ->get()->keyBy('gurdian_serial');
        }
        $calledIds = [];
        if (! empty($ids) && $this->callSchema()->hasTable('call_logs')) {
            $calledIds = $this->callDb()->table('call_logs')
                ->whereIn('lead_id', $ids)->distinct()->pluck('lead_id')
                ->map(fn ($v) => (int) $v)->all();
        }
        $items = $rows->map(function ($lead) use ($notesMap, $tuitions, $calledIds) {
            $tuition = ! empty($lead->serial_no) ? $tuitions->get($lead->serial_no) : null;
            return $this->formatMyTuition(
                $lead,
                $lead->folder_id ?? null,
                $notesMap[(int) $lead->id] ?? [],
                in_array((int) $lead->id, $calledIds, true),
                $this->myTuitionApproved($lead, $tuition)
            );
        })->all();

        [$totalAll, $noFolder] = $this->myTuitionCounts($callStaffId);

        return response()->json([
            'success' => true,
            'my_tuitions' => $items,
            'folders' => $this->myTuitionFolders($callStaffId),
            'total' => $total,
            'total_all' => $totalAll,
            'no_folder' => $noFolder,
            'page' => $page,
            'total_pages' => $totalPages,
            'linked_call_staff' => true,
            'call_staff_id' => $callStaffId,
        ]);
    }

    /**
     * GET /staff/my-tuitions/{id} — one owned lead: same fields as
     * the list, plus manage_tuition_id / manage_status, last 5 web
     * notes, and the linked tuition's last 5 assignments (masked).
     */
    public function myTuitionDetail(Request $request, int $id)
    {
        $callStaffId = $this->resolveCallStaffId($request);
        if ($callStaffId === null) return $this->noCallStaffResponse();
        $lead = $this->myTuitionLead($id, $callStaffId);
        if (! $lead) {
            return response()->json([
                'success' => false, 'message' => 'My tuition not found.',
            ], 404);
        }
        $folderId = null;
        if ($this->callSchema()->hasTable('staff_lead_folder')) {
            $folderId = $this->callDb()->table('staff_lead_folder')
                ->where('lead_id', $id)->where('staff_id', $callStaffId)
                ->value('folder_id');
        }
        $notesMap = $this->myTuitionNotesFor([$id]);
        $notes = $notesMap[$id] ?? [];
        $tuition = $this->linkedManageTuition($lead);
        $item = $this->formatMyTuition(
            $lead, $folderId, $notes,
            $this->myTuitionHasCalled($id),
            $this->myTuitionApproved($lead, $tuition)
        );
        $item['manage_tuition_id'] = $tuition ? (int) $tuition->id : null;
        $item['manage_status'] = $tuition ? ($tuition->status ?? null) : null;

        $assignments = [];
        if ($tuition && Schema::hasTable('assignments')) {
            $rows = DB::table('assignments')->where('tuition_id', $tuition->id)
                ->orderByDesc('id')->limit(5)->get();
            $assignments = $rows
                ->map(fn ($a) => (object) $this->maskPhoneFields((array) $a))
                ->all();
        }

        return response()->json([
            'success' => true,
            // The app reads `tuition` (provider + detail screen); keep
            // `my_tuition` too so both names work.
            'tuition' => $item,
            'my_tuition' => $item,
            'notes' => $notes,
            'assignments' => $assignments,
        ]);
    }

    /**
     * POST /staff/my-tuitions/{id}/call — masked click-to-call for an
     * owned My Tuition lead. Same PBX bridge as callCallLead()
     * (guardian number from leads.phone, server-side only) and the
     * same Call-DB call_logs audit row — but staff_id is the RESOLVED
     * Call id (a Manage login's own id lives in a different table and
     * must never be written here).
     */
    public function myTuitionCall(Request $request, int $id)
    {
        $callStaffId = $this->resolveCallStaffId($request);
        if ($callStaffId === null) return $this->noCallStaffResponse();
        $lead = $this->myTuitionLead($id, $callStaffId);
        if (! $lead) {
            return response()->json([
                'success' => false, 'message' => 'My tuition not found.',
            ], 404);
        }
        $guardianNumber = $lead->phone
            ?? $lead->guardian_number
            ?? $lead->gurdian_number
            ?? null;
        if (empty($guardianNumber)) {
            return response()->json([
                'success' => false,
                'message' => 'This lead has no guardian number to call.',
            ], 422);
        }

        $result = $this->placePbxCall($request, (string) $guardianNumber);
        if (! $result['ok']) {
            return response()->json([
                'success' => false, 'message' => $result['message'],
            ], $result['http']);
        }

        $logId = null;
        try {
            if ($this->callSchema()->hasTable('call_logs')) {
                $cols = $this->callSchema()->getColumnListing('call_logs');
                $row = [];
                if (in_array('staff_id', $cols, true)) $row['staff_id'] = $callStaffId;
                if (in_array('lead_id', $cols, true)) $row['lead_id'] = $id;
                // Real number stored server-side only (the PBX
                // recording lookup needs it); masked on every read.
                if (in_array('phone', $cols, true)) $row['phone'] = (string) $guardianNumber;
                if (in_array('call_time', $cols, true)) $row['call_time'] = now();
                if (in_array('status', $cols, true)) $row['status'] = 'placed';
                if (! empty($row)) {
                    $logId = (int) $this->callDb()->table('call_logs')->insertGetId($row);
                }
            }
        } catch (\Throwable $e) {
            $logId = null;
        }

        return response()->json([
            'success' => true,
            'message' => $result['message'],
            'log_id' => $logId,
        ]);
    }

    /**
     * POST /staff/my-tuitions/{id}/status {status, note?} — staff may
     * set only the 7 hand-settable Call statuses (exact case, as the
     * website's Status modal). Booked / Cancelled are refused with
     * the standard message (save_note.php line 27). An optional note
     * (max 1000) goes to mohaqtzn_call.notes with colour #fff3cd.
     * Status Converted triggers the Manage auto-import below.
     */
    public function myTuitionStatus(Request $request, int $id)
    {
        $validator = Validator::make($request->all(), [
            'status' => 'required|string|max:50',
            'note' => 'nullable|string|max:1000',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        $callStaffId = $this->resolveCallStaffId($request);
        if ($callStaffId === null) return $this->noCallStaffResponse();
        $lead = $this->myTuitionLead($id, $callStaffId);
        if (! $lead) {
            return response()->json([
                'success' => false, 'message' => 'My tuition not found.',
            ], 404);
        }

        $status = trim((string) $request->status);
        if (in_array(strtolower($status), ['booked', 'cancelled'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'Booked is set automatically when a teacher is '
                    . 'assigned; Cancelled only on admin approval. '
                    . 'Staff cannot set this status by hand.',
            ], 422);
        }
        if (! in_array($status, $this->myTuitionManualStatuses, true)) {
            return response()->json([
                'success' => false,
                'message' => 'Status must be one of: '
                    . implode(', ', $this->myTuitionManualStatuses) . '.',
            ], 422);
        }

        $this->updateCallLead($id, ['status' => $status]);
        if ($request->filled('note')) {
            // Website status notes use #fff3cd (save_note.php).
            $this->insertWebNote($id, $callStaffId, (string) $request->note, '#fff3cd');
        }
        if ($status === 'Converted') {
            $this->importConvertedLeadToManage($lead);
        }

        return response()->json([
            'success' => true,
            'message' => 'Lead status updated to '.$status.'.',
        ]);
    }

    /**
     * Manage auto-import for a Converted lead — replicates the website
     * auto-import (POST /api/leads/import): a direct insert into
     * mohaqtzn_wp37.tuitions ONLY when no row with
     * gurdian_serial = serial_no exists yet. Only columns that
     * actually exist are set (defensive existingColumns rule).
     */
    private function importConvertedLeadToManage($lead): void
    {
        if (! $lead || empty($lead->serial_no)) return;
        if (! Schema::hasTable('tuitions')) return;
        if (! Schema::hasColumn('tuitions', 'gurdian_serial')) return;
        if (DB::table('tuitions')->where('gurdian_serial', $lead->serial_no)->exists()) {
            return;
        }
        $cols = Schema::getColumnListing('tuitions');
        $wanted = [
            'gurdian_serial' => $lead->serial_no,
            'gurdian_name' => $lead->name ?? null,
            'gurdian_number' => $lead->phone ?? null,
            'class' => $lead->class ?? null,
            'medium' => $this->prefer($lead->t_medium ?? null, $lead->medium ?? null),
            'prefered_subjects' => $this->prefer($lead->t_subject ?? null, $lead->subject ?? null),
            'area' => $lead->area ?? null,
            'salary' => $lead->salary ?? null,
            'day_per_week' => $this->prefer($lead->t_days ?? null, $lead->days ?? null),
            'prefered_time' => $this->prefer($lead->t_time ?? null, $lead->time_slot ?? null),
            'prefered_duration' => $this->prefer($lead->t_duration ?? null, $lead->duration ?? null),
            'prefered_gender' => $this->prefer($lead->t_gender ?? null, $lead->gender ?? null),
            'tutor_requirement' => $this->prefer($lead->t_requirement ?? null, $lead->requirement ?? null),
            'status' => 'Unapproved',
            'status_changed_by' => 'Call Panel',
            'status_changed_at' => now(),
        ];
        $row = [];
        foreach ($wanted as $col => $value) {
            if (in_array($col, $cols, true) && $value !== null && $value !== '') {
                $row[$col] = $value;
            }
        }
        if (in_array('created_at', $cols, true)) $row['created_at'] = now();
        if (in_array('updated_at', $cols, true)) $row['updated_at'] = now();
        if (! empty($row)) {
            DB::table('tuitions')->insert($row);
        }
    }

    /**
     * POST /staff/my-tuitions/{id}/approve — staff approve, exactly
     * as staff/lead_approve.php: refuse when the lead is sold or
     * belongs to another staff member; REQUIRE a logged call first
     * (approve is only offered after a call). The linked Manage
     * tuition goes Unapproved/Rejected -> Available (with
     * status_changed_by/at); the lead gets manage_hold=0 and status
     * 'Available for Tutor'. assigned_to is NOT cleared.
     */
    public function myTuitionApprove(Request $request, int $id)
    {
        $callStaffId = $this->resolveCallStaffId($request);
        if ($callStaffId === null) return $this->noCallStaffResponse();
        $lead = $this->myTuitionLead($id, $callStaffId);
        if (! $lead) {
            return response()->json([
                'success' => false, 'message' => 'My tuition not found.',
            ], 404);
        }
        if ((int) ($lead->is_sold ?? 0) === 1) {
            return response()->json([
                'success' => false,
                'message' => 'This tuition is already sold.',
            ], 422);
        }
        if ((int) ($lead->assigned_to ?? -1) !== $callStaffId) {
            return response()->json([
                'success' => false,
                'message' => 'This tuition is assigned to someone else.',
            ], 422);
        }
        if (! $this->myTuitionHasCalled($id)) {
            return response()->json([
                'success' => false,
                'message' => 'Call the guardian first — approve is only offered after a call.',
            ], 422);
        }

        $tuition = $this->linkedManageTuition($lead);
        if ($tuition
            && in_array(strtolower((string) ($tuition->status ?? '')), ['unapproved', 'rejected'], true)) {
            $upd = ['status' => 'Available'];
            if (Schema::hasColumn('tuitions', 'status_changed_by')) {
                $upd['status_changed_by'] = 'Call Panel';
            }
            if (Schema::hasColumn('tuitions', 'status_changed_at')) {
                $upd['status_changed_at'] = now();
            }
            if (Schema::hasColumn('tuitions', 'updated_at')) {
                $upd['updated_at'] = now();
            }
            DB::table('tuitions')->where('id', $tuition->id)->update($upd);
        }
        $this->updateCallLead($id, ['manage_hold' => 0, 'status' => 'Available for Tutor']);

        return response()->json([
            'success' => true,
            'message' => 'Tuition approved — now Available for Tutor.',
        ]);
    }

    /**
     * POST /staff/my-tuitions/{id}/assign-teacher {teacher_id} —
     * assign a teacher to the linked Manage tuition (which must exist
     * and be Available, or the lead already 'Available for Tutor').
     * Reuses insertAssignment() (booked_by NOT NULL) and sets the
     * tuition status to 'booked'. The Call lead's status is NOT set
     * here — the 1-minute Manage sync sets the Call lead Booked.
     */
    public function myTuitionAssignTeacher(Request $request, int $id)
    {
        $validator = Validator::make($request->all(), [
            'teacher_id' => 'required|integer',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        $callStaffId = $this->resolveCallStaffId($request);
        if ($callStaffId === null) return $this->noCallStaffResponse();
        $lead = $this->myTuitionLead($id, $callStaffId);
        if (! $lead) {
            return response()->json([
                'success' => false, 'message' => 'My tuition not found.',
            ], 404);
        }
        $tuition = $this->linkedManageTuition($lead);
        if (! $tuition) {
            return response()->json([
                'success' => false,
                'message' => 'Approve the tuition first — no Manage tuition exists yet.',
            ], 422);
        }
        $tuitionAvailable = strtolower((string) ($tuition->status ?? '')) === 'available';
        $leadAvailable = ($lead->status ?? '') === 'Available for Tutor';
        if (! $tuitionAvailable && ! $leadAvailable) {
            return response()->json([
                'success' => false, 'message' => 'Approve the tuition first.',
            ], 422);
        }
        if (Schema::hasTable('teachers')
            && ! DB::table('teachers')->where('id', $request->teacher_id)->exists()) {
            return response()->json([
                'success' => false, 'message' => 'Teacher not found.',
            ], 404);
        }

        $assignmentId = $this->insertAssignment(
            (int) $tuition->id,
            (int) $request->teacher_id,
            $this->staffDisplayName($request)
        );
        $upd = ['status' => 'booked'];
        if (Schema::hasColumn('tuitions', 'updated_at')) {
            $upd['updated_at'] = now();
        }
        DB::table('tuitions')->where('id', $tuition->id)->update($upd);

        return response()->json([
            'success' => true,
            'message' => 'Teacher assigned — the lead will show as Booked once the Manage sync runs (about 1 minute).',
            'assignment_id' => $assignmentId,
        ]);
    }

    /**
     * POST /staff/my-tuitions/{id}/note {note, color?} — append one
     * web note to mohaqtzn_call.notes (staff_id = resolved Call id).
     * Colour must be in the 7-colour palette, else '#ffffff'.
     */
    public function myTuitionNote(Request $request, int $id)
    {
        $validator = Validator::make($request->all(), [
            'note' => 'required|string|max:1000',
            'color' => 'nullable|string|max:7',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        $callStaffId = $this->resolveCallStaffId($request);
        if ($callStaffId === null) return $this->noCallStaffResponse();
        $lead = $this->myTuitionLead($id, $callStaffId);
        if (! $lead) {
            return response()->json([
                'success' => false, 'message' => 'My tuition not found.',
            ], 404);
        }
        $color = in_array($request->color, $this->myTuitionNoteColors, true)
            ? (string) $request->color
            : '#ffffff';
        $this->insertWebNote($id, $callStaffId, (string) $request->note, $color);

        return response()->json([
            'success' => true,
            'message' => 'Note saved.',
        ]);
    }

    /**
     * POST /staff/my-tuitions/{id}/cancel-request {reason} — exactly
     * as the website: reason required (max 500); refused when a
     * cancel is already pending or the lead is already Cancelled.
     * Sets cancel_status='pending', cancel_reason, cancel_requested_by
     * (staff id), cancel_requested_at=NOW(), cancel_pushed=0, plus
     * the pink note "Cancel request: <reason>" (#ffd6e7).
     */
    public function myTuitionCancelRequest(Request $request, int $id)
    {
        $validator = Validator::make($request->all(), [
            'reason' => 'required|string|max:500',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        $callStaffId = $this->resolveCallStaffId($request);
        if ($callStaffId === null) return $this->noCallStaffResponse();
        $lead = $this->myTuitionLead($id, $callStaffId);
        if (! $lead) {
            return response()->json([
                'success' => false, 'message' => 'My tuition not found.',
            ], 404);
        }
        if (($lead->cancel_status ?? '') === 'pending'
            || ($lead->status ?? '') === 'Cancelled') {
            return response()->json([
                'success' => false,
                'message' => 'A cancel request is already pending, or this lead is already Cancelled.',
            ], 422);
        }

        $reason = trim((string) $request->reason);
        $this->updateCallLead($id, [
            'cancel_status' => 'pending',
            'cancel_reason' => $reason,
            'cancel_requested_by' => $callStaffId,
            'cancel_requested_at' => now(),
            'cancel_pushed' => 0,
        ]);
        $this->insertWebNote($id, $callStaffId, 'Cancel request: '.$reason, '#ffd6e7');

        return response()->json([
            'success' => true,
            'message' => 'Cancel request sent to the admin.',
        ]);
    }

    /**
     * PUT /staff/my-tuitions/{id} — edit lead fields. The website
     * edit writes BOTH the t_* column and the base column for each
     * field given, and this does the same (only for columns that
     * exist). class/area have no t_* column; time maps to
     * t_time/time_slot.
     */
    public function myTuitionUpdate(Request $request, int $id)
    {
        $validator = Validator::make($request->all(), [
            'class' => 'nullable|string|max:100',
            'medium' => 'nullable|string|max:100',
            'subject' => 'nullable|string|max:500',
            'days' => 'nullable|string|max:100',
            'time' => 'nullable|string|max:100',
            'duration' => 'nullable|string|max:100',
            'gender' => 'nullable|string|max:50',
            'requirement' => 'nullable|string|max:1000',
            'salary' => 'nullable|string|max:50',
            'area' => 'nullable|string|max:255',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        $callStaffId = $this->resolveCallStaffId($request);
        if ($callStaffId === null) return $this->noCallStaffResponse();
        $lead = $this->myTuitionLead($id, $callStaffId);
        if (! $lead) {
            return response()->json([
                'success' => false, 'message' => 'My tuition not found.',
            ], 404);
        }

        $map = [
            'class' => ['class'],
            'medium' => ['t_medium', 'medium'],
            'subject' => ['t_subject', 'subject'],
            'days' => ['t_days', 'days'],
            'time' => ['t_time', 'time_slot'],
            'duration' => ['t_duration', 'duration'],
            'gender' => ['t_gender', 'gender'],
            'requirement' => ['t_requirement', 'requirement'],
            'salary' => ['t_salary', 'salary'],
            'area' => ['area'],
        ];
        $values = [];
        foreach ($map as $input => $cols) {
            if (! $request->exists($input)) continue;
            $value = $request->input($input);
            if ($value === null) continue;
            foreach ($cols as $col) {
                $values[$col] = $value;
            }
        }
        if (empty($values)) {
            return response()->json([
                'success' => false, 'message' => 'Nothing to update.',
            ], 422);
        }
        $this->updateCallLead($id, $values);

        return response()->json([
            'success' => true,
            'message' => 'Tuition updated.',
        ]);
    }

    /**
     * GET /staff/my-tuitions/folders — this staff member's folders
     * with lead counts, plus total_all / no_folder.
     */
    public function myTuitionFoldersList(Request $request)
    {
        $callStaffId = $this->resolveCallStaffId($request);
        if ($callStaffId === null) return $this->noCallStaffResponse();
        [$totalAll, $noFolder] = $this->myTuitionCounts($callStaffId);

        return response()->json([
            'success' => true,
            'folders' => $this->myTuitionFolders($callStaffId),
            'total_all' => $totalAll,
            'no_folder' => $noFolder,
        ]);
    }

    /**
     * POST /staff/my-tuitions/folders {name} — create a folder (max
     * 30 per staff, name max 60). INSERT IGNORE, like the website.
     */
    public function myTuitionFolderCreate(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'name' => 'required|string|max:60',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        $callStaffId = $this->resolveCallStaffId($request);
        if ($callStaffId === null) return $this->noCallStaffResponse();
        if (! $this->callSchema()->hasTable('staff_folders')) {
            return response()->json([
                'success' => false,
                'message' => 'Folders are not set up on this server yet.',
            ], 503);
        }
        $count = (int) $this->callDb()->table('staff_folders')
            ->where('staff_id', $callStaffId)->count();
        if ($count >= 30) {
            return response()->json([
                'success' => false,
                'message' => 'You can have at most 30 folders.',
            ], 422);
        }

        $name = trim((string) $request->name);
        $cols = $this->callSchema()->getColumnListing('staff_folders');
        $row = [];
        if (in_array('staff_id', $cols, true)) $row['staff_id'] = $callStaffId;
        if (in_array('name', $cols, true)) $row['name'] = $name;
        if (in_array('created_at', $cols, true)) $row['created_at'] = now();
        $this->callDb()->table('staff_folders')->insertOrIgnore($row);
        $folder = $this->callDb()->table('staff_folders')
            ->where('staff_id', $callStaffId)->where('name', $name)
            ->orderByDesc('id')->first();

        return response()->json([
            'success' => true,
            'message' => 'Folder created.',
            'folder' => $folder
                ? ['id' => (int) $folder->id, 'name' => $folder->name, 'cnt' => 0]
                : null,
        ]);
    }

    /**
     * DELETE /staff/my-tuitions/folders/{id} — delete the folder's
     * lead links first, then the folder row (staff-scoped).
     */
    public function myTuitionFolderDelete(Request $request, int $id)
    {
        $callStaffId = $this->resolveCallStaffId($request);
        if ($callStaffId === null) return $this->noCallStaffResponse();
        if (! $this->callSchema()->hasTable('staff_folders')) {
            return response()->json([
                'success' => false, 'message' => 'Folder not found.',
            ], 404);
        }
        $folder = $this->callDb()->table('staff_folders')
            ->where('id', $id)->where('staff_id', $callStaffId)->first();
        if (! $folder) {
            return response()->json([
                'success' => false, 'message' => 'Folder not found.',
            ], 404);
        }
        if ($this->callSchema()->hasTable('staff_lead_folder')) {
            $this->callDb()->table('staff_lead_folder')
                ->where('folder_id', $id)->where('staff_id', $callStaffId)->delete();
        }
        $this->callDb()->table('staff_folders')
            ->where('id', $id)->where('staff_id', $callStaffId)->delete();

        return response()->json([
            'success' => true,
            'message' => 'Folder deleted.',
        ]);
    }

    /**
     * POST /staff/my-tuitions/{id}/move {folder_id} — folder_id 0
     * removes the lead from any folder (deletes the staff_lead_folder
     * row); otherwise the folder must belong to this staff (404) and
     * the row is INSERT ... ON DUPLICATE KEY UPDATE, as the website.
     */
    public function myTuitionMove(Request $request, int $id)
    {
        $validator = Validator::make($request->all(), [
            'folder_id' => 'required|integer',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        $callStaffId = $this->resolveCallStaffId($request);
        if ($callStaffId === null) return $this->noCallStaffResponse();
        $lead = $this->myTuitionLead($id, $callStaffId);
        if (! $lead) {
            return response()->json([
                'success' => false, 'message' => 'My tuition not found.',
            ], 404);
        }
        if (! $this->callSchema()->hasTable('staff_lead_folder')) {
            return response()->json([
                'success' => false,
                'message' => 'Folders are not set up on this server yet.',
            ], 503);
        }

        $folderId = (int) $request->folder_id;
        if ($folderId === 0) {
            $this->callDb()->table('staff_lead_folder')
                ->where('lead_id', $id)->where('staff_id', $callStaffId)->delete();
            return response()->json([
                'success' => true,
                'message' => 'Removed from folder.',
            ]);
        }
        $folderExists = $this->callSchema()->hasTable('staff_folders')
            && $this->callDb()->table('staff_folders')
                ->where('id', $folderId)->where('staff_id', $callStaffId)->exists();
        if (! $folderExists) {
            return response()->json([
                'success' => false, 'message' => 'Folder not found.',
            ], 404);
        }
        $this->callDb()->statement(
            'INSERT INTO staff_lead_folder (lead_id, staff_id, folder_id) VALUES (?, ?, ?) '
            . 'ON DUPLICATE KEY UPDATE folder_id = VALUES(folder_id)',
            [$id, $callStaffId, $folderId]
        );

        return response()->json([
            'success' => true,
            'message' => 'Moved to folder.',
        ]);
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
     *
     * The real guardian number is stored in these tables (the PBX
     * recording lookup needs it); it is masked on every read by
     * attachRecordingUrls(), never returned to staff.
     */
    // ---- Teacher manage -------------------------------------------------
    //
    // Teachers are written ONLY into columns that actually exist
    // (probed via Schema::getColumnListing) and only from the
    // whitelist in teacherRowFromInput(). No password column is ever
    // in the whitelist, and no full phone is ever echoed back —
    // responses are masked by maskPhoneFields().

    /** Columns staff may write on a teacher row (when they exist). */
    private array $teacherWritable = [
        'name', 'full_name', 'teacher_name',
        'phone', 'phone_number', 'email',
        'university', 'department', 'gender',
        'subjects', 'subject', 'education', 'experience',
        'address', 'city', 'area', 'salary', 'expected_salary',
        'cv', 'cv_path', 'cv_file', 'resume',
    ];

    /** Map request input onto the teacher columns that exist. */
    private function teacherRowFromInput(Request $request): array
    {
        if (! Schema::hasTable('teachers')) return [];
        $cols = Schema::getColumnListing('teachers');
        $row = [];
        $map = [
            'name' => $request->input('name', $request->input('full_name', $request->input('teacher_name'))),
            'full_name' => $request->input('full_name', $request->input('name', $request->input('teacher_name'))),
            'teacher_name' => $request->input('teacher_name', $request->input('name', $request->input('full_name'))),
            'phone' => $request->input('phone', $request->input('phone_number')),
            'phone_number' => $request->input('phone_number', $request->input('phone')),
            'email' => $request->input('email'),
            'university' => $request->input('university'),
            'department' => $request->input('department'),
            'gender' => $request->input('gender'),
            'subjects' => $request->input('subjects', $request->input('subject')),
            'subject' => $request->input('subject', $request->input('subjects')),
            'education' => $request->input('education'),
            'experience' => $request->input('experience'),
            'address' => $request->input('address'),
            'city' => $request->input('city'),
            'area' => $request->input('area'),
            'salary' => $request->input('salary'),
            'expected_salary' => $request->input('expected_salary', $request->input('salary')),
            'cv' => $request->input('cv', $request->input('cv_path', $request->input('cv_url'))),
            'cv_path' => $request->input('cv_path', $request->input('cv', $request->input('cv_url'))),
            'cv_file' => $request->input('cv_file', $request->input('cv', $request->input('cv_path'))),
            'resume' => $request->input('resume', $request->input('cv', $request->input('cv_path'))),
        ];
        foreach ($map as $col => $value) {
            if (in_array($col, $this->teacherWritable, true)
                && in_array($col, $cols, true)
                && $value !== null && $value !== '') {
                $row[$col] = $value;
            }
        }
        return $row;
    }

    /** One teacher row with masked phone, or null. */
    private function teacherRow(int $id)
    {
        if (! Schema::hasTable('teachers')) return null;
        $row = DB::table('teachers')->where('id', $id)->first();
        if (! $row) return null;
        return (object) $this->maskPhoneFields((array) $row);
    }

    public function createTeacher(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'name' => 'nullable|string|max:255',
            'full_name' => 'nullable|string|max:255',
            'teacher_name' => 'nullable|string|max:255',
            'phone' => 'nullable|string|max:30',
            'phone_number' => 'nullable|string|max:30',
            'email' => 'nullable|email|max:255',
            'university' => 'nullable|string|max:255',
            'department' => 'nullable|string|max:255',
            'gender' => 'nullable|string|max:20',
            'subjects' => 'nullable|string|max:1000',
            'education' => 'nullable|string|max:1000',
            'experience' => 'nullable|string|max:1000',
            'address' => 'nullable|string|max:500',
            'city' => 'nullable|string|max:100',
            'area' => 'nullable|string|max:255',
            'salary' => 'nullable|string|max:50',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        if (! Schema::hasTable('teachers')) {
            return response()->json([
                'success' => false, 'message' => 'Teachers are not set up on this server yet.',
            ], 503);
        }
        $name = $request->input('name', $request->input('full_name', $request->input('teacher_name')));
        if (empty($name)) {
            return response()->json(['success' => false, 'message' => 'Teacher name is required.'], 422);
        }
        // Phone is required when the table has a phone column at all.
        $cols = Schema::getColumnListing('teachers');
        $hasPhoneCol = in_array('phone', $cols, true) || in_array('phone_number', $cols, true);
        if ($hasPhoneCol && empty($request->input('phone', $request->input('phone_number')))) {
            return response()->json(['success' => false, 'message' => 'Teacher phone is required.'], 422);
        }
        $row = $this->teacherRowFromInput($request);
        if (in_array('created_at', $cols, true)) $row['created_at'] = now();
        if (in_array('updated_at', $cols, true)) $row['updated_at'] = now();
        $id = (int) DB::table('teachers')->insertGetId($row);
        return response()->json([
            'success' => true, 'message' => 'Teacher created.',
            'teacher_id' => $id,
            // Masked: the phone just submitted is NOT echoed back full.
            'teacher' => $this->teacherRow($id),
        ]);
    }

    public function updateTeacher(Request $request, int $id)
    {
        $validator = Validator::make($request->all(), [
            'name' => 'nullable|string|max:255',
            'full_name' => 'nullable|string|max:255',
            'teacher_name' => 'nullable|string|max:255',
            'phone' => 'nullable|string|max:30',
            'phone_number' => 'nullable|string|max:30',
            'email' => 'nullable|email|max:255',
            'university' => 'nullable|string|max:255',
            'department' => 'nullable|string|max:255',
            'gender' => 'nullable|string|max:20',
            'subjects' => 'nullable|string|max:1000',
            'education' => 'nullable|string|max:1000',
            'experience' => 'nullable|string|max:1000',
            'address' => 'nullable|string|max:500',
            'city' => 'nullable|string|max:100',
            'area' => 'nullable|string|max:255',
            'salary' => 'nullable|string|max:50',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }
        if (! $this->teacherRow($id)) {
            return response()->json(['success' => false, 'message' => 'Teacher not found.'], 404);
        }
        $row = $this->teacherRowFromInput($request);
        if (empty($row)) {
            return response()->json(['success' => false, 'message' => 'Nothing to update.'], 422);
        }
        if (Schema::hasColumn('teachers', 'updated_at')) $row['updated_at'] = now();
        DB::table('teachers')->where('id', $id)->update($row);
        return response()->json([
            'success' => true, 'message' => 'Teacher updated.',
            'teacher' => $this->teacherRow($id),
        ]);
    }

    /**
     * Teacher detail, including CV fields when the columns exist
     * (education, experience, subjects, cv / cv_path / cv_file /
     * resume). Only columns that actually exist are returned — the
     * row is returned as stored, with the phone masked.
     */
    public function teacherDetail(Request $request, int $id)
    {
        $teacher = $this->teacherRow($id);
        if (! $teacher) {
            return response()->json(['success' => false, 'message' => 'Teacher not found.'], 404);
        }
        return response()->json(['success' => true, 'teacher' => $teacher]);
    }

    /**
     * Delete a teacher — only when they have no ACTIVE assignment.
     * An assignment counts as active unless its status is cancelled
     * (a missing/empty status is treated as active, the safe side).
     */
    public function deleteTeacher(Request $request, int $id)
    {
        if (! $this->teacherRow($id)) {
            return response()->json(['success' => false, 'message' => 'Teacher not found.'], 404);
        }
        if (Schema::hasTable('assignments')) {
            $active = DB::table('assignments')->where('teacher_id', $id)
                ->where(function ($w) {
                    $w->whereNull('status')->orWhereRaw('LOWER(status) != ?', ['cancelled']);
                })->exists();
            if ($active) {
                return response()->json([
                    'success' => false,
                    'message' => 'This teacher has an active assignment and cannot be deleted.',
                ], 422);
            }
        }
        DB::table('teachers')->where('id', $id)->delete();
        return response()->json(['success' => true, 'message' => 'Teacher deleted.']);
    }

    /**
     * CSV download of the teacher list, masked phones, same ?search=
     * filter as GET /staff/teachers (name / code / university /
     * department — never phone). Only columns that exist are exported.
     */
    public function exportTeachers(Request $request)
    {
        if (! Schema::hasTable('teachers')) {
            return response()->json(['success' => true, 'teachers' => []]);
        }
        $cols = $this->existingColumns('teachers', [
            'id', 'name', 'full_name', 'teacher_name', 'phone', 'phone_number',
            'teacher_code', 'code', 'university', 'department', 'gender',
            'subjects', 'education', 'experience',
        ]);
        $q = DB::table('teachers')->select($cols);
        if ($request->filled('search')) {
            $s = '%'.$request->search.'%';
            $searchCols = array_values(array_intersect(
                ['name', 'full_name', 'teacher_name', 'teacher_code', 'code', 'university', 'department'],
                $cols
            ));
            if (! empty($searchCols)) {
                $q->where(function ($w) use ($s, $searchCols) {
                    foreach ($searchCols as $i => $c) {
                        $i === 0 ? $w->where($c, 'like', $s) : $w->orWhere($c, 'like', $s);
                    }
                });
            }
        }
        $rows = $q->orderByDesc('id')->limit(500)->get()
            ->map(fn ($r) => $this->maskPhoneFields((array) $r));
        $headers = $cols;
        return response()->streamDownload(function () use ($rows, $headers) {
            $out = fopen('php://output', 'w');
            fputcsv($out, $headers);
            foreach ($rows as $r) {
                $line = [];
                foreach ($headers as $h) $line[] = $r[$h] ?? '';
                fputcsv($out, $line);
            }
            fclose($out);
        }, 'teachers.csv', ['Content-Type' => 'text/csv']);
    }

    /**
     * A teacher's CV file. Returns {cv_url} with the stored path
     * verbatim when a CV column (cv / cv_path / cv_file / resume)
     * holds a value — else 404 'No CV on file'. A URL is NEVER
     * fabricated: if nothing is stored, the app shows 'No CV on file'.
     */
    public function teacherCv(Request $request, int $id)
    {
        $teacher = $this->teacherRow($id);
        if (! $teacher) {
            return response()->json(['success' => false, 'message' => 'Teacher not found.'], 404);
        }
        $arr = (array) $teacher;
        foreach (['cv_url', 'cv', 'cv_path', 'cv_file', 'resume'] as $c) {
            if (! empty($arr[$c])) {
                return response()->json(['success' => true, 'cv_url' => (string) $arr[$c]]);
            }
        }
        return response()->json([
            'success' => false, 'message' => 'No CV on file for this teacher.',
        ], 404);
    }

    // ---- Requests queue ---------------------------------------------------
    //
    // Unified queue: tutor requests (guardian_tutor_requests) PLUS
    // guardian-number requests, probed in this order:
    // guardian_number_requests, number_requests, guardian_requests.
    // Those table names are GUESSED — no such table was found in this
    // repo, so if none exists the endpoint honestly returns only
    // tutor requests with 'guardian_number_requests_available': false
    // and the app shows an empty state for that kind. Verify the real
    // table name on the live server after deploy (see deploy.sh §7).

    /** First guardian-number-request table that exists, or null. */
    private function guardianNumberRequestsTable(): ?string
    {
        foreach (['guardian_number_requests', 'number_requests', 'guardian_requests'] as $t) {
            if (Schema::hasTable($t)) return $t;
        }
        return null;
    }

    /** Guardian names/phones (masked) for a set of guardian ids. */
    private function guardianNamesFor(array $guardianIds)
    {
        if (empty($guardianIds) || ! Schema::hasTable('guardians')) return collect();
        try {
            $cols = Schema::getColumnListing('guardians');
            $select = array_values(array_intersect(['id', 'name', 'phone', 'phone_number'], $cols));
            if (empty($select)) return collect();
            return DB::table('guardians')->whereIn('id', $guardianIds)
                ->get($select)->keyBy('id');
        } catch (\Throwable $e) {
            return collect();
        }
    }

    public function requests(Request $request)
    {
        $kindFilter = $request->input('kind');
        $statusFilter = $request->input('status');
        $rows = [];
        $numberTable = $this->guardianNumberRequestsTable();

        if (($kindFilter === null || $kindFilter === 'tutor') && Schema::hasTable('guardian_tutor_requests')) {
            $q = DB::table('guardian_tutor_requests');
            if ($statusFilter !== null && $statusFilter !== '') $q->where('status', $statusFilter);
            $tutorRows = $q->orderByDesc('id')->limit(50)->get();
            $guardians = $this->guardianNamesFor($tutorRows->pluck('guardian_id')->filter()->unique()->all());
            foreach ($tutorRows as $r) {
                $g = $guardians->get($r->guardian_id ?? 0);
                $rows[] = [
                    'id' => 'tutor:'.$r->id,
                    'request_id' => (int) $r->id,
                    'kind' => 'tutor',
                    'guardian_name' => $g->name ?? null,
                    'guardian_phone' => $g ? $this->maskPhone($g->phone ?? $g->phone_number ?? null) : null,
                    'subject' => $r->subjects ?? null,
                    'class' => $r->student_class ?? null,
                    'area' => trim(implode(', ', array_filter([$r->area ?? null, $r->city ?? null])), ', ') ?: null,
                    'status' => $r->status ?? null,
                    'created_at' => $r->created_at ?? null,
                ];
            }
        }

        if (($kindFilter === null || $kindFilter === 'guardian_number') && $numberTable !== null) {
            $cols = Schema::getColumnListing($numberTable);
            $q = DB::table($numberTable);
            if ($statusFilter !== null && $statusFilter !== '' && in_array('status', $cols, true)) {
                $q->where('status', $statusFilter);
            }
            $numRows = $q->orderByDesc('id')->limit(50)->get();
            $guardians = $this->guardianNamesFor(
                $numRows->map(fn ($r) => $r->guardian_id ?? null)->filter()->unique()->all()
            );
            foreach ($numRows as $r) {
                $arr = (array) $r;
                $g = $guardians->get($r->guardian_id ?? 0);
                $name = $arr['guardian_name'] ?? $arr['name'] ?? ($g->name ?? null);
                // Masked: a number request IS a guardian phone number.
                $phone = $arr['guardian_phone'] ?? $arr['phone'] ?? $arr['number']
                    ?? ($g->phone ?? $g->phone_number ?? null);
                $rows[] = [
                    'id' => 'guardian_number:'.$r->id,
                    'request_id' => (int) $r->id,
                    'kind' => 'guardian_number',
                    'guardian_name' => $name,
                    'guardian_phone' => $this->maskPhone($phone),
                    'subject' => $arr['reason'] ?? $arr['note'] ?? 'Guardian number request',
                    'class' => null,
                    'area' => $arr['area'] ?? $arr['city'] ?? null,
                    'status' => $arr['status'] ?? null,
                    'created_at' => $arr['created_at'] ?? null,
                ];
            }
        }

        // Newest first across both kinds.
        usort($rows, fn ($a, $b) => strcmp((string) ($b['created_at'] ?? ''), (string) ($a['created_at'] ?? '')));
        return response()->json([
            'success' => true,
            'requests' => array_slice($rows, 0, 50),
            'guardian_number_requests_available' => $numberTable !== null,
            'guardian_number_requests_table' => $numberTable,
        ]);
    }

    /**
     * Approve / reject one queue row. The {id} is 'tutor:12' or
     * 'guardian_number:12' (a plain number means tutor, as before).
     * Tutor: pending -> processing / rejected (same as the existing
     * guardianRequestApprove/Reject). Guardian-number: pending ->
     * approved / rejected, when that table has a status column.
     * 404 when the kind/table/row is unavailable — never faked.
     */
    public function requestApprove(Request $request, string $id)
    {
        return $this->requestDecision($request, $id, true);
    }

    public function requestReject(Request $request, string $id)
    {
        return $this->requestDecision($request, $id, false);
    }

    private function requestDecision(Request $request, string $id, bool $approve)
    {
        [$kind, $num] = $this->parseRequestId($id);
        if ($kind === 'tutor') {
            if (! Schema::hasTable('guardian_tutor_requests')) {
                return response()->json(['success' => false, 'message' => 'Request not found.'], 404);
            }
            $req = DB::table('guardian_tutor_requests')->where('id', $num)->first();
            if (! $req) {
                return response()->json(['success' => false, 'message' => 'Request not found.'], 404);
            }
            if (strtolower((string) ($req->status ?? '')) !== 'pending') {
                return response()->json([
                    'success' => false, 'message' => 'Only a pending request can be decided.',
                ], 422);
            }
            $update = ['status' => $approve ? 'processing' : 'rejected'];
            if (Schema::hasColumn('guardian_tutor_requests', 'updated_at')) $update['updated_at'] = now();
            DB::table('guardian_tutor_requests')->where('id', $num)->update($update);
            return response()->json([
                'success' => true,
                'message' => $approve ? 'Request approved — now processing.' : 'Request rejected.',
            ]);
        }
        // Guardian-number request.
        $table = $this->guardianNumberRequestsTable();
        if ($table === null) {
            return response()->json([
                'success' => false,
                'message' => 'Guardian number requests are not set up on this server.',
            ], 404);
        }
        if (! in_array('status', Schema::getColumnListing($table), true)) {
            return response()->json([
                'success' => false,
                'message' => 'This request has no status to update.',
            ], 422);
        }
        $req = DB::table($table)->where('id', $num)->first();
        if (! $req) {
            return response()->json(['success' => false, 'message' => 'Request not found.'], 404);
        }
        if (strtolower((string) ($req->status ?? '')) !== 'pending') {
            return response()->json([
                'success' => false, 'message' => 'Only a pending request can be decided.',
            ], 422);
        }
        $update = ['status' => $approve ? 'approved' : 'rejected'];
        if (Schema::hasColumn($table, 'updated_at')) $update['updated_at'] = now();
        DB::table($table)->where('id', $num)->update($update);
        return response()->json([
            'success' => true,
            'message' => $approve ? 'Guardian number request approved.' : 'Guardian number request rejected.',
        ]);
    }

    /** 'tutor:12' / 'guardian_number:12' / plain '12' -> [kind, id]. */
    private function parseRequestId(string $id): array
    {
        if (str_contains($id, ':')) {
            [$kind, $num] = explode(':', $id, 2);
            if (in_array($kind, ['tutor', 'guardian_number'], true) && is_numeric($num)) {
                return [$kind, (int) $num];
            }
        }
        return is_numeric($id) ? ['tutor', (int) $id] : ['tutor', 0];
    }

    // ---- Staff notifications inbox ----------------------------------------
    //
    // DECISION (8 Dec 2026): only REAL rows in staff_notifications are
    // listed. Pending guardian_tutor_requests are NOT synthesized into
    // notifications — they already have their own queue
    // (GET /staff/requests and GET /staff/guardian-requests), and
    // synthesizing them would make "mark as read" dishonest (there
    // would be no row to mark, so the read endpoint would have to
    // 404 or pretend). Real rows are written by notifyStaff() when an
    // assignment is created (see notifyAssignmentCreated below).
    // A row with staff_id NULL is a broadcast to every staff member
    // of that staff_source; a row with a staff_id is for that person
    // only. A Call user id and a Manage agent id can collide, so the
    // source is always part of the scope.

    /** Rows visible to this login (own + broadcasts of their source). */
    private function notificationsQuery(Request $request)
    {
        $source = $this->staffSource($request);
        $userId = (int) ($request->user()?->id ?? 0);
        return DB::table('staff_notifications')
            ->where('staff_source', $source)
            ->where(function ($w) use ($userId) {
                $w->whereNull('staff_id')->orWhere('staff_id', $userId);
            });
    }

    public function notifications(Request $request)
    {
        if (! Schema::hasTable('staff_notifications')) {
            return response()->json(['success' => true, 'notifications' => []]);
        }
        $q = $this->notificationsQuery($request);
        if ($request->input('unread_only') == '1') {
            $q->where('is_read', 0);
        }
        $rows = $q->orderBy('is_read')->orderByDesc('id')->limit(50)->get();
        return response()->json(['success' => true, 'notifications' => $rows]);
    }

    public function notificationRead(Request $request, int $id)
    {
        if (! Schema::hasTable('staff_notifications')) {
            return response()->json(['success' => false, 'message' => 'Notification not found.'], 404);
        }
        $row = $this->notificationsQuery($request)->where('staff_notifications.id', $id)->first();
        if (! $row) {
            return response()->json(['success' => false, 'message' => 'Notification not found.'], 404);
        }
        DB::table('staff_notifications')->where('id', $id)->update(['is_read' => 1]);
        return response()->json(['success' => true, 'message' => 'Notification marked as read.']);
    }

    public function notificationsUnreadCount(Request $request)
    {
        if (! Schema::hasTable('staff_notifications')) {
            return response()->json(['success' => true, 'unread_count' => 0]);
        }
        $count = (clone $this->notificationsQuery($request))->where('is_read', 0)->count();
        return response()->json(['success' => true, 'unread_count' => (int) $count]);
    }

    /**
     * Best-effort insert into staff_notifications. Never throws and
     * never breaks the caller (assignment creation must succeed even
     * if the notifications table is not migrated yet).
     */
    private function notifyStaff(string $source, ?int $staffId, string $title, string $body, string $kind, ?string $relatedType = null, ?int $relatedId = null): void
    {
        try {
            if (! Schema::hasTable('staff_notifications')) return;
            $cols = Schema::getColumnListing('staff_notifications');
            $row = [];
            if (in_array('staff_source', $cols, true)) $row['staff_source'] = $source;
            if (in_array('staff_id', $cols, true)) $row['staff_id'] = $staffId;
            if (in_array('title', $cols, true)) $row['title'] = $title;
            if (in_array('body', $cols, true)) $row['body'] = $body;
            if (in_array('kind', $cols, true)) $row['kind'] = $kind;
            if (in_array('related_type', $cols, true)) $row['related_type'] = $relatedType;
            if (in_array('related_id', $cols, true)) $row['related_id'] = $relatedId;
            if (in_array('is_read', $cols, true)) $row['is_read'] = 0;
            if (in_array('created_at', $cols, true)) $row['created_at'] = now();
            if (! empty($row)) DB::table('staff_notifications')->insert($row);
        } catch (\Throwable $e) {
            // Notifications are best-effort; log and move on.
            Log::warning('staff notify failed', ['error' => $e->getMessage()]);
        }
    }

    /**
     * Assignment-created inbox rows: one for the Manage admin (the
     * admin table's id when known, else a manage_admin broadcast)
     * and one broadcast for all Manage agents. Call staff do not get
     * one — assignments are a Manage-side workflow.
     */
    private function notifyAssignmentCreated(Request $request, int $tuitionId, int $teacherId, int $assignmentId): void
    {
        $adminId = null;
        try {
            if (Schema::hasTable('admin')) {
                $admin = DB::table('admin')->orderBy('id')->first();
                $adminId = $admin ? (int) $admin->id : null;
            }
        } catch (\Throwable $e) {
            $adminId = null;
        }
        $by = $this->staffDisplayName($request);
        $title = 'Teacher assigned';
        $body = $by.' assigned a teacher to tuition #'.$tuitionId.' (assignment #'.$assignmentId.'). The lead is now Booked.';
        $this->notifyStaff('manage_admin', $adminId, $title, $body, 'assignment_created', 'assignment', $assignmentId);
        $this->notifyStaff('manage_agent', null, $title, $body, 'assignment_created', 'assignment', $assignmentId);
    }

    // ---- Transactions -------------------------------------------------------
    //
    // The transaction tables are GUESSED — no transactions / payments /
    // receipts / expenses table was found in this repo, so the real
    // table names and columns are UNVERIFIED. Every candidate is
    // probed with Schema::hasTable and only columns that exist are
    // read; the response lists 'sources_available' so the app (and
    // the deployer) can see exactly what was found. When nothing
    // exists the list is honestly empty — amounts are NEVER invented.
    // Verify the real table names on the live server after deploy
    // (see deploy.sh §7).

    /** Read unified rows from whichever of $tables exist. */
    private function transactionRows(array $tables): array
    {
        $rows = [];
        $found = [];
        foreach ($tables as $table) {
            if (! Schema::hasTable($table)) continue;
            $found[] = $table;
            try {
                $cols = Schema::getColumnListing($table);
                $select = array_values(array_intersect(
                    ['id', 'title', 'name', 'purpose', 'description', 'reason',
                     'amount', 'total', 'price', 'cost', 'status',
                     'date', 'paid_at', 'created_at', 'phone', 'phone_number',
                     'guardian_number', 'gurdian_number'],
                    $cols
                ));
                if (empty($select)) continue;
                $q = DB::table($table)->select($select)->orderByDesc('id')->limit(50)->get();
                foreach ($q as $r) {
                    $arr = $this->maskPhoneFields((array) $r);
                    $rows[] = [
                        'id' => $table.':'.($arr['id'] ?? ''),
                        'record_id' => $arr['id'] ?? null,
                        'kind' => $table,
                        'title' => $arr['title'] ?? $arr['name'] ?? $arr['purpose'] ?? $arr['description'] ?? $arr['reason'] ?? null,
                        'amount' => $arr['amount'] ?? $arr['total'] ?? $arr['price'] ?? $arr['cost'] ?? null,
                        'status' => $arr['status'] ?? null,
                        'date' => $arr['date'] ?? $arr['paid_at'] ?? $arr['created_at'] ?? null,
                    ];
                }
            } catch (\Throwable $e) {
                continue;
            }
        }
        usort($rows, fn ($a, $b) => strcmp((string) ($b['date'] ?? ''), (string) ($a['date'] ?? '')));
        return ['rows' => array_slice($rows, 0, 50), 'sources_available' => $found];
    }

    public function transactions(Request $request)
    {
        $result = $this->transactionRows([
            'transactions', 'payments', 'teacher_payments',
            'receipts', 'office_costs', 'expenses',
        ]);
        return response()->json([
            'success' => true,
            'transactions' => $result['rows'],
            'sources_available' => $result['sources_available'],
        ]);
    }

    public function transactionReceipts(Request $request)
    {
        $result = $this->transactionRows(['receipts', 'payments']);
        return response()->json([
            'success' => true,
            'receipts' => $result['rows'],
            'sources_available' => $result['sources_available'],
        ]);
    }

    public function transactionOfficeCosts(Request $request)
    {
        $result = $this->transactionRows(['office_costs', 'expenses', 'office_expenses']);
        return response()->json([
            'success' => true,
            'office_costs' => $result['rows'],
            'sources_available' => $result['sources_available'],
        ]);
    }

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

    /** Same as existingColumns(), but on a named connection ('' = default). */
    private function existingColumnsOnConnection(?string $conn, string $table, array $wanted): array
    {
        $schema = $conn
            ? Schema::connection($conn)
            : Schema::connection(config('database.default'));
        $have = $schema->getColumnListing($table);
        $cols = array_values(array_unique(array_intersect($wanted, $have)));
        return empty($cols) ? ['*'] : $cols;
    }
}
