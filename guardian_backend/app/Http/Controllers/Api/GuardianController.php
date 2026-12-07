<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\GuardianReview;
use App\Models\GuardianTutorRequest;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Validator;

/**
 * Guardian data endpoints: see the teacher(s) assigned to me, apply for a
 * tutor, and review my teacher.
 *
 * IMPORTANT LINKING LOGIC (matches your real schema):
 *   - A guardian's phone is stored on the TUITION as `tuitions.gurdian_number`
 *     (note the spelling "gurdian" — that is how the column is actually named).
 *   - `assignments` has NO guardian phone; it links via `assignments.tuition_id`
 *     to the tuition, and carries `assignments.teacher_id`.
 *   - So: my phone -> tuitions.gurdian_number -> tuition.id
 *          -> assignments.tuition_id -> assignments.teacher_id -> teacher.
 *
 * Everything is read with the query builder and defensive column fallbacks so
 * it does not depend on Eloquent models we don't control, and touches nothing
 * that already exists.
 */
class GuardianController extends Controller
{
    /** Teacher table columns we try, in order, for each display field. */
    private array $teacherNameCols  = ['name', 'full_name', 'teacher_name'];
    private array $teacherPhoneCols = ['phone', 'phone_number', 'mobile', 'contact'];
    private array $teacherCodeCols  = ['teacher_code', 'code'];
    private array $teacherPhotoCols = ['personal_photo', 'photo', 'image', 'avatar'];

    public function myTeachers(Request $request)
    {
        $guardian = $request->user();
        $phone = $this->normalizePhone($guardian->phone);

        // 1) Find tuitions whose guardian number matches this guardian's phone.
        //    Compare on digits only so 017.. / +88017.. / 8801.. all match.
        $tuitions = DB::table('tuitions')
            ->get(['id', 'tuition_code', 'city', 'area', 'tuition_address',
                   'class', 'medium', 'prefered_subjects', 'salary',
                   'gurdian_name', 'gurdian_number', 'status'])
            ->filter(function ($t) use ($phone) {
                return $t->gurdian_number
                    && $this->normalizePhone($t->gurdian_number) === $phone;
            });

        if ($tuitions->isEmpty()) {
            return response()->json([
                'success'  => true,
                'teachers' => [],
                'message'  => 'No assigned teacher found for your number yet.',
            ]);
        }

        $tuitionIds = $tuitions->pluck('id')->all();
        $tuitionById = $tuitions->keyBy('id');

        // 2) Assignments for those tuitions -> teacher_id.
        $assignments = DB::table('assignments')
            ->whereIn('tuition_id', $tuitionIds)
            ->get(['id', 'teacher_id', 'tuition_id', 'status',
                   'due_ammount', 'next_payment', 'date']);

        if ($assignments->isEmpty()) {
            return response()->json([
                'success'  => true,
                'teachers' => [],
                'message'  => 'Your tuition is posted but no teacher is assigned yet.',
            ]);
        }

        // 3) Load teacher rows and shape the response.
        $teacherIds = $assignments->pluck('teacher_id')->filter()->unique()->all();
        $teacherCols = $this->existingColumns('teachers', array_merge(
            ['id'], $this->teacherNameCols, $this->teacherPhoneCols,
            $this->teacherCodeCols, $this->teacherPhotoCols,
            ['university', 'department', 'gender']
        ));
        $teachers = DB::table('teachers')
            ->whereIn('id', $teacherIds)
            ->get($teacherCols)
            ->keyBy('id');

        $result = [];
        foreach ($assignments as $a) {
            $t = $teachers->get($a->teacher_id);
            $tuition = $tuitionById->get($a->tuition_id);
            $result[] = [
                'assignment_id' => $a->id,
                'status'        => $a->status,
                'due_amount'    => $a->due_ammount,
                'next_payment'  => $a->next_payment,
                'assigned_date' => $a->date,
                'tuition' => $tuition ? [
                    'id'           => $tuition->id,
                    'tuition_code' => $tuition->tuition_code,
                    'class'        => $tuition->class,
                    'subjects'     => $tuition->prefered_subjects,
                    'area'         => $tuition->area,
                    'city'         => $tuition->city,
                    'address'      => $tuition->tuition_address,
                    'salary'       => $tuition->salary,
                ] : null,
                'teacher' => $t ? [
                    'id'    => $t->id,
                    'name'  => $this->pick($t, $this->teacherNameCols),
                    'phone' => $this->pick($t, $this->teacherPhoneCols),
                    'code'  => $this->pick($t, $this->teacherCodeCols),
                    'photo' => $this->pick($t, $this->teacherPhotoCols),
                    'university' => $t->university ?? null,
                    'department' => $t->department ?? null,
                    'gender'     => $t->gender ?? null,
                ] : null,
            ];
        }

        return response()->json([
            'success'  => true,
            'teachers' => $result,
        ]);
    }

    /**
     * My demo classes / visits (GET /guardian/demos).
     *
     * Scoped STRICTLY to this guardian's own tuitions: the same phone link
     * as myTeachers (guardian phone -> tuitions.gurdian_number). Only
     * demo_schedules whose tuition_id is one of MY tuitions are returned,
     * and only check-ins belonging to those demos — never another
     * guardian's demos or visits.
     *
     * Privacy: the OTP itself is NEVER returned — only the latest OTP
     * status (e.g. verified / pending). Check-ins expose only the visit
     * time, server-verified distance and the genuine/unverified verdict —
     * no raw teacher coordinates.
     */
    public function myDemos(Request $request)
    {
        $guardian = $request->user();
        $phone = $this->normalizePhone($guardian->phone);

        // 1) My tuition ids (phone link, digits-only comparison).
        $tuitions = DB::table('tuitions')
            ->get(['id', 'tuition_code', 'gurdian_number'])
            ->filter(function ($t) use ($phone) {
                return $t->gurdian_number
                    && $this->normalizePhone($t->gurdian_number) === $phone;
            });
        $tuitionIds = $tuitions->pluck('id')->all();
        $tuitionById = $tuitions->keyBy('id');

        if (empty($tuitionIds) || ! \Schema::hasTable('demo_schedules')) {
            return response()->json([
                'success' => true,
                'demos'   => [],
                'total'   => 0,
            ]);
        }

        // 2) My demos only, newest scheduled first.
        $cols = $this->existingColumns('demo_schedules', [
            'id', 'teacher_id', 'tutor_id', 'tuition_id', 'assignment_id',
            'scheduled_at', 'status', 'otp_status', 'notes',
            'created_at', 'updated_at',
        ]);
        $cols = array_map(
            fn ($c) => $c === '*' ? $c : 'demo_schedules.'.$c,
            $cols
        );
        $q = DB::table('demo_schedules')->select($cols);
        if (\Schema::hasColumn('demo_schedules', 'tuition_id')) {
            $q->whereIn('demo_schedules.tuition_id', $tuitionIds);
        }

        // Latest OTP status per demo (status only — never the OTP code).
        if (\Schema::hasTable('demo_otps')) {
            $otpCols = \Schema::getColumnListing('demo_otps');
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

        $rows = $q->orderByDesc('demo_schedules.scheduled_at')
                  ->orderByDesc('demo_schedules.id')
                  ->limit(100)->get();

        // 3) Teacher names for these demos.
        $teacherIds = $rows->pluck('teacher_id')
            ->merge($rows->pluck('tutor_id'))
            ->filter()->unique()->values()->all();
        $teacherNames = [];
        if (! empty($teacherIds) && \Schema::hasTable('teachers')) {
            $nameCols = $this->existingColumns('teachers',
                array_merge(['id'], $this->teacherNameCols));
            foreach (DB::table('teachers')->whereIn('id', $teacherIds)->get($nameCols) as $t) {
                $teacherNames[(int) $t->id] = $this->pick($t, $this->teacherNameCols);
            }
        }

        // 4) Check-ins for MY demos only (latest 10 per demo, safe fields).
        $checkInsByDemo = [];
        if (\Schema::hasTable('teacher_check_ins') && $rows->isNotEmpty()) {
            $ciCols = $this->existingColumns('teacher_check_ins', [
                'id', 'demo_id', 'distance_m', 'distance_m_server',
                'is_genuine', 'verification', 'created_at',
            ]);
            $demoIds = $rows->pluck('id')->all();
            $ciRows = DB::table('teacher_check_ins')
                ->select($ciCols)
                ->whereIn('demo_id', $demoIds)
                ->orderByDesc('created_at')
                ->get();
            foreach ($ciRows as $ci) {
                $list = $checkInsByDemo[(int) $ci->demo_id] ?? [];
                if (count($list) < 10) {
                    $list[] = [
                        'id'               => $ci->id,
                        'checked_in_at'    => $ci->created_at ?? null,
                        'distance_m'       => $ci->distance_m_server
                            ?? $ci->distance_m ?? null,
                        'is_genuine'       => (bool) ($ci->is_genuine ?? false),
                        'verification'     => $ci->verification ?? null,
                    ];
                    $checkInsByDemo[(int) $ci->demo_id] = $list;
                }
            }
        }

        $result = [];
        foreach ($rows as $row) {
            $tuition = isset($row->tuition_id)
                ? $tuitionById->get($row->tuition_id) : null;
            $teacherId = $row->teacher_id ?? $row->tutor_id ?? null;
            $result[] = [
                'id'               => $row->id,
                'scheduled_at'     => $row->scheduled_at ?? null,
                'status'           => $row->status ?? null,
                'otp_status'       => $row->otp_status
                    ?? $row->latest_otp_status ?? null,
                'notes'            => $row->notes ?? null,
                'tuition_code'     => $tuition->tuition_code ?? null,
                'teacher_id'       => $teacherId,
                'teacher_name'     => $teacherId !== null
                    ? ($teacherNames[(int) $teacherId] ?? null) : null,
                'check_ins'        => $checkInsByDemo[(int) $row->id] ?? [],
                'check_in_count'   => count($checkInsByDemo[(int) $row->id] ?? []),
                'genuine_visits'   => count(array_filter(
                    $checkInsByDemo[(int) $row->id] ?? [],
                    fn ($c) => ! empty($c['is_genuine'])
                )),
            ];
        }

        return response()->json([
            'success' => true,
            'demos'   => $result,
            'total'   => count($result),
        ]);
    }

    public function applyForTutor(Request $request)
    {
        $guardian = $request->user();

        $validator = Validator::make($request->all(), [
            'student_class'          => 'required|string|max:255',
            'subjects'               => 'required|string|max:500',
            'city'                   => 'nullable|string|max:255',
            'area'                   => 'nullable|string|max:255',
            'address'                => 'nullable|string|max:500',
            'preferred_tutor_gender' => 'nullable|string|max:20',
            'budget'                 => 'nullable|string|max:50',
            'note'                   => 'nullable|string|max:1000',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => $validator->errors()->first(),
            ], 422);
        }

        $req = GuardianTutorRequest::create([
            'guardian_id'            => $guardian->id,
            'student_class'          => $request->student_class,
            'subjects'               => $request->subjects,
            'city'                   => $request->city ?? $guardian->city,
            'area'                   => $request->area ?? $guardian->area,
            'address'                => $request->address ?? $guardian->address,
            'preferred_tutor_gender' => $request->preferred_tutor_gender,
            'budget'                 => $request->budget,
            'note'                   => $request->note,
            'status'                 => 'pending',
        ]);

        // M40: staff inbox — a guardian tutor request arrived. One
        // broadcast for all Manage agents + one for the admin, in the
        // same staff_notifications table the staff app reads. Best
        // effort: never breaks the guardian's submission.
        $this->notifyStaffOfRequest($req->id, (string) ($request->student_class ?? ''), (string) ($request->subjects ?? ''));

        return response()->json([
            'success' => true,
            'message' => 'Tutor request submitted. Our team will contact you.',
            'request' => $req,
        ], 201);
    }

    public function myRequests(Request $request)
    {
        $requests = GuardianTutorRequest::where('guardian_id', $request->user()->id)
            ->orderByDesc('id')
            ->get();

        return response()->json([
            'success'  => true,
            'requests' => $requests,
        ]);
    }

    public function submitReview(Request $request)
    {
        $guardian = $request->user();

        $validator = Validator::make($request->all(), [
            'teacher_id'    => 'required|integer',
            'assignment_id' => 'nullable|integer',
            'rating'        => 'required|integer|min:1|max:5',
            'comment'       => 'nullable|string|max:1000',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => $validator->errors()->first(),
            ], 422);
        }

        // One review per guardian+teacher: update if it exists, else create.
        $review = GuardianReview::updateOrCreate(
            [
                'guardian_id' => $guardian->id,
                'teacher_id'  => $request->teacher_id,
            ],
            [
                'assignment_id' => $request->assignment_id,
                'rating'        => $request->rating,
                'comment'       => $request->comment,
            ]
        );

        return response()->json([
            'success' => true,
            'message' => 'Thank you for your review.',
            'review'  => $review,
        ]);
    }

    public function myReviews(Request $request)
    {
        $reviews = GuardianReview::where('guardian_id', $request->user()->id)
            ->orderByDesc('id')
            ->get();

        return response()->json([
            'success' => true,
            'reviews' => $reviews,
        ]);
    }

    // ---- helpers ----------------------------------------------------------

    /** Keep only digits and drop a leading 88 country code for comparison. */
    private function normalizePhone(?string $phone): string
    {
        $digits = preg_replace('/\D+/', '', (string) $phone);
        if (strlen($digits) > 11 && str_starts_with($digits, '88')) {
            $digits = substr($digits, 2);
        }
        return $digits;
    }

    /** First non-empty column value from a candidate list. */
    private function pick($row, array $cols)
    {
        foreach ($cols as $c) {
            if (isset($row->$c) && $row->$c !== '' && $row->$c !== null) {
                return $row->$c;
            }
        }
        return null;
    }

    /** Intersect a wanted column list with columns that actually exist. */
    private function existingColumns(string $table, array $wanted): array
    {
        $have = \Schema::getColumnListing($table);
        $cols = array_values(array_unique(array_intersect($wanted, $have)));
        return empty($cols) ? ['*'] : $cols;
    }

    /**
     * M40 — staff inbox rows for a newly arrived guardian tutor
     * request: one broadcast for all Manage agents and one for the
     * Manage admin, in staff_notifications (same table/pattern as
     * StaffController::notifyStaff). Best-effort — a missing table
     * or any error never breaks the guardian's submission.
     */
    private function notifyStaffOfRequest(int $requestId, string $studentClass, string $subjects): void
    {
        try {
            if (! Schema::hasTable('staff_notifications')) return;
            $cols = Schema::getColumnListing('staff_notifications');
            $row = [];
            if (in_array('title', $cols, true)) $row['title'] = 'New tutor request';
            if (in_array('body', $cols, true)) {
                $row['body'] = 'A guardian asked for a tutor'
                    . ($studentClass !== '' ? ' (Class '.$studentClass.')' : '')
                    . ($subjects !== '' ? ' — '.$subjects : '')
                    . ' (request #'.$requestId.').';
            }
            if (in_array('kind', $cols, true)) $row['kind'] = 'request_arrived';
            if (in_array('related_type', $cols, true)) $row['related_type'] = 'guardian_request';
            if (in_array('related_id', $cols, true)) $row['related_id'] = $requestId;
            if (in_array('is_read', $cols, true)) $row['is_read'] = 0;
            if (in_array('created_at', $cols, true)) $row['created_at'] = now();
            if (empty($row)) return;
            if (in_array('staff_source', $cols, true) && in_array('staff_id', $cols, true)) {
                $adminId = null;
                if (Schema::hasTable('admin')) {
                    $admin = DB::table('admin')->orderBy('id')->first();
                    $adminId = $admin ? (int) $admin->id : null;
                }
                DB::table('staff_notifications')->insert(
                    array_merge($row, ['staff_source' => 'manage_agent', 'staff_id' => null])
                );
                DB::table('staff_notifications')->insert(
                    array_merge($row, ['staff_source' => 'manage_admin', 'staff_id' => $adminId])
                );
            }
        } catch (\Throwable $e) {
            Log::warning('guardian request staff notify failed', ['error' => $e->getMessage()]);
        }
    }
}
