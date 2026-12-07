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

        return response()->json([
            'success' => true,
            'lead' => $lead,
            'call_notes' => $notes,
        ]);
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
            return [
                'id' => $a->id,
                'status' => $a->status ?? null,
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
